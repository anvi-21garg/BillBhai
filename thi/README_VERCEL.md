# Deploy BillBhai on Vercel

This project serves its static site from `public/` and runs FastAPI from `main.py`. Vercel serves `public/index.html` at `/` and the image files from `public/assets/`; the website calls the API at `/api` on the deployed domain. For local development, the website still calls FastAPI at `http://127.0.0.1:8000/api`.

In the Vercel project settings:

1. Set **Root Directory** to the repository folder containing `main.py`, `index.html`, `requirements.txt`, and `public/`.
2. Set these Environment Variables for the environments you use: `SUPABASE_URL`, `SUPABASE_KEY`, `DEMO_USER_ID`, `GEMINI_API_KEY`, and `GEMINI_MODEL`.
3. Redeploy after pushing the deployment files to the connected GitHub branch.
4. Open `/` for the website and `/api/health` to check that the backend is online and the keys were detected.

Do not set API secrets in frontend code or commit `.env`. The hosted login remains a demo flow, and the API is restricted to the sample user ID.
