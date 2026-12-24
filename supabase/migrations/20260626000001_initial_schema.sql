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
