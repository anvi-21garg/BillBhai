(() => {
  function productInfo() {
    const match = location.pathname.match(/\/(?:dp|gp\/product)\/([A-Z0-9]{10})/i) ||
      location.href.match(/[?&]asin=([A-Z0-9]{10})/i);
    const asin = match?.[1]?.toUpperCase() || document.querySelector('#ASIN')?.value || '';
    const title = document.querySelector('#productTitle')?.textContent?.trim() || document.title.replace(/\s*[:|].*Amazon.*/i, '').trim();
    const selectors = ['.apexPriceToPay .a-offscreen', '#corePrice_feature_div .a-offscreen', '#priceblock_dealprice', '#priceblock_ourprice', '.a-price .a-offscreen'];
    let price = null;
    for (const selector of selectors) {
      const text = document.querySelector(selector)?.textContent || '';
      const number = Number.parseFloat(text.replace(/[^0-9.]/g, ''));
      if (number > 0) { price = number; break; }
    }
    return { asin, name: title, price, url: `https://www.amazon.in/dp/${asin}` };
  }
  chrome.runtime.onMessage.addListener((message, sender, respond) => {
    if (message?.type === 'GET_PRODUCT') { respond(productInfo()); return true; }
  });
  const info = productInfo();
  if (info.asin && info.price) chrome.runtime.sendMessage({ type: 'OBSERVE_PRICE', product: info });
})();
