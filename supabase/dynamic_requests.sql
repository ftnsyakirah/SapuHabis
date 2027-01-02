-- =====================================================================
-- SapuHabis!  Live charity requests  (additive migration)
--
-- Run ONCE in: Supabase dashboard -> SQL Editor -> paste -> Run.
-- It is safe to run again: every step checks whether it already exists.
-- It does NOT drop or rename any of your teammates' tables or columns.
--
-- What it adds
--   1. donation_requests gets: request_type (donate | discount),
--      business_id, charity_name, discount_percent, unit_price
--      (these are filled in automatically by a trigger).
--   2. pickup_schedules gets: donation_request_id, business_id
--   3. Functions the app calls (each one checks the rules and does the
--      whole change in one transaction):
--        list_food_businesses, list_business_items, request_items,
--        cancel_request, charities_for_business, requests_for_charity,
--        my_requests, confirm_request, schedule_pickup, generate_report
--   4. Supabase Realtime for donation_requests and pickup_schedules,
--      so the business's list changes the moment a charity requests.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. donation_requests: new columns
-- ---------------------------------------------------------------------
ALTER TABLE public.donation_requests
  ADD COLUMN IF NOT EXISTS request_type     text     NOT NULL DEFAULT 'donate',
  ADD COLUMN IF NOT EXISTS business_id      bigint   REFERENCES public.users(id),
  ADD COLUMN IF NOT EXISTS charity_name     text,
  ADD COLUMN IF NOT EXISTS discount_percent smallint NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS unit_price       numeric;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint
                 WHERE conname = 'donation_requests_request_type_check') THEN
    ALTER TABLE public.donation_requests
      ADD CONSTRAINT donation_requests_request_type_check
      CHECK (request_type IN ('donate', 'discount'));
  END IF;
END $$;

-- Fill the new columns for rows that already exist.
UPDATE public.donation_requests d
   SET business_id = i.owner_id
  FROM public.inventory_items i
 WHERE d.item_id = i.id AND d.business_id IS NULL;

UPDATE public.donation_requests d
   SET charity_name = o.name
  FROM public.organisations o
 WHERE o.user_id = d.charity_id AND d.charity_name IS NULL;

-- One waiting request per (item, charity, type). Asking again replaces it.
CREATE UNIQUE INDEX IF NOT EXISTS donation_requests_one_pending
  ON public.donation_requests (item_id, charity_id, request_type)
  WHERE status = 'pending';

CREATE INDEX IF NOT EXISTS donation_requests_business_idx
  ON public.donation_requests (business_id, request_type, status);
CREATE INDEX IF NOT EXISTS donation_requests_charity_idx
  ON public.donation_requests (charity_id, status);

-- Trigger: the database (not the phone) decides who the business is, what the
-- charity is called and which price was shown at the time of the request.
CREATE OR REPLACE FUNCTION public.donation_requests_fill()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
DECLARE
  it public.inventory_items%ROWTYPE;
BEGIN
  SELECT * INTO it FROM public.inventory_items WHERE id = NEW.item_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Item % does not exist', NEW.item_id;
  END IF;

  NEW.business_id  := it.owner_id;
  NEW.charity_name := (SELECT o.name FROM public.organisations o
                        WHERE o.user_id = NEW.charity_id);

  IF NEW.request_type = 'discount' THEN
    NEW.discount_percent := it.discount_percent;
    NEW.unit_price       := it.discounted_price;
  ELSE
    NEW.discount_percent := 0;
    NEW.unit_price       := NULL;
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS donation_requests_fill_trg ON public.donation_requests;
CREATE TRIGGER donation_requests_fill_trg
  BEFORE INSERT ON public.donation_requests
  FOR EACH ROW EXECUTE FUNCTION public.donation_requests_fill();

-- ---------------------------------------------------------------------
-- 2. pickup_schedules: link a pickup to the request it belongs to
-- ---------------------------------------------------------------------
ALTER TABLE public.pickup_schedules
  ADD COLUMN IF NOT EXISTS donation_request_id bigint
      REFERENCES public.donation_requests(id),
  ADD COLUMN IF NOT EXISTS business_id bigint REFERENCES public.users(id);

CREATE UNIQUE INDEX IF NOT EXISTS pickup_schedules_one_per_request
  ON public.pickup_schedules (donation_request_id)
  WHERE donation_request_id IS NOT NULL;

-- ---------------------------------------------------------------------
-- 3. Security
--    * The app only READS these two tables (and listens for changes).
--    * Every change goes through the functions below, which check the rules.
--    * So the direct insert/update/delete rights on donation_requests are
--      taken away from the public roles.
-- ---------------------------------------------------------------------
ALTER TABLE public.donation_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pickup_schedules  ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS live_read_donation_requests ON public.donation_requests;
CREATE POLICY live_read_donation_requests ON public.donation_requests
  FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS live_read_pickup_schedules ON public.pickup_schedules;
CREATE POLICY live_read_pickup_schedules ON public.pickup_schedules
  FOR SELECT TO anon, authenticated USING (true);

REVOKE INSERT, UPDATE, DELETE ON public.donation_requests FROM anon, authenticated;

-- ---------------------------------------------------------------------
-- 4. Functions
-- ---------------------------------------------------------------------

-- Small helper: raise a readable error unless this user is an approved
-- account of the given kind.
CREATE OR REPLACE FUNCTION public._require_account(p_user bigint, p_kind text)
RETURNS void
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
BEGIN
  IF p_user IS NULL OR NOT EXISTS (
       SELECT 1
         FROM public.users u
         JOIN public.organisations o ON o.user_id = u.id
        WHERE u.id = p_user
          AND u.account_type::text = p_kind
          AND o.verification_status::text = 'approved') THEN
    RAISE EXCEPTION 'This action needs an approved % account', replace(p_kind, '_', ' ');
  END IF;
END $$;

-- Charity: which food businesses can I request from?
CREATE OR REPLACE FUNCTION public.list_food_businesses()
RETURNS TABLE (id bigint, name text, address text, phone text,
               donate_items integer, discount_items integer)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT u.id,
         o.name::text,
         o.address,
         u.phone::text,
         COUNT(i.id) FILTER (WHERE i.quantity > 0 AND i.expiry_date >= CURRENT_DATE)::int,
         COUNT(i.id) FILTER (WHERE i.quantity > 0 AND i.expiry_date >= CURRENT_DATE
                               AND i.discount_percent > 0)::int
    FROM public.users u
    JOIN public.organisations o ON o.user_id = u.id
    LEFT JOIN public.inventory_items i ON i.owner_id = u.id
   WHERE u.account_type::text = 'food_business'
     AND o.verification_status::text = 'approved'
   GROUP BY u.id, o.name, o.address, u.phone
   ORDER BY o.name;
$$;

-- Charity: which items of this business can I ask for?
--   donate   -> every item that is in stock and not expired
--   discount -> only items the business has put a discount on
CREATE OR REPLACE FUNCTION public.list_business_items(p_business_id bigint, p_type text)
RETURNS TABLE (id bigint, name text, unit text, quantity integer, expiry_date date,
               price numeric, discount_percent smallint, discounted_price numeric,
               image_url text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT i.id, i.name, i.unit, i.quantity, i.expiry_date, i.price,
         i.discount_percent, i.discounted_price, i.image_url
    FROM public.inventory_items i
   WHERE i.owner_id = p_business_id
     AND i.quantity > 0
     AND i.expiry_date >= CURRENT_DATE
     AND (p_type <> 'discount' OR i.discount_percent > 0)
   ORDER BY i.expiry_date, i.name;
$$;

-- Charity: send a request.  p_items = [{"item_id": 3, "quantity": 5}, ...]
-- Returns how many lines were saved.
CREATE OR REPLACE FUNCTION public.request_items(
  p_charity_id bigint, p_business_id bigint, p_type text, p_items jsonb)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  el     jsonb;
  it     public.inventory_items%ROWTYPE;
  v_qty  integer;
  v_n    integer := 0;
BEGIN
  PERFORM public._require_account(p_charity_id,  'charity');
  PERFORM public._require_account(p_business_id, 'food_business');

  IF p_type NOT IN ('donate', 'discount') THEN
    RAISE EXCEPTION 'Request type must be donate or discount';
  END IF;
  IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array'
     OR jsonb_array_length(p_items) = 0 THEN
    RAISE EXCEPTION 'Choose at least one item';
  END IF;
  IF jsonb_array_length(p_items) > 50 THEN
    RAISE EXCEPTION 'Too many items in one request';
  END IF;

  FOR el IN SELECT * FROM jsonb_array_elements(p_items) LOOP
    SELECT * INTO it FROM public.inventory_items
     WHERE id = (el->>'item_id')::bigint;
    IF NOT FOUND OR it.owner_id <> p_business_id THEN
      RAISE EXCEPTION 'An item does not belong to this food business';
    END IF;

    v_qty := (el->>'quantity')::integer;
    IF v_qty IS NULL OR v_qty <= 0 THEN
      RAISE EXCEPTION 'Quantity for % must be at least 1', it.name;
    END IF;
    IF it.expiry_date < CURRENT_DATE THEN
      RAISE EXCEPTION '% has already expired', it.name;
    END IF;
    IF v_qty > it.quantity THEN
      RAISE EXCEPTION 'Only % % of % left', it.quantity, it.unit, it.name;
    END IF;
    IF p_type = 'discount' AND it.discount_percent <= 0 THEN
      RAISE EXCEPTION '% is not on discount', it.name;
    END IF;

    INSERT INTO public.donation_requests
           (item_id, charity_id, quantity, request_type, status)
    VALUES (it.id, p_charity_id, v_qty, p_type, 'pending')
    ON CONFLICT (item_id, charity_id, request_type) WHERE status = 'pending'
    DO UPDATE SET quantity = EXCLUDED.quantity,
                  created_at = now();
    v_n := v_n + 1;
  END LOOP;

  RETURN v_n;
END $$;

-- Charity: cancel a request that is still waiting.
CREATE OR REPLACE FUNCTION public.cancel_request(p_charity_id bigint, p_request_id bigint)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  r public.donation_requests%ROWTYPE;
BEGIN
  SELECT * INTO r FROM public.donation_requests WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND OR r.charity_id <> p_charity_id THEN
    RAISE EXCEPTION 'Request not found';
  END IF;
  IF r.status <> 'pending' THEN
    RAISE EXCEPTION 'Only a waiting request can be cancelled';
  END IF;
  UPDATE public.donation_requests SET status = 'cancelled' WHERE id = r.id;
END $$;

-- Business: the list of charities that asked me (donate or discount).
CREATE OR REPLACE FUNCTION public.charities_for_business(p_business_id bigint, p_type text)
RETURNS TABLE (charity_id bigint, charity_name text, address text,
               pending_lines integer, pending_units integer,
               confirmed_lines integer, last_request_at timestamptz)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT d.charity_id,
         COALESCE(MAX(d.charity_name), MAX(o.name::text), 'Charity'),
         MAX(o.address),
         COUNT(*) FILTER (WHERE d.status = 'pending')::int,
         COALESCE(SUM(d.quantity) FILTER (WHERE d.status = 'pending'), 0)::int,
         COUNT(*) FILTER (WHERE d.status = 'confirmed')::int,
         MAX(d.created_at)
    FROM public.donation_requests d
    LEFT JOIN public.organisations o ON o.user_id = d.charity_id
   WHERE d.business_id = p_business_id
     AND d.request_type = p_type
     AND d.status IN ('pending', 'confirmed')
   GROUP BY d.charity_id
   ORDER BY 5 DESC, 7 DESC;   -- waiting units first, then newest
$$;

-- Business: the food one charity asked for.
CREATE OR REPLACE FUNCTION public.requests_for_charity(
  p_business_id bigint, p_charity_id bigint, p_type text)
RETURNS TABLE (id bigint, item_id bigint, item_name text, unit text,
               image_url text, quantity integer, stock integer, status text,
               discount_percent smallint, unit_price numeric, price numeric,
               created_at timestamptz, confirmed_at timestamptz)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT d.id, d.item_id, i.name, i.unit, i.image_url, d.quantity, i.quantity,
         d.status, d.discount_percent, d.unit_price, i.price,
         d.created_at, d.confirmed_at
    FROM public.donation_requests d
    JOIN public.inventory_items i ON i.id = d.item_id
   WHERE d.business_id = p_business_id
     AND d.charity_id  = p_charity_id
     AND d.request_type = p_type
     AND d.status IN ('pending', 'confirmed')
   ORDER BY (d.status = 'pending') DESC, d.created_at DESC;
$$;

-- Charity: all of my requests with their pickup (if scheduled).
CREATE OR REPLACE FUNCTION public.my_requests(p_charity_id bigint)
RETURNS TABLE (id bigint, request_type text, status text, quantity integer,
               item_name text, unit text, image_url text,
               business_id bigint, business_name text,
               discount_percent smallint, unit_price numeric,
               created_at timestamptz, confirmed_at timestamptz,
               pickup_id bigint, pickup_time timestamptz, pickup_status text,
               pickup_code text, qr_data text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT d.id, d.request_type, d.status, d.quantity, i.name, i.unit, i.image_url,
         d.business_id, o.name::text, d.discount_percent, d.unit_price,
         d.created_at, d.confirmed_at,
         p.id, p.pickup_time, p.status, p.pickup_code, p.qr_data
    FROM public.donation_requests d
    JOIN public.inventory_items i ON i.id = d.item_id
    LEFT JOIN public.organisations o ON o.user_id = d.business_id
    LEFT JOIN public.pickup_schedules p ON p.donation_request_id = d.id
   WHERE d.charity_id = p_charity_id
   ORDER BY d.created_at DESC
   LIMIT 200;
$$;

-- Business: confirm a request. Locks the row and the stock so two people
-- pressing Confirm at once cannot give away more than is in stock.
CREATE OR REPLACE FUNCTION public.confirm_request(p_business_id bigint, p_request_id bigint)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  r  public.donation_requests%ROWTYPE;
  it public.inventory_items%ROWTYPE;
BEGIN
  PERFORM public._require_account(p_business_id, 'food_business');

  SELECT * INTO r FROM public.donation_requests WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND OR r.business_id <> p_business_id THEN
    RAISE EXCEPTION 'Request not found';
  END IF;
  IF r.status <> 'pending' THEN
    RAISE EXCEPTION 'This request is already %', r.status;
  END IF;

  SELECT * INTO it FROM public.inventory_items WHERE id = r.item_id FOR UPDATE;
  IF it.expiry_date < CURRENT_DATE THEN
    RAISE EXCEPTION '% has already expired', it.name;
  END IF;
  IF it.quantity < r.quantity THEN
    RAISE EXCEPTION 'Only % % of % left, cannot confirm %',
                    it.quantity, it.unit, it.name, r.quantity;
  END IF;

  UPDATE public.inventory_items SET quantity = quantity - r.quantity WHERE id = it.id;
  UPDATE public.donation_requests
     SET status = 'confirmed', confirmed_at = now()
   WHERE id = r.id;
END $$;

-- Charity: choose the pickup time for a confirmed request.
-- Returns the pickup as json (with the code / QR text for the screen).
CREATE OR REPLACE FUNCTION public.schedule_pickup(
  p_charity_id bigint, p_request_id bigint, p_pickup_time timestamptz)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  r    public.donation_requests%ROWTYPE;
  it   public.inventory_items%ROWTYPE;
  v_code text;
  v_id   bigint;
BEGIN
  SELECT * INTO r FROM public.donation_requests WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND OR r.charity_id <> p_charity_id THEN
    RAISE EXCEPTION 'Request not found';
  END IF;
  IF r.status <> 'confirmed' THEN
    RAISE EXCEPTION 'The food business has not confirmed this request yet';
  END IF;
  IF EXISTS (SELECT 1 FROM public.pickup_schedules WHERE donation_request_id = r.id) THEN
    RAISE EXCEPTION 'A pickup is already scheduled for this request';
  END IF;
  IF p_pickup_time IS NULL OR p_pickup_time < now() - interval '5 minutes' THEN
    RAISE EXCEPTION 'Choose a pickup time in the future';
  END IF;

  SELECT * INTO it FROM public.inventory_items WHERE id = r.item_id;
  v_code := upper(substr(md5(random()::text || clock_timestamp()::text), 1, 6));

  INSERT INTO public.pickup_schedules
         (donation_request_id, business_id, charity_user_id, food_bank_name,
          item_name, item_meta, quantity, pickup_time, status, pickup_code, qr_data)
  VALUES (r.id, r.business_id, r.charity_id, r.charity_name,
          it.name, r.quantity || ' ' || it.unit, r.quantity, p_pickup_time,
          'scheduled', v_code, 'SAPUHABIS|' || r.id || '|' || v_code)
  RETURNING id INTO v_id;

  RETURN jsonb_build_object('id', v_id, 'pickup_code', v_code,
                            'qr_data', 'SAPUHABIS|' || r.id || '|' || v_code,
                            'pickup_time', p_pickup_time);
END $$;

-- Business: build (and save) the report for one charity.
CREATE OR REPLACE FUNCTION public.generate_report(
  p_business_id bigint, p_charity_id bigint, p_type text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_lines jsonb;
  v_data  jsonb;
  v_id    bigint;
  v_name  text;
BEGIN
  PERFORM public._require_account(p_business_id, 'food_business');
  IF p_type NOT IN ('donate', 'discount') THEN
    RAISE EXCEPTION 'Report type must be donate or discount';
  END IF;

  SELECT COALESCE(MAX(d.charity_name), 'Charity') INTO v_name
    FROM public.donation_requests d
   WHERE d.business_id = p_business_id AND d.charity_id = p_charity_id;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'request_id', d.id,
           'item', i.name,
           'unit', i.unit,
           'quantity', d.quantity,
           'status', d.status,
           'list_price', i.price,
           'discount_percent', d.discount_percent,
           'unit_price', COALESCE(d.unit_price, i.price),
           'line_value', round(d.quantity * COALESCE(d.unit_price, i.price), 2),
           'requested_at', d.created_at,
           'confirmed_at', d.confirmed_at) ORDER BY d.created_at), '[]'::jsonb)
    INTO v_lines
    FROM public.donation_requests d
    JOIN public.inventory_items i ON i.id = d.item_id
   WHERE d.business_id = p_business_id
     AND d.charity_id  = p_charity_id
     AND d.request_type = p_type
     AND d.status IN ('pending', 'confirmed');

  IF jsonb_array_length(v_lines) = 0 THEN
    RAISE EXCEPTION 'There are no requests from this charity to report';
  END IF;

  SELECT jsonb_build_object(
           'type', p_type,
           'charity_id', p_charity_id,
           'charity_name', v_name,
           'generated_at', now(),
           'lines', v_lines,
           'totals', jsonb_build_object(
              'requests',        jsonb_array_length(v_lines),
              'confirmed_lines', COUNT(*) FILTER (WHERE l->>'status' = 'confirmed'),
              'pending_lines',   COUNT(*) FILTER (WHERE l->>'status' = 'pending'),
              'confirmed_units', COALESCE(SUM((l->>'quantity')::int)
                                   FILTER (WHERE l->>'status' = 'confirmed'), 0),
              'confirmed_value', COALESCE(SUM((l->>'line_value')::numeric)
                                   FILTER (WHERE l->>'status' = 'confirmed'), 0),
              'confirmed_savings', COALESCE(SUM(
                   (l->>'quantity')::int * ((l->>'list_price')::numeric - (l->>'unit_price')::numeric))
                                   FILTER (WHERE l->>'status' = 'confirmed'), 0)))
    INTO v_data
    FROM jsonb_array_elements(v_lines) AS l;

  INSERT INTO public.reports (owner_id, data) VALUES (p_business_id, v_data)
  RETURNING id INTO v_id;

  RETURN v_data || jsonb_build_object('report_id', v_id);
END $$;

-- Only the app roles may call the functions; the helper stays private.
REVOKE ALL ON FUNCTION
  public._require_account(bigint, text),
  public.donation_requests_fill()
  FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
  public.list_food_businesses(),
  public.list_business_items(bigint, text),
  public.request_items(bigint, bigint, text, jsonb),
  public.cancel_request(bigint, bigint),
  public.charities_for_business(bigint, text),
  public.requests_for_charity(bigint, bigint, text),
  public.my_requests(bigint),
  public.confirm_request(bigint, bigint),
  public.schedule_pickup(bigint, bigint, timestamptz),
  public.generate_report(bigint, bigint, text)
  FROM PUBLIC;

GRANT EXECUTE ON FUNCTION
  public.list_food_businesses(),
  public.list_business_items(bigint, text),
  public.request_items(bigint, bigint, text, jsonb),
  public.cancel_request(bigint, bigint),
  public.charities_for_business(bigint, text),
  public.requests_for_charity(bigint, bigint, text),
  public.my_requests(bigint),
  public.confirm_request(bigint, bigint),
  public.schedule_pickup(bigint, bigint, timestamptz),
  public.generate_report(bigint, bigint, text)
  TO anon, authenticated;

-- ---------------------------------------------------------------------
-- 5. Realtime: the business's list updates the moment a charity requests
-- ---------------------------------------------------------------------
ALTER TABLE public.donation_requests REPLICA IDENTITY FULL;
ALTER TABLE public.pickup_schedules  REPLICA IDENTITY FULL;

DO $$
DECLARE t text;
BEGIN
  IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    FOREACH t IN ARRAY ARRAY['donation_requests', 'pickup_schedules'] LOOP
      IF NOT EXISTS (SELECT 1 FROM pg_publication_tables
                      WHERE pubname = 'supabase_realtime'
                        AND schemaname = 'public' AND tablename = t) THEN
        EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', t);
      END IF;
    END LOOP;
  END IF;
END $$;

-- Make the new functions visible to the app right away.
NOTIFY pgrst, 'reload schema';
