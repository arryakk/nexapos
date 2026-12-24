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
