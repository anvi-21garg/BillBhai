const API = 'http://127.0.0.1:8000/api';
const USER_ID = 'a0000000-0000-0000-0000-000000000001';
chrome.runtime.onMessage.addListener((message) => {
  if (message?.type !== 'OBSERVE_PRICE' || !message.product?.asin || !message.product?.price) return;
  fetch(`${API}/wishlist/observe`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ user_id: USER_ID, asin: message.product.asin, name: message.product.name, current_price: message.product.price })
  }).then(r => r.ok ? r.json() : Promise.reject(new Error('API request failed'))).then(result => {
    if (result.tracked && result.price_dropped) {
      chrome.notifications.create(`billbhai-${message.product.asin}-${Date.now()}`, {
        type: 'basic', iconUrl: 'icon.png', title: 'BillBhai found a price drop!',
        message: `${message.product.name}: ₹${result.previous_price} → ₹${result.current_price}`
      });
    }
  }).catch(() => {});
});
