-- Kasir Pintar: Customer Order Submission (Catalog -> Pending Order + Chat Notification)

ALTER TABLE public.transactions
  ADD COLUMN IF NOT EXISTS order_source TEXT NOT NULL DEFAULT 'pos'
  CHECK (order_source IN ('pos', 'customer'));

CREATE OR REPLACE FUNCTION public.create_customer_order(
  p_store_id UUID,
  p_customer_name TEXT,
  p_order_type TEXT DEFAULT 'dine-in',
  p_payment_method TEXT DEFAULT 'cash',
  p_delivery_address TEXT DEFAULT NULL,
  p_delivery_phone TEXT DEFAULT NULL,
  p_note TEXT DEFAULT NULL,
  p_items JSONB DEFAULT '[]'::jsonb
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_active BOOLEAN;
  v_profile_name TEXT;
  v_final_customer_name TEXT;
  v_tx_id UUID;
  v_tx_number TEXT;
  v_conv_id UUID;
  v_item JSONB;
  v_prod RECORD;
  v_qty NUMERIC(15,3);
  v_unit_price NUMERIC(15,2);
  v_line_subtotal NUMERIC(15,2);
  v_subtotal NUMERIC(15,2) := 0;
  v_summary_lines TEXT := '';
  v_order_msg TEXT;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Silakan login terlebih dahulu.';
  END IF;

  SELECT is_active, full_name INTO v_active, v_profile_name
  FROM public.profiles WHERE id = v_uid;

  IF COALESCE(v_active, false) = false THEN
    RAISE EXCEPTION 'Akun Anda tidak aktif.';
  END IF;

  IF jsonb_array_length(COALESCE(p_items, '[]'::jsonb)) = 0 THEN
    RAISE EXCEPTION 'Keranjang pesanan masih kosong.';
  END IF;

  v_final_customer_name := COALESCE(NULLIF(trim(p_customer_name), ''), NULLIF(trim(v_profile_name), ''), 'Pelanggan');
  v_tx_number := 'ORD-' || to_char(now(), 'YYYYMMDDHH24MISS') || '-' || upper(substring(gen_random_uuid()::text, 1, 4));

  INSERT INTO public.transactions (
    store_id, cashier_id, cashier_name, customer_id, customer_name,
    transaction_number, subtotal, discount, delivery_fee, total,
    payment_amount, change_amount, payment_method, transaction_status,
    transaction_note, order_type, delivery_address, delivery_phone,
    delivery_status, order_source
  )
  VALUES (
    p_store_id, NULL, 'Pesanan Pelanggan', v_uid, v_final_customer_name,
    v_tx_number, 0, 0, 0, 0,
    0, 0,
    CASE WHEN p_payment_method IN ('cash', 'qris', 'cod') THEN p_payment_method ELSE 'cash' END,
    'pending',
    p_note,
    CASE WHEN p_order_type = 'delivery' THEN 'delivery' ELSE 'dine-in' END,
    p_delivery_address,
    p_delivery_phone,
    CASE WHEN p_order_type = 'delivery' THEN 'pending' ELSE NULL END,
    'customer'
  )
  RETURNING id INTO v_tx_id;

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_qty := COALESCE((v_item->>'quantity')::NUMERIC(15,3), 1);
    IF v_qty <= 0 THEN
      RAISE EXCEPTION 'Jumlah barang harus lebih dari 0.';
    END IF;

    SELECT * INTO v_prod
    FROM public.products
    WHERE id = (v_item->>'product_id')::UUID
      AND store_id = p_store_id
      AND is_active = true
    FOR UPDATE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Produk tidak ditemukan atau tidak tersedia.';
    END IF;

    IF v_prod.category = 'barang' THEN
      IF v_prod.stock < v_qty THEN
        RAISE EXCEPTION 'Stok % tidak mencukupi (sisa: %, diminta: %).',
          v_prod.product_name, v_prod.stock, v_qty;
      END IF;
      UPDATE public.products
      SET stock = stock - v_qty
      WHERE id = v_prod.id;
    END IF;

    IF v_prod.discount_percentage > 0 AND (v_prod.discount_valid_until IS NULL OR v_prod.discount_valid_until >= CURRENT_DATE) THEN
      v_unit_price := ROUND(v_prod.selling_price * (1 - (v_prod.discount_percentage / 100.0)), 2);
    ELSE
      v_unit_price := v_prod.selling_price;
    END IF;

    v_line_subtotal := ROUND(v_unit_price * v_qty, 2);
    v_subtotal := v_subtotal + v_line_subtotal;

    INSERT INTO public.transaction_items (
      transaction_id, product_id, product_name, product_category, unit,
      quantity, original_price, price, cost_price, subtotal
    )
    VALUES (
      v_tx_id, v_prod.id, v_prod.product_name, v_prod.category, v_prod.unit,
      v_qty, v_prod.selling_price, v_unit_price, v_prod.purchase_price, v_line_subtotal
    );

    v_summary_lines := v_summary_lines || E'\n• ' || v_qty || ' ' || v_prod.unit || ' ' || v_prod.product_name || ' (Rp ' || trim(to_char(v_line_subtotal, '999,999,999')) || ')';
  END LOOP;

  UPDATE public.transactions
  SET subtotal = v_subtotal,
      total = v_subtotal
  WHERE id = v_tx_id;

  -- Create or resume open chat conversation and send order summary to cashier
  SELECT id INTO v_conv_id
  FROM public.chat_conversations
  WHERE store_id = p_store_id AND customer_id = v_uid AND status = 'open'
  ORDER BY updated_at DESC
  LIMIT 1;

  IF v_conv_id IS NULL THEN
    INSERT INTO public.chat_conversations (store_id, customer_id, status)
    VALUES (p_store_id, v_uid, 'open')
    RETURNING id INTO v_conv_id;
  END IF;

  v_order_msg := 'Pesanan Baru #' || v_tx_number || E'\n' ||
    'Pemesan: ' || v_final_customer_name ||
    CASE WHEN p_order_type = 'delivery' THEN E'\nPengiriman: Pesan Antar (' || COALESCE(p_delivery_address, '-') || ')' ELSE E'\nPengambilan: Ambil di Toko' END ||
    v_summary_lines || E'\n' ||
    'Total: Rp ' || trim(to_char(v_subtotal, '999,999,999')) ||
    CASE WHEN NULLIF(trim(COALESCE(p_note, '')), '') IS NOT NULL THEN E'\nCatatan: ' || trim(p_note) ELSE '' END;

  INSERT INTO public.chat_messages (conversation_id, sender_id, message_type, message_text, is_read)
  VALUES (v_conv_id, v_uid, 'text', v_order_msg, false);

  RETURN jsonb_build_object(
    'transaction_id', v_tx_id,
    'transaction_number', v_tx_number,
    'conversation_id', v_conv_id,
    'total', v_subtotal
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.create_customer_order(UUID, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, JSONB) TO authenticated;
