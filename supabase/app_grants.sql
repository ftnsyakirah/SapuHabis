-- =====================================================================
-- Grants the app needs (run once in Supabase SQL Editor, safe to re-run).
-- The app reads with the public "anon" key, and Supabase tables are
-- locked by default, so each table the app reads must be opened for SELECT.
-- =====================================================================

-- Food business: dashboard + Sell screen read their inventory.
GRANT SELECT ON public.inventory_items TO anon, authenticated;
DROP POLICY IF EXISTS app_read_inventory ON public.inventory_items;
CREATE POLICY app_read_inventory ON public.inventory_items
  FOR SELECT TO anon, authenticated USING (true);

-- Sell screen saves a discount: allow changing ONLY the discount column.
GRANT UPDATE (discount_percent) ON public.inventory_items TO anon, authenticated;
DROP POLICY IF EXISTS app_update_discount ON public.inventory_items;
CREATE POLICY app_update_discount ON public.inventory_items
  FOR UPDATE TO anon, authenticated USING (true) WITH CHECK (true);

-- Live updates + dashboard counts read these two tables (RLS policies for
-- them were created by dynamic_requests.sql).
GRANT SELECT ON public.donation_requests TO anon, authenticated;
GRANT SELECT ON public.pickup_schedules  TO anon, authenticated;

NOTIFY pgrst, 'reload schema';