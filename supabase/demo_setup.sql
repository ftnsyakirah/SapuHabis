-- =====================================================================
-- OPTIONAL: quick demo data to try the live flow.
-- 1. Register ONE Food Business and ONE Food Charity in the app.
-- 2. Put their two emails below, then run this in the Supabase SQL Editor.
--    It approves both accounts and gives the business 3 items
--    (one of them already discounted).
-- Safe to run again: it only adds the items if the business has none.
-- =====================================================================
DO $$
DECLARE
  biz_email text := 'PUT-BUSINESS-EMAIL-HERE';
  cha_email text := 'PUT-CHARITY-EMAIL-HERE';
  biz_id bigint;
BEGIN
  SELECT id INTO biz_id FROM public.users WHERE email = lower(biz_email);
  IF biz_id IS NULL THEN RAISE EXCEPTION 'No user with email %', biz_email; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.users WHERE email = lower(cha_email)) THEN
    RAISE EXCEPTION 'No user with email %', cha_email;
  END IF;

  UPDATE public.organisations SET verification_status = 'approved'
   WHERE user_id IN (SELECT id FROM public.users WHERE email IN (lower(biz_email), lower(cha_email)));

  IF NOT EXISTS (SELECT 1 FROM public.inventory_items WHERE owner_id = biz_id) THEN
    INSERT INTO public.inventory_items (owner_id, name, quantity, unit, expiry_date, price, discount_percent)
    VALUES (biz_id, 'Sliced Bread',   20, 'packs',   current_date + 2, 4.50, 0),
           (biz_id, 'Fresh Milk',     12, 'cartons', current_date + 3, 6.90, 30),
           (biz_id, 'Chicken Sandwich', 8, 'packs',  current_date + 1, 7.00, 0);
  END IF;
END $$;
