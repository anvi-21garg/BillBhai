# FastAPI and Supabase

1. Run `outputs/billbhai_supabase.sql` in the Supabase SQL Editor.
2. Copy `.env.example` to `.env`; set `SUPABASE_URL`, `SUPABASE_KEY`, `DEMO_USER_ID`, and `GEMINI_API_KEY`. Keep `.env` private.
3. Install dependencies with `py -m pip install -r requirements.txt`.
4. Run the API with `py -m uvicorn main:app --reload`. Check `http://127.0.0.1:8000/api/health`.
5. Serve the website in another terminal with `py -m http.server 5500`.

The API maps the interface to `merchants`, `receipts`, `receipt_items`, `return_windows`, `warranties`, `subscriptions`, `coupons`, `wishlist_items`, `price_history`, and `reminders`. It uses the first sample user (`a0000000-0000-0000-0000-000000000001`). The login/signup UI is still a demo, not Supabase Auth.

For the current local demo that uses the anon key, the Supabase SQL role needs table grants for the API's data tables. If you receive a permission-denied error, run the following in the SQL Editor:

```sql
grant select, insert, update, delete on public.receipts, public.receipt_items, public.return_windows, public.warranties, public.subscriptions, public.coupons, public.wishlist_items, public.price_history, public.reminders to anon;
grant select, insert on public.merchants to anon;
```

These broad grants are only appropriate for the single-user presentation database. Do not use this demo API or grant setup for real customer data.
