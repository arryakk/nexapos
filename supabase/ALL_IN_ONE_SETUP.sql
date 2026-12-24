-- Kasir Pintar: Initial Database Schema Migration
-- Run in Supabase SQL Editor or via `supabase db push`

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 1. STORES
CREATE TABLE IF NOT EXISTS public.stores (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_name TEXT NOT NULL,
  store_address TEXT NOT NULL DEFAULT '',
  phone TEXT NOT NULL DEFAULT '',
  owner_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  owner_name TEXT NOT NULL DEFAULT '',
  initial_investment NUMERIC(15, 2) NOT NULL DEFAULT 0,
  show_cost_price BOOLEAN NOT NULL DEFAULT false,
  show_selling_options BOOLEAN NOT NULL DEFAULT false,
  enable_barang BOOLEAN NOT NULL DEFAULT true,
  enable_jasa BOOLEAN NOT NULL DEFAULT true,
  enable_makanan BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_stores_owner_id ON public.stores(owner_id);

-- 2. PROFILES (1:1 with auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL DEFAULT '',
  email TEXT NOT NULL UNIQUE,
  role TEXT NOT NULL DEFAULT 'customer'
    CHECK (role IN ('owner', 'admin', 'kasir', 'driver', 'pj', 'customer')),
  store_id UUID REFERENCES public.stores(id) ON DELETE SET NULL,
  is_active BOOLEAN NOT NULL DEFAULT true,
  avatar_url TEXT,
  phone TEXT DEFAULT '',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_profiles_store_id ON public.profiles(store_id);
CREATE INDEX IF NOT EXISTS idx_profiles_role ON public.profiles(role);

-- 3. STAFF
CREATE TABLE IF NOT EXISTS public.staff (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  employee_name TEXT NOT NULL,
  phone TEXT NOT NULL DEFAULT '',
  position TEXT NOT NULL DEFAULT 'kasir',
  roles TEXT[] NOT NULL DEFAULT ARRAY['kasir']::TEXT[],
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_staff_store_id ON public.staff(store_id);
CREATE INDEX IF NOT EXISTS idx_staff_user_id ON public.staff(user_id);

-- 4. PRODUCTS
CREATE TABLE IF NOT EXISTS public.products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  product_name TEXT NOT NULL,
  barcode TEXT,
  category TEXT NOT NULL DEFAULT 'barang'
    CHECK (category IN ('barang', 'jasa', 'makanan')),
  purchase_price NUMERIC(15, 2) NOT NULL DEFAULT 0,
  selling_price NUMERIC(15, 2) NOT NULL DEFAULT 0,
  stock NUMERIC(15, 3) NOT NULL DEFAULT 0,
  minimum_stock NUMERIC(15, 3) NOT NULL DEFAULT 0,
  unit TEXT NOT NULL DEFAULT 'pcs'
    CHECK (unit IN ('pcs', 'box', 'kg', 'karung', 'porsi', 'jam', 'hari')),
  sell_in_gram BOOLEAN NOT NULL DEFAULT false,
  is_rental BOOLEAN NOT NULL DEFAULT false,
  rental_period_unit TEXT CHECK (rental_period_unit IN ('hour', 'day')),
  rental_require_phone BOOLEAN NOT NULL DEFAULT false,
  discount_percentage NUMERIC(5, 2) NOT NULL DEFAULT 0,
  discount_valid_until DATE,
  image_url TEXT,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_products_store_id ON public.products(store_id);
CREATE INDEX IF NOT EXISTS idx_products_barcode ON public.products(store_id, barcode);

-- 5. DRIVERS
CREATE TABLE IF NOT EXISTS public.drivers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  driver_name TEXT NOT NULL,
  phone TEXT NOT NULL DEFAULT '',
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_drivers_store_id ON public.drivers(store_id);
CREATE INDEX IF NOT EXISTS idx_drivers_user_id ON public.drivers(user_id);

-- 6. TRANSACTIONS
CREATE TABLE IF NOT EXISTS public.transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  cashier_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  cashier_name TEXT NOT NULL DEFAULT '',
  customer_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  customer_name TEXT,
  transaction_number TEXT NOT NULL,
  subtotal NUMERIC(15, 2) NOT NULL DEFAULT 0,
  discount NUMERIC(15, 2) NOT NULL DEFAULT 0,
  delivery_fee NUMERIC(15, 2) NOT NULL DEFAULT 0,
  total NUMERIC(15, 2) NOT NULL DEFAULT 0,
  payment_amount NUMERIC(15, 2) NOT NULL DEFAULT 0,
  change_amount NUMERIC(15, 2) NOT NULL DEFAULT 0,
  payment_method TEXT NOT NULL DEFAULT 'cash'
    CHECK (payment_method IN ('cash', 'qris', 'cod')),
  transaction_status TEXT NOT NULL DEFAULT 'completed'
    CHECK (transaction_status IN ('completed', 'pending', 'cancelled')),
  transaction_note TEXT,
  qris_proof_url TEXT,
  order_type TEXT NOT NULL DEFAULT 'dine-in'
    CHECK (order_type IN ('dine-in', 'delivery')),
  driver_id UUID REFERENCES public.drivers(id) ON DELETE SET NULL,
  driver_name TEXT,
  delivery_address TEXT,
  delivery_phone TEXT,
  delivery_status TEXT DEFAULT 'pending'
    CHECK (delivery_status IN ('pending', 'on_the_way', 'delivered', 'cancelled')),
  returned_items JSONB NOT NULL DEFAULT '[]'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (store_id, transaction_number)
);

CREATE INDEX IF NOT EXISTS idx_transactions_store_created ON public.transactions(store_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_cashier ON public.transactions(cashier_id);
CREATE INDEX IF NOT EXISTS idx_transactions_driver ON public.transactions(driver_id);
CREATE INDEX IF NOT EXISTS idx_transactions_customer ON public.transactions(customer_id);

-- 7. TRANSACTION ITEMS
CREATE TABLE IF NOT EXISTS public.transaction_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  transaction_id UUID NOT NULL REFERENCES public.transactions(id) ON DELETE CASCADE,
  product_id UUID REFERENCES public.products(id) ON DELETE SET NULL,
  product_name TEXT NOT NULL,
  product_category TEXT NOT NULL DEFAULT 'barang',
  unit TEXT NOT NULL DEFAULT 'pcs',
  quantity NUMERIC(15, 3) NOT NULL,
  original_price NUMERIC(15, 2) NOT NULL DEFAULT 0,
  price NUMERIC(15, 2) NOT NULL,
  cost_price NUMERIC(15, 2) NOT NULL DEFAULT 0,
  subtotal NUMERIC(15, 2) NOT NULL,
  rental_info JSONB,
  returned_quantity NUMERIC(15, 3) NOT NULL DEFAULT 0,
  refund_amount NUMERIC(15, 2) NOT NULL DEFAULT 0
);

CREATE INDEX IF NOT EXISTS idx_transaction_items_tx_id ON public.transaction_items(transaction_id);
CREATE INDEX IF NOT EXISTS idx_transaction_items_product_id ON public.transaction_items(product_id);

-- 8. RESTOCK RECORDS
CREATE TABLE IF NOT EXISTS public.restock_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  product_id UUID REFERENCES public.products(id) ON DELETE SET NULL,
  product_name TEXT NOT NULL DEFAULT '',
  staff_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  quantity NUMERIC(15, 3) NOT NULL,
  total_weight NUMERIC(15, 3),
  num_items INTEGER,
  purchase_price NUMERIC(15, 2) NOT NULL DEFAULT 0,
  total_cost NUMERIC(15, 2) NOT NULL DEFAULT 0,
  new_selling_price NUMERIC(15, 2) NOT NULL DEFAULT 0,
  profit_percentage NUMERIC(8, 2) NOT NULL DEFAULT 0,
  note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_restock_store_created ON public.restock_records(store_id, created_at DESC);

-- 9. OPERATIONAL COSTS
CREATE TABLE IF NOT EXISTS public.operational_costs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  created_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  cost_name TEXT NOT NULL,
  amount NUMERIC(15, 2) NOT NULL,
  description TEXT,
  person_in_charge TEXT NOT NULL DEFAULT '',
  pic_type TEXT NOT NULL DEFAULT 'karyawan'
    CHECK (pic_type IN ('karyawan', 'driver', 'pemilik')),
  receipt_image_url TEXT,
  cost_date DATE NOT NULL DEFAULT CURRENT_DATE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_operational_costs_store_date ON public.operational_costs(store_id, cost_date DESC);

-- 10. DISCREPANCIES (Selisih Kasir)
CREATE TABLE IF NOT EXISTS public.discrepancies (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  cashier_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  expected_amount NUMERIC(15, 2) NOT NULL DEFAULT 0,
  actual_amount NUMERIC(15, 2) NOT NULL DEFAULT 0,
  difference NUMERIC(15, 2) NOT NULL,
  note TEXT NOT NULL DEFAULT '',
  discrepancy_date DATE NOT NULL DEFAULT CURRENT_DATE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_discrepancies_store_date ON public.discrepancies(store_id, discrepancy_date DESC);

-- 11. CHAT CONVERSATIONS
CREATE TABLE IF NOT EXISTS public.chat_conversations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
  customer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  cashier_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'closed')),
  last_message TEXT,
  last_message_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_chat_conv_store_status ON public.chat_conversations(store_id, status, updated_at DESC);
CREATE INDEX IF NOT EXISTS idx_chat_conv_customer ON public.chat_conversations(customer_id, updated_at DESC);

-- 12. CHAT MESSAGES
CREATE TABLE IF NOT EXISTS public.chat_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id UUID NOT NULL REFERENCES public.chat_conversations(id) ON DELETE CASCADE,
  sender_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  message_type TEXT NOT NULL DEFAULT 'text' CHECK (message_type IN ('text', 'image', 'system')),
  message_text TEXT NOT NULL DEFAULT '',
  attachment_url TEXT,
  is_read BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_chat_messages_conv_created ON public.chat_messages(conversation_id, created_at ASC);
CREATE INDEX IF NOT EXISTS idx_chat_messages_unread ON public.chat_messages(conversation_id, is_read) WHERE is_read = false;

-- UPDATED_AT TRIGGER HELPER
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

CREATE TRIGGER trg_stores_updated_at BEFORE UPDATE ON public.stores FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_staff_updated_at BEFORE UPDATE ON public.staff FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_products_updated_at BEFORE UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_transactions_updated_at BEFORE UPDATE ON public.transactions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_chat_conversations_updated_at BEFORE UPDATE ON public.chat_conversations FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- AUTO-CREATE PROFILE ON AUTH SIGNUP
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role TEXT;
  v_full_name TEXT;
  v_phone TEXT;
BEGIN
  v_role := COALESCE(NEW.raw_user_meta_data->>'role', 'customer');
  IF v_role NOT IN ('owner', 'admin', 'kasir', 'driver', 'pj', 'customer') THEN
    v_role := 'customer';
  END IF;

  -- Prevent public self-signup from claiming privileged roles directly without backend/owner
  IF COALESCE((NEW.raw_user_meta_data->>'created_by_admin')::boolean, false) = false THEN
    v_role := 'customer';
  END IF;

  v_full_name := COALESCE(NULLIF(NEW.raw_user_meta_data->>'full_name', ''), split_part(NEW.email, '@', 1));
  v_phone := COALESCE(NEW.raw_user_meta_data->>'phone', '');

  INSERT INTO public.profiles (id, full_name, email, role, store_id, is_active, phone)
  VALUES (
    NEW.id,
    v_full_name,
    NEW.email,
    v_role,
    NULLIF(NEW.raw_user_meta_data->>'store_id', '')::UUID,
    true,
    v_phone
  )
  ON CONFLICT (id) DO NOTHING;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();
-- Kasir Pintar: Row Level Security (RLS) Policies
-- Strictly enforces store isolation, role permissions, and chat privacy via auth.uid()

-- Helper functions (SECURITY DEFINER to avoid recursive RLS lookups on profiles)
CREATE OR REPLACE FUNCTION public.current_user_role()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT role FROM public.profiles WHERE id = auth.uid();
$$;

CREATE OR REPLACE FUNCTION public.current_user_store_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT store_id FROM public.profiles WHERE id = auth.uid();
$$;

CREATE OR REPLACE FUNCTION public.current_user_is_active()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(is_active, false) FROM public.profiles WHERE id = auth.uid();
$$;

-- Enable RLS on ALL tables
ALTER TABLE public.stores ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.staff ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.drivers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transaction_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.restock_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.operational_costs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.discrepancies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chat_conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- 1. STORES
-- ============================================================
-- Customers (and active users) can browse basic store info so customers can pick a store to chat/shop
CREATE POLICY stores_select_policy ON public.stores
FOR SELECT TO authenticated
USING (
  public.current_user_is_active() AND (
    owner_id = auth.uid()
    OR id = public.current_user_store_id()
    OR public.current_user_role() = 'customer'
  )
);

-- Only authenticated active user with no store yet (or owner) can insert a store via RPC/UI
CREATE POLICY stores_insert_policy ON public.stores
FOR INSERT TO authenticated
WITH CHECK (
  public.current_user_is_active() AND owner_id = auth.uid()
);

-- Only the store owner or admin of that store can update store settings
CREATE POLICY stores_update_policy ON public.stores
FOR UPDATE TO authenticated
USING (
  public.current_user_is_active() AND (
    owner_id = auth.uid()
    OR (id = public.current_user_store_id() AND public.current_user_role() IN ('owner', 'admin'))
  )
)
WITH CHECK (
  public.current_user_is_active() AND (
    owner_id = auth.uid()
    OR (id = public.current_user_store_id() AND public.current_user_role() IN ('owner', 'admin'))
  )
);

CREATE POLICY stores_delete_policy ON public.stores
FOR DELETE TO authenticated
USING (owner_id = auth.uid());

-- ============================================================
-- 2. PROFILES
-- ============================================================
CREATE POLICY profiles_select_policy ON public.profiles
FOR SELECT TO authenticated
USING (
  id = auth.uid()
  OR (
    public.current_user_is_active()
    AND store_id IS NOT NULL
    AND store_id = public.current_user_store_id()
    AND public.current_user_role() IN ('owner', 'admin', 'kasir', 'pj')
  )
  OR (
    -- Allow store staff to see customer name/avatar in their chat conversations
    public.current_user_is_active()
    AND public.current_user_role() IN ('owner', 'admin', 'kasir')
    AND EXISTS (
      SELECT 1 FROM public.chat_conversations c
      WHERE c.customer_id = profiles.id
        AND c.store_id = public.current_user_store_id()
    )
  )
);

-- Users can update only their own non-privileged profile fields (cannot escalate role or store_id!)
CREATE POLICY profiles_update_self_policy ON public.profiles
FOR UPDATE TO authenticated
USING (id = auth.uid())
WITH CHECK (
  id = auth.uid()
  AND role = public.current_user_role()
  AND store_id IS NOT DISTINCT FROM public.current_user_store_id()
  AND is_active = public.current_user_is_active()
);

-- ============================================================
-- 3. STAFF
-- ============================================================
CREATE POLICY staff_select_policy ON public.staff
FOR SELECT TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND (
    user_id = auth.uid()
    OR public.current_user_role() IN ('owner', 'admin', 'kasir', 'pj')
  )
);

CREATE POLICY staff_insert_policy ON public.staff
FOR INSERT TO authenticated
WITH CHECK (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

CREATE POLICY staff_update_policy ON public.staff
FOR UPDATE TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
)
WITH CHECK (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

CREATE POLICY staff_delete_policy ON public.staff
FOR DELETE TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

-- ============================================================
-- 4. PRODUCTS
-- ============================================================
-- Store staff see their store products; customers can see active products for catalog browsing
CREATE POLICY products_select_policy ON public.products
FOR SELECT TO authenticated
USING (
  public.current_user_is_active() AND (
    store_id = public.current_user_store_id()
    OR (public.current_user_role() = 'customer' AND is_active = true)
  )
);

CREATE POLICY products_insert_policy ON public.products
FOR INSERT TO authenticated
WITH CHECK (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

CREATE POLICY products_update_policy ON public.products
FOR UPDATE TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
)
WITH CHECK (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

CREATE POLICY products_delete_policy ON public.products
FOR DELETE TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

-- ============================================================
-- 5. DRIVERS
-- ============================================================
CREATE POLICY drivers_select_policy ON public.drivers
FOR SELECT TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND (
    public.current_user_role() IN ('owner', 'admin', 'kasir', 'pj')
    OR user_id = auth.uid()
  )
);

CREATE POLICY drivers_insert_policy ON public.drivers
FOR INSERT TO authenticated
WITH CHECK (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

CREATE POLICY drivers_update_policy ON public.drivers
FOR UPDATE TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
)
WITH CHECK (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

CREATE POLICY drivers_delete_policy ON public.drivers
FOR DELETE TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

-- ============================================================
-- 6. TRANSACTIONS & TRANSACTION ITEMS
-- ============================================================
CREATE POLICY transactions_select_policy ON public.transactions
FOR SELECT TO authenticated
USING (
  public.current_user_is_active() AND (
    (store_id = public.current_user_store_id() AND public.current_user_role() IN ('owner', 'admin', 'kasir', 'pj'))
    OR (
      store_id = public.current_user_store_id()
      AND public.current_user_role() = 'driver'
      AND order_type = 'delivery'
      AND EXISTS (
        SELECT 1 FROM public.drivers d
        WHERE d.id = transactions.driver_id AND d.user_id = auth.uid()
      )
    )
    OR (customer_id = auth.uid())
  )
);

CREATE POLICY transactions_insert_policy ON public.transactions
FOR INSERT TO authenticated
WITH CHECK (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin', 'kasir')
);

CREATE POLICY transactions_update_policy ON public.transactions
FOR UPDATE TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND (
    public.current_user_role() IN ('owner', 'admin', 'kasir')
    OR (
      public.current_user_role() = 'driver'
      AND order_type = 'delivery'
      AND EXISTS (
        SELECT 1 FROM public.drivers d
        WHERE d.id = transactions.driver_id AND d.user_id = auth.uid()
      )
    )
  )
)
WITH CHECK (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
);

CREATE POLICY transactions_delete_policy ON public.transactions
FOR DELETE TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

-- TRANSACTION ITEMS follow parent transaction visibility
CREATE POLICY transaction_items_select_policy ON public.transaction_items
FOR SELECT TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.transactions t
    WHERE t.id = transaction_items.transaction_id
  )
);

CREATE POLICY transaction_items_insert_policy ON public.transaction_items
FOR INSERT TO authenticated
WITH CHECK (
  EXISTS (
    SELECT 1 FROM public.transactions t
    WHERE t.id = transaction_items.transaction_id
      AND t.store_id = public.current_user_store_id()
      AND public.current_user_role() IN ('owner', 'admin', 'kasir')
  )
);

CREATE POLICY transaction_items_update_policy ON public.transaction_items
FOR UPDATE TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.transactions t
    WHERE t.id = transaction_items.transaction_id
      AND t.store_id = public.current_user_store_id()
      AND public.current_user_role() IN ('owner', 'admin', 'kasir')
  )
);

CREATE POLICY transaction_items_delete_policy ON public.transaction_items
FOR DELETE TO authenticated
USING (
  EXISTS (
    SELECT 1 FROM public.transactions t
    WHERE t.id = transaction_items.transaction_id
      AND t.store_id = public.current_user_store_id()
      AND public.current_user_role() IN ('owner', 'admin')
  )
);

-- ============================================================
-- 7. RESTOCK RECORDS
-- ============================================================
CREATE POLICY restock_select_policy ON public.restock_records
FOR SELECT TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin', 'pj')
);

CREATE POLICY restock_insert_policy ON public.restock_records
FOR INSERT TO authenticated
WITH CHECK (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin', 'pj')
);

CREATE POLICY restock_delete_policy ON public.restock_records
FOR DELETE TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

-- ============================================================
-- 8. OPERATIONAL COSTS
-- ============================================================
CREATE POLICY operational_costs_select_policy ON public.operational_costs
FOR SELECT TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin', 'pj')
);

CREATE POLICY operational_costs_insert_policy ON public.operational_costs
FOR INSERT TO authenticated
WITH CHECK (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin', 'pj')
);

CREATE POLICY operational_costs_update_policy ON public.operational_costs
FOR UPDATE TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin', 'pj')
)
WITH CHECK (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin', 'pj')
);

CREATE POLICY operational_costs_delete_policy ON public.operational_costs
FOR DELETE TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

-- ============================================================
-- 9. DISCREPANCIES (Selisih Kasir)
-- ============================================================
CREATE POLICY discrepancies_select_policy ON public.discrepancies
FOR SELECT TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND (
    public.current_user_role() IN ('owner', 'admin')
    OR (public.current_user_role() = 'kasir' AND cashier_id = auth.uid())
  )
);

CREATE POLICY discrepancies_insert_policy ON public.discrepancies
FOR INSERT TO authenticated
WITH CHECK (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

CREATE POLICY discrepancies_update_policy ON public.discrepancies
FOR UPDATE TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
)
WITH CHECK (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

CREATE POLICY discrepancies_delete_policy ON public.discrepancies
FOR DELETE TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

-- ============================================================
-- 10. CHAT CONVERSATIONS
-- ============================================================
CREATE POLICY chat_conversations_select_policy ON public.chat_conversations
FOR SELECT TO authenticated
USING (
  public.current_user_is_active() AND (
    customer_id = auth.uid()
    OR (
      store_id = public.current_user_store_id()
      AND public.current_user_role() IN ('owner', 'admin', 'kasir')
    )
  )
);

CREATE POLICY chat_conversations_insert_policy ON public.chat_conversations
FOR INSERT TO authenticated
WITH CHECK (
  public.current_user_is_active() AND (
    customer_id = auth.uid()
    OR (
      store_id = public.current_user_store_id()
      AND public.current_user_role() IN ('owner', 'admin', 'kasir')
    )
  )
);

CREATE POLICY chat_conversations_update_policy ON public.chat_conversations
FOR UPDATE TO authenticated
USING (
  public.current_user_is_active() AND (
    customer_id = auth.uid()
    OR (
      store_id = public.current_user_store_id()
      AND public.current_user_role() IN ('owner', 'admin', 'kasir')
    )
  )
)
WITH CHECK (
  public.current_user_is_active() AND (
    customer_id = auth.uid()
    OR (
      store_id = public.current_user_store_id()
      AND public.current_user_role() IN ('owner', 'admin', 'kasir')
    )
  )
);

CREATE POLICY chat_conversations_delete_policy ON public.chat_conversations
FOR DELETE TO authenticated
USING (
  public.current_user_is_active()
  AND store_id = public.current_user_store_id()
  AND public.current_user_role() IN ('owner', 'admin')
);

-- ============================================================
-- 11. CHAT MESSAGES
-- ============================================================
CREATE POLICY chat_messages_select_policy ON public.chat_messages
FOR SELECT TO authenticated
USING (
  public.current_user_is_active() AND EXISTS (
    SELECT 1 FROM public.chat_conversations c
    WHERE c.id = chat_messages.conversation_id
      AND (
        c.customer_id = auth.uid()
        OR (
          c.store_id = public.current_user_store_id()
          AND public.current_user_role() IN ('owner', 'admin', 'kasir')
        )
      )
  )
);

-- Sender MUST match auth.uid() and belong to the conversation
CREATE POLICY chat_messages_insert_policy ON public.chat_messages
FOR INSERT TO authenticated
WITH CHECK (
  public.current_user_is_active()
  AND sender_id = auth.uid()
  AND EXISTS (
    SELECT 1 FROM public.chat_conversations c
    WHERE c.id = chat_messages.conversation_id
      AND c.status = 'open'
      AND (
        c.customer_id = auth.uid()
        OR (
          c.store_id = public.current_user_store_id()
          AND public.current_user_role() IN ('owner', 'admin', 'kasir')
        )
      )
  )
);

-- Recipients can mark messages as read
CREATE POLICY chat_messages_update_policy ON public.chat_messages
FOR UPDATE TO authenticated
USING (
  public.current_user_is_active() AND EXISTS (
    SELECT 1 FROM public.chat_conversations c
    WHERE c.id = chat_messages.conversation_id
      AND (
        c.customer_id = auth.uid()
        OR (
          c.store_id = public.current_user_store_id()
          AND public.current_user_role() IN ('owner', 'admin', 'kasir')
        )
      )
  )
)
WITH CHECK (
  public.current_user_is_active() AND EXISTS (
    SELECT 1 FROM public.chat_conversations c
    WHERE c.id = chat_messages.conversation_id
      AND (
        c.customer_id = auth.uid()
        OR (
          c.store_id = public.current_user_store_id()
          AND public.current_user_role() IN ('owner', 'admin', 'kasir')
        )
      )
  )
);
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
-- Kasir Pintar: Supabase Storage Buckets & Access Policies

-- Create buckets (private by default for sensitive proofs/attachments, public only for product images & avatars if needed, or signed URLs)
INSERT INTO storage.buckets (id, name, public)
VALUES
  ('avatars', 'avatars', true),
  ('product-images', 'product-images', true),
  ('receipt-proofs', 'receipt-proofs', false),
  ('chat-attachments', 'chat-attachments', false)
ON CONFLICT (id) DO NOTHING;

-- AVATARS: Authenticated users can read; users can upload/update inside their own folder `<uid>/...`
CREATE POLICY avatars_select ON storage.objects
FOR SELECT TO authenticated
USING (bucket_id = 'avatars');

CREATE POLICY avatars_insert ON storage.objects
FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'avatars'
  AND (storage.foldername(name))[1] = auth.uid()::text
);

CREATE POLICY avatars_update ON storage.objects
FOR UPDATE TO authenticated
USING (
  bucket_id = 'avatars'
  AND (storage.foldername(name))[1] = auth.uid()::text
);

-- PRODUCT IMAGES: Authenticated users can view; store owner/admin can upload/delete in `<store_id>/...`
CREATE POLICY product_images_select ON storage.objects
FOR SELECT TO authenticated
USING (bucket_id = 'product-images');

CREATE POLICY product_images_insert ON storage.objects
FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'product-images'
  AND (storage.foldername(name))[1] = public.current_user_store_id()::text
  AND public.current_user_role() IN ('owner', 'admin')
);

CREATE POLICY product_images_delete ON storage.objects
FOR DELETE TO authenticated
USING (
  bucket_id = 'product-images'
  AND (storage.foldername(name))[1] = public.current_user_store_id()::text
  AND public.current_user_role() IN ('owner', 'admin')
);

-- RECEIPT PROOFS (QRIS & Operational Receipts): Private per store (`<store_id>/...`)
CREATE POLICY receipt_proofs_select ON storage.objects
FOR SELECT TO authenticated
USING (
  bucket_id = 'receipt-proofs'
  AND (storage.foldername(name))[1] = public.current_user_store_id()::text
  AND public.current_user_role() IN ('owner', 'admin', 'kasir', 'pj')
);

CREATE POLICY receipt_proofs_insert ON storage.objects
FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'receipt-proofs'
  AND (storage.foldername(name))[1] = public.current_user_store_id()::text
  AND public.current_user_role() IN ('owner', 'admin', 'kasir', 'pj')
);

-- CHAT ATTACHMENTS: Private per conversation (`<conversation_id>/...`)
CREATE POLICY chat_attachments_select ON storage.objects
FOR SELECT TO authenticated
USING (
  bucket_id = 'chat-attachments'
  AND EXISTS (
    SELECT 1 FROM public.chat_conversations c
    WHERE c.id::text = (storage.foldername(name))[1]
      AND (
        c.customer_id = auth.uid()
        OR (
          c.store_id = public.current_user_store_id()
          AND public.current_user_role() IN ('owner', 'admin', 'kasir')
        )
      )
  )
);

CREATE POLICY chat_attachments_insert ON storage.objects
FOR INSERT TO authenticated
WITH CHECK (
  bucket_id = 'chat-attachments'
  AND EXISTS (
    SELECT 1 FROM public.chat_conversations c
    WHERE c.id::text = (storage.foldername(name))[1]
      AND c.status = 'open'
      AND (
        c.customer_id = auth.uid()
        OR (
          c.store_id = public.current_user_store_id()
          AND public.current_user_role() IN ('owner', 'admin', 'kasir')
        )
      )
  )
);
-- Kasir Pintar: Explicit PostgreSQL Schema, Table, Sequence, and Function Grants
-- Required so `authenticated` can query tables guarded by Row Level Security (RLS).

GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO service_role;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO authenticated, service_role;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO authenticated, service_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  GRANT USAGE, SELECT ON SEQUENCES TO authenticated;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  GRANT EXECUTE ON FUNCTIONS TO authenticated;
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

    v_summary_lines := v_summary_lines || E'\nâ€¢ ' || v_qty || ' ' || v_prod.unit || ' ' || v_prod.product_name || ' (Rp ' || trim(to_char(v_line_subtotal, '999,999,999')) || ')';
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
