# SapuHabis! – live charity requests

Follows your flowchart. The food business's charity list updates by itself
(Supabase Realtime, plus a 15-second safety refresh).

## Install (3 steps)
1. **Supabase → SQL Editor:** paste and run `supabase/dynamic_requests.sql` once
   (safe to run again). Nothing of your teammates' tables is dropped or renamed.
2. **Copy the files** in this zip over your project (same folder names).
   Restart the Python backend (`auth_routes.py` now also returns `user_id` and
   `organisation_name`). Then `flutter pub get` and run the app.
3. *(Optional demo)* Register one Food Business and one Food Charity in the app,
   put their emails in `supabase/demo_setup.sql`, run it. It approves both and
   adds 3 items for a business that has none.

## The flow
**Food Charity:** Dashboard -> *Add Request* -> choose a food business ->
choose *Donated food* or *Discounted food* -> set quantities -> *Confirm request*
-> **My requests** shows *Waiting*; when the business confirms it turns
*Confirmed* by itself -> *Schedule pickup* -> QR ticket.

**Food Business:** *Sell* (discount requests) or *Donate* (donation requests) ->
**list of charities that requested** (new ones appear live, with a "New request
from ..." message) -> choose a charity -> its requested food -> *Confirm* ->
*Generate report* (saved in `reports`).
On the Sell list, *Set discounts* opens your existing discount screen.

## Database changes (all in dynamic_requests.sql)
- `donation_requests` + `request_type` (donate/discount), `business_id`,
  `charity_name`, `discount_percent`, `unit_price` (filled by a trigger).
  `charity_name` was already used by your Donate screen but did not exist.
- `pickup_schedules` + `donation_request_id`, `business_id`.
- 10 functions the app calls; each checks the rules (approved accounts, stock,
  not expired, discount only on discounted items, one waiting request per item).
  Confirming lowers the stock in the same step.
- Direct insert/update/delete on `donation_requests` is removed from the public
  roles; changes go through those functions.
- Realtime switched on for `donation_requests` and `pickup_schedules`.

## Other code changes
- Login remembers the user (`lib/services/session.dart`) and opens the
  **Food Business home for business accounts** (before, every login opened the
  charity dashboard).
- `FoodRepository` loads only the logged-in business's own items and requests
  (before it loaded every business's items).
- These old screens are no longer opened: `donate_screen.dart`,
  `FoodCharity/screen_supermarket.dart`, `screen_myrequest.dart`,
  `screen_pickup.dart`. They use `supermarkets` / `food_requests` and Supabase
  Auth, which your FastAPI login never signs in to. Delete them when ready.

## Known limits
- **Prototype security:** the app identifies users by the id in your login
  token, and the database functions trust the id the app sends. Someone who
  edits the app could send another user's id. For production, route these calls
  through the Python backend (it checks the token) or make Supabase accept your
  login token.
- **Not compiled:** my workspace has no Flutter SDK. Run `flutter analyze` and
  send me anything it reports.
- `backend/.env` in your upload holds live keys. Rotate them and keep `.env`
  out of Git.
