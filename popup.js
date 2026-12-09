const API = 'http://127.0.0.1:8000/api';
const USER_ID = 'a0000000-0000-0000-0000-000000000001';
let product = null;
const $ = id => document.getElementById(id);
function status(text, bad=false) { $('status').textContent = text; $('status').style.color = bad ? '#c72e4b' : '#18887e'; }
chrome.tabs.query({ active: true, currentWindow: true }, tabs => {
  const tab = tabs[0];
  if (!tab?.url?.startsWith('https://www.amazon.')) { status('Open an Amazon product page to use this extension.', true); return; }
  chrome.tabs.sendMessage(tab.id, { type: 'GET_PRODUCT' }, info => {
    if (chrome.runtime.lastError || !info?.asin || !info?.price) { status('Could not read product details. Open a product page with a visible price.', true); return; }
    product = info; $('name').textContent = info.name; $('price').textContent = `Current price: ₹${info.price.toLocaleString('en-IN')}`;
    $('target').value = Math.round(info.price * .9); $('track').disabled = false;
  });
});
$('track').onclick = async () => {
  const target = Number($('target').value);
  if (!product || !(target > 0)) { status('Enter a target price greater than zero.', true); return; }
  $('track').disabled = true; status('Saving to your BillBhai wishlist…');
  try {
    const response = await fetch(`${API}/wishlist/track`, { method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ user_id: USER_ID, asin: product.asin, name: product.name, product_url: product.url, current_price: product.price, target_price: target }) });
    const body = await response.json(); if (!response.ok) throw new Error(body.detail || 'Could not save item.');
    status('Tracked! Revisit this product page to check for a price drop.');
  } catch (error) { status(`${error.message} Check the Supabase table grants, then try again.`, true); $('track').disabled = false; }
};
