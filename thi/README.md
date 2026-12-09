# BillBhai

**Bill Bhool Gaye? Bhai yaad rakhega.** BillBhai helps people keep purchase paperwork and the important dates attached to it in one place.

## Problem statement

> People often lose track of their bills and receipts after making purchases. As a result, they miss important warranty deadlines, return/exchange windows, coupons, discounts, cashback offers, and subscription dates.

This is the problem statement from the BillBhai presentation. When purchase details are scattered across paper receipts, inboxes, and apps, it is easy to forget a deadline or renewal.

## Our solution

BillBhai is a post-purchase organizer. It provides a dashboard for receipts, reminders, subscriptions, coupons, a calendar, and a wishlist. A user can upload a receipt and use Gemini OCR to extract purchase details, review and correct them, then save them. The calendar brings upcoming dates together. The optional Chrome extension can track an Amazon product and report a price drop when the product page is visited again.

The current build is a hackathon/demo prototype. The login and signup flow is demo-only, the FastAPI service is restricted to the sample Supabase user, and the extension checks a product when it is revisited. See [Current limitations](#current-limitations).

## Features

- Landing page, demo login/signup, and responsive dashboard UI.
- Add, view, search, and categorize receipts; track return, warranty, service, coupon, and other dates.
- Gemini-powered receipt OCR for JPG, PNG, WEBP, and PDF files up to 10 MB. Extracted values are editable and should be reviewed before saving.
- Subscriptions, coupons, reminders, and wishlist management.
- Calendar and upcoming-deadline views with specific item and service names.
- Supabase persistence through the FastAPI backend for the sample demo account.
- Chrome extension for tracking Amazon India and Amazon US items and checking for price drops on a later visit.

## Technology stack

| Layer | Technology |
| --- | --- |
| User interface | HTML, CSS, vanilla JavaScript |
| API | Python, FastAPI, Uvicorn |
| Database | Supabase (PostgreSQL) |
| Receipt OCR | Google Gemini Developer API (`google-genai`) |
| Browser extension | Chrome Extension Manifest V3, JavaScript |

## Project structure

```text
.
├── index.html                     # Website, styles, and frontend behavior
├── main.py                        # FastAPI API, Supabase operations, Gemini OCR
├── requirements.txt               # Python dependencies
├── .env.example                   # Environment variable template (no real keys)
├── outputs/
│   └── billbhai_supabase.sql       # Database schema and sample records
├── assets/                         # Website artwork and logo assets
├── extension/                      # Chrome Amazon price-check extension
├── README_BACKEND.md               # Additional backend/database notes
└── README_EXTENSION.md             # Extension installation guide
```

## Requirements

- Windows with Python 3.10 or newer and `pip`.
- A Supabase project.
- A Gemini API key from [Google AI Studio](https://aistudio.google.com/apikey) for receipt scanning.
- Chrome only if you want to try the optional extension.

## Run locally on Windows

### 1. Set up Supabase

1. Create a Supabase project.
2. Open **SQL Editor** in the Supabase dashboard.
3. Run [`outputs/billbhai_supabase.sql`](outputs/billbhai_supabase.sql). It creates the tables and inserts demo data for the sample account.
4. If the API reports a table permission error, follow the demo-only SQL grant instructions in [README_BACKEND.md](README_BACKEND.md).

### 2. Configure environment variables

From the project folder, copy the template:

```powershell
Copy-Item .env.example .env
```

Edit `.env` and provide your Supabase project URL/key and Gemini API key:

```dotenv
SUPABASE_URL=https://YOUR-PROJECT.supabase.co
SUPABASE_KEY=YOUR_SUPABASE_ANON_KEY
DEMO_USER_ID=a0000000-0000-0000-0000-000000000001
GEMINI_API_KEY=YOUR_GEMINI_API_KEY
GEMINI_MODEL=gemini-3.8-flash
```

Keep `.env` private. It is ignored by Git. Never commit API keys or other secrets.

### 3. Install Python dependencies

Open PowerShell in this project folder and run:

```powershell
py -m pip install -r requirements.txt
```

### 4. Start FastAPI

In the first terminal:

```powershell
py -m uvicorn main:app --reload
```

The API runs at `http://127.0.0.1:8000`. Check its configuration at [`http://127.0.0.1:8000/api/health`](http://127.0.0.1:8000/api/health). The response reports whether Supabase and Gemini are configured; it does not expose the key values.

### 5. Start the website

Open a second PowerShell terminal in the same folder:

```powershell
py -m http.server 5500
```

Then visit [`http://localhost:5500`](http://localhost:5500). Use the demo email `saumya@example.com` to load the sample Supabase account. You can create a local demo signup from the login screen; it starts with an empty dashboard and is stored in that browser.

To stop either server, focus its terminal and press **Ctrl+C**.

### 6. Try receipt OCR

Sign in, open **Receipts**, choose **Add a receipt**, select an image or PDF, and click **Scan receipt with Gemini**. Review and correct the extracted fields, including the purchase date, before saving. The optional reminder date can be left blank.

## API overview

FastAPI serves these routes under `/api`:

| Method | Route | Purpose |
| --- | --- | --- |
| `GET` | `/health` | Check API, Supabase, and Gemini configuration status |
| `POST` | `/receipts/scan?user_id=...` | Extract structured purchase details from an uploaded receipt |
| `GET` | `/data/{resource}?user_id=...` | Load a dashboard resource from Supabase |
| `PUT` | `/data/{resource}` | Save a dashboard resource to Supabase |
| `POST` | `/wishlist/track` | Save an Amazon wishlist item and its current price |
| `POST` | `/wishlist/observe` | Record a later price check and flag a decrease |

The supported dashboard resources include `receipts`, `reminders`, `subscriptions`, `coupons`, and `wishlist`.

## Install the Chrome extension (optional)

1. Start FastAPI as described above.
2. In Chrome, open `chrome://extensions` and enable **Developer mode**.
3. Choose **Load unpacked** and select this project's `extension` folder.
4. Visit an Amazon India or US product page, open the BillBhai extension, set a target price, and choose **Track with BillBhai**.
5. Revisit the product page later to check its price and receive an alert if it has dropped.

More details are in [README_EXTENSION.md](README_EXTENSION.md).

## Current limitations

- Login/signup is a presentation UI using browser storage. It is not Supabase Auth and does not provide real account or password security.
- The FastAPI demo accepts only the configured `DEMO_USER_ID`; the sample SQL is for one demo user. Do not use this setup with real users or sensitive personal data.
- Receipt OCR can misread text. Users must review the extracted details before saving.
- Uploaded receipt bytes are sent to Gemini for extraction; this project does not store the original receipt file in Supabase.
- The extension checks prices when a user revisits a product page. It does not poll Amazon in the background while Chrome is closed and does not use an approved Amazon product-data feed.
- The UI can display dates and reminders, but this prototype does not send push, email, or SMS reminders automatically.
- The Vercel static frontend is copied into `public/`; if you change `index.html` or `assets/`, copy the updated files into `public/` before pushing a new deployment.

## Deploy on Vercel

For this repository, set the Vercel **Root Directory** to the folder containing `main.py` and `public/`. The `public/` copy serves the website at `/`, while FastAPI handles `/api/*`. Add `SUPABASE_URL`, `SUPABASE_KEY`, `DEMO_USER_ID`, `GEMINI_API_KEY`, and `GEMINI_MODEL` in Vercel **Project Settings → Environment Variables**, then redeploy. Read [README_VERCEL.md](README_VERCEL.md) for deployment steps.

## Useful references

- [Backend setup and Supabase notes](README_BACKEND.md)
- [Chrome extension setup](README_EXTENSION.md)
- [Supabase schema and demo data](outputs/billbhai_supabase.sql)
