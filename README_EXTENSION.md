# BillBhai Amazon Price Buddy (demo extension)

## Install in Chrome
1. Keep the BillBhai FastAPI server running with `py -m uvicorn main:app --reload`.
2. In Chrome, open `chrome://extensions`. Turn on **Developer mode**.
3. Click **Load unpacked** and choose this project's `extension` folder.
4. Open an Amazon India or US product page. Click the puzzle-piece icon, open **BillBhai Amazon Price Buddy**, set a target price, and click **Track with BillBhai**.
5. Visit that product page again later. The extension compares its visible price with the previous check and shows a browser notification when it has fallen.

The tracked item and price checks are sent to the FastAPI endpoints and saved in `wishlist_items` and `price_history`. The sample API is limited to the first user ID in the SQL query. This first version checks prices when the person visits a product page; it does not run scheduled checks while the browser is closed. It reads product details visible on the page and is a demo, not an Amazon-approved price feed. For reliable automatic monitoring, add approved Amazon Creators API access on the backend and follow its current program terms.
