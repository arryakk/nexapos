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
