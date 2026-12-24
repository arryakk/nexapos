-- Kasir Pintar: Atomic RPC Functions, Triggers & Realtime Publication

-- 1. Register a new store for an authenticated user (upgrades profile to 'owner')
CREATE OR REPLACE FUNCTION public.register_store_owner(
  p_store_name TEXT,
  p_store_address TEXT,
  p_phone TEXT,
  p_owner_name TEXT
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_store_id UUID;
  v_existing_store UUID;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  SELECT store_id INTO v_existing_store FROM public.profiles WHERE id = v_uid;
  IF v_existing_store IS NOT NULL THEN
    RETURN v_existing_store;
  END IF;

  INSERT INTO public.stores (store_name, store_address, phone, owner_id, owner_name)
  VALUES (p_store_name, p_store_address, p_phone, v_uid, p_owner_name)
  RETURNING id INTO v_store_id;

  UPDATE public.profiles
  SET role = 'owner',
      store_id = v_store_id,
      full_name = COALESCE(NULLIF(p_owner_name, ''), full_name),
      phone = COALESCE(NULLIF(p_phone, ''), phone),
      is_active = true
  WHERE id = v_uid;

  INSERT INTO public.staff (user_id, store_id, employee_name, phone, position, roles, is_active)
  VALUES (v_uid, v_store_id, p_owner_name, p_phone, 'owner', ARRAY['admin','kasir','driver','pj']::TEXT[], true);

  RETURN v_store_id;
END;
$$;

-- 2. Atomic POS Transaction creation (Idempotent via transaction_number, checks & deducts stock)
CREATE OR REPLACE FUNCTION public.create_pos_transaction(
  p_store_id UUID,
  p_transaction_number TEXT,
  p_cashier_name TEXT,
  p_customer_name TEXT,
  p_subtotal NUMERIC,
  p_discount NUMERIC,
  p_delivery_fee NUMERIC,
  p_total NUMERIC,
  p_payment_amount NUMERIC,
  p_change_amount NUMERIC,
  p_payment_method TEXT,
  p_transaction_status TEXT,
  p_transaction_note TEXT,
  p_qris_proof_url TEXT,
  p_order_type TEXT,
  p_driver_id UUID,
  p_driver_name TEXT,
  p_delivery_address TEXT,
  p_delivery_phone TEXT,
  p_items JSONB
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_role TEXT;
  v_user_store UUID;
  v_existing_id UUID;
  v_tx_id UUID;
  v_item JSONB;
  v_prod RECORD;
  v_qty NUMERIC(15,3);
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  SELECT role, store_id INTO v_role, v_user_store
  FROM public.profiles
  WHERE id = v_uid AND is_active = true;

  IF v_user_store IS DISTINCT FROM p_store_id OR v_role NOT IN ('owner', 'admin', 'kasir') THEN
    RAISE EXCEPTION 'Forbidden: invalid store or role';
  END IF;

  -- Idempotency guard for offline sync
  SELECT id INTO v_existing_id
  FROM public.transactions
  WHERE store_id = p_store_id AND transaction_number = p_transaction_number;

  IF v_existing_id IS NOT NULL THEN
    RETURN v_existing_id;
  END IF;

  INSERT INTO public.transactions (
    store_id, cashier_id, cashier_name, customer_name, transaction_number,
    subtotal, discount, delivery_fee, total, payment_amount, change_amount,
    payment_method, transaction_status, transaction_note, qris_proof_url,
    order_type, driver_id, driver_name, delivery_address, delivery_phone,
    delivery_status
  )
  VALUES (
    p_store_id, v_uid, p_cashier_name, p_customer_name, p_transaction_number,
    p_subtotal, p_discount, p_delivery_fee, p_total, p_payment_amount, p_change_amount,
    p_payment_method, p_transaction_status, p_transaction_note, p_qris_proof_url,
    p_order_type, p_driver_id, p_driver_name, p_delivery_address, p_delivery_phone,
    CASE WHEN p_order_type = 'delivery' THEN 'pending' ELSE NULL END
  )
  RETURNING id INTO v_tx_id;

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_qty := COALESCE((v_item->>'quantity')::NUMERIC(15,3), 1);

    IF (v_item->>'product_id') IS NOT NULL AND (v_item->>'product_id') <> '' THEN
      SELECT * INTO v_prod
      FROM public.products
      WHERE id = (v_item->>'product_id')::UUID AND store_id = p_store_id
      FOR UPDATE;

      IF FOUND THEN
        IF v_prod.category = 'barang' THEN
          IF v_prod.stock < v_qty THEN
            RAISE EXCEPTION 'Stok tidak mencukupi untuk produk % (sisa: %, diminta: %)',
              v_prod.product_name, v_prod.stock, v_qty;
          END IF;
          UPDATE public.products
          SET stock = stock - v_qty
          WHERE id = v_prod.id;
        END IF;
      END IF;
    END IF;

    INSERT INTO public.transaction_items (
      transaction_id, product_id, product_name, product_category, unit,
      quantity, original_price, price, cost_price, subtotal, rental_info
    )
    VALUES (
      v_tx_id,
      NULLIF(v_item->>'product_id', '')::UUID,
      COALESCE(v_item->>'product_name', 'Produk'),
      COALESCE(v_item->>'product_category', 'barang'),
      COALESCE(v_item->>'unit', 'pcs'),
      v_qty,
      COALESCE((v_item->>'original_price')::NUMERIC(15,2), (v_item->>'price')::NUMERIC(15,2), 0),
      COALESCE((v_item->>'price')::NUMERIC(15,2), 0),
      COALESCE((v_item->>'cost_price')::NUMERIC(15,2), 0),
      COALESCE((v_item->>'subtotal')::NUMERIC(15,2), 0),
      v_item->'rental_info'
    );
  END LOOP;

  RETURN v_tx_id;
END;
$$;

-- 3. Cancel transaction and restore stock atomically
CREATE OR REPLACE FUNCTION public.cancel_pos_transaction(p_transaction_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_role TEXT;
  v_user_store UUID;
  v_tx RECORD;
  v_item RECORD;
BEGIN
  SELECT role, store_id INTO v_role, v_user_store
  FROM public.profiles
  WHERE id = v_uid AND is_active = true;

  SELECT * INTO v_tx FROM public.transactions WHERE id = p_transaction_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Transaction not found';
  END IF;

  IF v_tx.store_id IS DISTINCT FROM v_user_store OR v_role NOT IN ('owner', 'admin', 'kasir') THEN
    RAISE EXCEPTION 'Forbidden';
  END IF;

  IF v_tx.transaction_status = 'cancelled' THEN
    RETURN;
  END IF;

  FOR v_item IN SELECT * FROM public.transaction_items WHERE transaction_id = p_transaction_id
  LOOP
    IF v_item.product_id IS NOT NULL AND v_item.product_category = 'barang' THEN
      UPDATE public.products
      SET stock = stock + GREATEST(0, v_item.quantity - v_item.returned_quantity)
      WHERE id = v_item.product_id AND store_id = v_tx.store_id;
    END IF;
  END LOOP;

  UPDATE public.transactions
  SET transaction_status = 'cancelled',
      delivery_status = CASE WHEN order_type = 'delivery' THEN 'cancelled' ELSE delivery_status END
  WHERE id = p_transaction_id;
END;
$$;

-- 4. Process Return (Retur Barang: 90% refund, restores stock, records returned_items)
CREATE OR REPLACE FUNCTION public.process_pos_return(
  p_transaction_id UUID,
  p_return_items JSONB -- array of { item_id, quantity }
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_role TEXT;
  v_user_store UUID;
  v_tx RECORD;
  v_req JSONB;
  v_item RECORD;
  v_ret_qty NUMERIC(15,3);
  v_available NUMERIC(15,3);
  v_refund NUMERIC(15,2);
  v_total_refund NUMERIC(15,2) := 0;
  v_returned_log JSONB;
  v_remaining_subtotal NUMERIC(15,2) := 0;
  v_new_total NUMERIC(15,2);
BEGIN
  SELECT role, store_id INTO v_role, v_user_store
  FROM public.profiles WHERE id = v_uid AND is_active = true;

  SELECT * INTO v_tx FROM public.transactions WHERE id = p_transaction_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Transaction not found';
  END IF;

  IF v_tx.store_id IS DISTINCT FROM v_user_store OR v_role NOT IN ('owner', 'admin', 'kasir') THEN
    RAISE EXCEPTION 'Forbidden';
  END IF;

  IF v_tx.transaction_status = 'cancelled' THEN
    RAISE EXCEPTION 'Cannot return a cancelled transaction';
  END IF;

  v_returned_log := COALESCE(v_tx.returned_items, '[]'::jsonb);

  FOR v_req IN SELECT * FROM jsonb_array_elements(p_return_items)
  LOOP
    v_ret_qty := COALESCE((v_req->>'quantity')::NUMERIC(15,3), 0);
    IF v_ret_qty <= 0 THEN
      CONTINUE;
    END IF;

    SELECT * INTO v_item
    FROM public.transaction_items
    WHERE id = (v_req->>'item_id')::UUID AND transaction_id = p_transaction_id
    FOR UPDATE;

    IF NOT FOUND THEN
      CONTINUE;
    END IF;

    v_available := v_item.quantity - v_item.returned_quantity;
    IF v_ret_qty > v_available THEN
      v_ret_qty := v_available;
    END IF;

    IF v_ret_qty <= 0 THEN
      CONTINUE;
    END IF;

    v_refund := ROUND((v_item.price * v_ret_qty) * 0.9, 2);
    v_total_refund := v_total_refund + v_refund;

    UPDATE public.transaction_items
    SET returned_quantity = returned_quantity + v_ret_qty,
        refund_amount = refund_amount + v_refund
    WHERE id = v_item.id;

    IF v_item.product_id IS NOT NULL AND v_item.product_category = 'barang' THEN
      UPDATE public.products
      SET stock = stock + v_ret_qty
      WHERE id = v_item.product_id AND store_id = v_tx.store_id;
    END IF;

    v_returned_log := v_returned_log || jsonb_build_object(
      'item_id', v_item.id,
      'product_name', v_item.product_name,
      'quantity', v_ret_qty,
      'refund_amount', v_refund,
      'returned_at', now()
    );
  END LOOP;

  SELECT COALESCE(SUM((quantity - returned_quantity) * price), 0)
  INTO v_remaining_subtotal
  FROM public.transaction_items
  WHERE transaction_id = p_transaction_id;

  v_new_total := GREATEST(0, v_remaining_subtotal - LEAST(v_tx.discount, v_remaining_subtotal) + COALESCE(v_tx.delivery_fee, 0));

  UPDATE public.transactions
  SET returned_items = v_returned_log,
      subtotal = v_remaining_subtotal,
      total = v_new_total,
      transaction_status = CASE WHEN v_remaining_subtotal <= 0 THEN 'cancelled' ELSE transaction_status END
  WHERE id = p_transaction_id;

  RETURN jsonb_build_object(
    'transaction_id', p_transaction_id,
    'total_refund', v_total_refund,
    'new_total', v_new_total
  );
END;
$$;

-- 5. Atomic Restock
CREATE OR REPLACE FUNCTION public.record_restock(
  p_store_id UUID,
  p_product_id UUID,
  p_quantity NUMERIC,
  p_total_weight NUMERIC,
  p_num_items INTEGER,
  p_total_cost NUMERIC,
  p_new_selling_price NUMERIC,
  p_note TEXT DEFAULT ''
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_role TEXT;
  v_user_store UUID;
  v_prod RECORD;
  v_unit_cost NUMERIC(15,2);
  v_profit_pct NUMERIC(8,2);
  v_record_id UUID;
BEGIN
  SELECT role, store_id INTO v_role, v_user_store
  FROM public.profiles WHERE id = v_uid AND is_active = true;

  IF v_user_store IS DISTINCT FROM p_store_id OR v_role NOT IN ('owner', 'admin', 'pj') THEN
    RAISE EXCEPTION 'Forbidden';
  END IF;

  IF p_quantity <= 0 THEN
    RAISE EXCEPTION 'Quantity must be greater than zero';
  END IF;

  SELECT * INTO v_prod FROM public.products WHERE id = p_product_id AND store_id = p_store_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Product not found';
  END IF;

  v_unit_cost := ROUND(p_total_cost / p_quantity, 2);
  IF v_unit_cost > 0 THEN
    v_profit_pct := ROUND(((p_new_selling_price - v_unit_cost) / v_unit_cost) * 100, 2);
  ELSE
    v_profit_pct := 0;
  END IF;

  INSERT INTO public.restock_records (
    store_id, product_id, product_name, staff_id, quantity, total_weight,
    num_items, purchase_price, total_cost, new_selling_price, profit_percentage, note
  )
  VALUES (
    p_store_id, p_product_id, v_prod.product_name, v_uid, p_quantity, p_total_weight,
    p_num_items, v_unit_cost, p_total_cost, p_new_selling_price, v_profit_pct, p_note
  )
  RETURNING id INTO v_record_id;

  UPDATE public.products
  SET stock = stock + p_quantity,
      purchase_price = v_unit_cost,
      selling_price = p_new_selling_price
  WHERE id = p_product_id;

  RETURN v_record_id;
END;
$$;

-- 6. Trigger to update chat_conversations last_message on new chat_message
CREATE OR REPLACE FUNCTION public.update_conversation_last_message()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE public.chat_conversations
  SET last_message = CASE
        WHEN NEW.message_type = 'image' AND (NEW.message_text IS NULL OR NEW.message_text = '') THEN '[Gambar]'
        ELSE NEW.message_text
      END,
      last_message_at = NEW.created_at,
      updated_at = now()
  WHERE id = NEW.conversation_id;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_chat_message_update_conv ON public.chat_messages;
CREATE TRIGGER trg_chat_message_update_conv
  AFTER INSERT ON public.chat_messages
  FOR EACH ROW EXECUTE FUNCTION public.update_conversation_last_message();

-- 7. Enable Supabase Realtime on chat tables (and products/transactions for live updates)
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    BEGIN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.chat_messages;
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
    BEGIN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.chat_conversations;
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
    BEGIN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.transactions;
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
    BEGIN
      ALTER PUBLICATION supabase_realtime ADD TABLE public.products;
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
  END IF;
END $$;
