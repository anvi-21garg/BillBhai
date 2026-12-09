# BillBhai

A receipt and post-purchase tracker demo: bills, return windows, warranties, subscriptions, coupons, wishlist price tracking, and Gemini-powered receipt scanning.

## Run locally

1. In Supabase SQL Editor, run `outputs/billbhai_supabase.sql`.
2. Copy `.env.example` to `.env` and add your Supabase URL/key and a Gemini API key from [Google AI Studio](https://aistudio.google.com/apikey). Set `GEMINI_MODEL=gemini-3.8-flash`; the Gemini key stays on the FastAPI server.
3. Install dependencies: `py -m pip install -r requirements.txt`.
4. Start the API from this folder: `py -m uvicorn main:app --reload`.
5. In a second terminal, start the website: `py -m http.server 5500`.
6. Open `http://localhost:5500`, log in with the demo email `saumya@example.com`, then add a receipt and choose **Scan receipt with Gemini**. Review and correct the extracted fields before saving.

The OCR endpoint accepts JPG, PNG, WEBP, and PDF files up to 10 MB. The receipt file is sent to Google Gemini for extraction and is not stored by this app; extracted data is shown for review. Scan results and receipt items are saved when you confirm the form.

## Demo limits

The login screen is a front-end demo, and the API is restricted to the sample user ID in the SQL. New demo signups use browser-local storage. The Amazon extension checks price when a tracked product page is revisited. Real account authentication, per-user authorization, hosted deployment, receipt-file storage, and automatic price polling are not configured.

See [README_BACKEND.md](README_BACKEND.md) for the Supabase/API details and [README_EXTENSION.md](README_EXTENSION.md) for Chrome extension setup.
