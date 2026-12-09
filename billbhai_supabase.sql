-- =====================================================================
-- BillBhai: schema + sample data (Supabase SQL editor or any Postgres)
-- SAFE TO RE-RUN: uses IF NOT EXISTS / ON CONFLICT DO NOTHING, so running it
-- twice will not give "already exists" or "duplicate key" errors.
-- No extensions, no DROP statements, no psql-only commands.
-- Sample dates are relative to CURRENT_DATE so the demo always looks fresh.
-- Currency: INR.
--
-- To wipe everything and start fresh, run this separately first:
--   DROP VIEW IF EXISTS upcoming_deadlines;
--   DROP TABLE IF EXISTS reminders, price_history, wishlist_items, reward_points,
--     coupons, subscriptions, warranties, return_windows, receipt_items,
--     receipts, merchants, users CASCADE;
-- =====================================================================



-- ---------------------------------------------------------------------
-- 1. USERS
-- (On Supabase you can instead reference auth.users(id) and drop this table.)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    full_name   text        NOT NULL,
    email       text        NOT NULL UNIQUE,
    phone       text,
    created_at  timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- 2. MERCHANTS
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS merchants (
    id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name                text NOT NULL UNIQUE,
    category            text NOT NULL,          -- electronics, fashion, streaming...
    support_email       text,
    default_return_days int  CHECK (default_return_days >= 0)
);

-- ---------------------------------------------------------------------
-- 3. RECEIPTS (purchase proof + OCR output)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS receipts (
    id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id        uuid          NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    merchant_id    uuid          REFERENCES merchants(id),
    invoice_no     text,
    purchase_date  date          NOT NULL,
    total_amount   numeric(12,2) NOT NULL CHECK (total_amount >= 0),
    currency       char(3)       NOT NULL DEFAULT 'INR',
    payment_method text,                         -- UPI, credit card, COD...
    source         text          NOT NULL DEFAULT 'upload'
                   CHECK (source IN ('upload','email','sms')),
    file_url       text,                         -- Supabase Storage path
    ocr_status     text          NOT NULL DEFAULT 'done'
                   CHECK (ocr_status IN ('pending','done','failed','needs_review')),
    ocr_confidence numeric(4,3)  CHECK (ocr_confidence BETWEEN 0 AND 1),
    raw_ocr_json   jsonb,                        -- Gemini extraction output
    created_at     timestamptz   NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- 4. RECEIPT ITEMS
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS receipt_items (
    id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    receipt_id    uuid          NOT NULL REFERENCES receipts(id) ON DELETE CASCADE,
    name          text          NOT NULL,
    brand         text,
    category      text,
    quantity      int           NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit_price    numeric(12,2) NOT NULL CHECK (unit_price >= 0),
    serial_number text
);

-- ---------------------------------------------------------------------
-- 5. RETURN / EXCHANGE WINDOWS
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS return_windows (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    receipt_id  uuid NOT NULL REFERENCES receipts(id) ON DELETE CASCADE,
    item_id     uuid REFERENCES receipt_items(id) ON DELETE CASCADE,  -- NULL = whole order
    window_days int  NOT NULL CHECK (window_days > 0),
    deadline    date NOT NULL,
    status      text NOT NULL DEFAULT 'open'
                CHECK (status IN ('open','returned','exchanged','expired'))
);

-- ---------------------------------------------------------------------
-- 6. WARRANTIES AND SERVICE DATES
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS warranties (
    id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    receipt_id        uuid NOT NULL REFERENCES receipts(id) ON DELETE CASCADE,
    item_id           uuid REFERENCES receipt_items(id) ON DELETE CASCADE,
    provider          text,
    warranty_months   int  NOT NULL CHECK (warranty_months > 0),
    start_date        date NOT NULL,
    expiry_date       date NOT NULL,
    next_service_date date,
    status            text NOT NULL DEFAULT 'active'
                      CHECK (status IN ('active','expired','claimed'))
);

-- ---------------------------------------------------------------------
-- 7. SUBSCRIPTIONS
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS subscriptions (
    id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id           uuid          NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    receipt_id        uuid          REFERENCES receipts(id) ON DELETE SET NULL,
    service_name      text          NOT NULL,
    amount            numeric(12,2) NOT NULL CHECK (amount >= 0),
    billing_cycle     text          NOT NULL
                      CHECK (billing_cycle IN ('weekly','monthly','quarterly','yearly')),
    start_date        date          NOT NULL,
    trial_end_date    date,
    next_renewal_date date          NOT NULL,
    auto_cancel       boolean       NOT NULL DEFAULT false,  -- cancel before next charge
    status            text          NOT NULL DEFAULT 'active'
                      CHECK (status IN ('trial','active','paused','cancelled'))
);

-- ---------------------------------------------------------------------
-- 8. COUPONS
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS coupons (
    id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id        uuid          NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    merchant_id    uuid          REFERENCES merchants(id),
    code           text          NOT NULL,
    description    text,
    discount_type  text          NOT NULL CHECK (discount_type IN ('percent','flat')),
    discount_value numeric(10,2) NOT NULL CHECK (discount_value > 0),
    expiry_date    date          NOT NULL,
    status         text          NOT NULL DEFAULT 'active'
                   CHECK (status IN ('active','used','expired'))
);

-- ---------------------------------------------------------------------
-- 9. WISHLIST + PRICE HISTORY
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS wishlist_items (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         uuid          NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name            text          NOT NULL,
    product_url     text,
    target_price    numeric(12,2) NOT NULL CHECK (target_price >= 0),
    current_price   numeric(12,2) CHECK (current_price >= 0),
    last_checked_at timestamptz
);

CREATE TABLE IF NOT EXISTS price_history (
    id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    wishlist_item_id uuid          NOT NULL REFERENCES wishlist_items(id) ON DELETE CASCADE,
    price            numeric(12,2) NOT NULL CHECK (price >= 0),
    checked_at       timestamptz   NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- 10. REDEEMABLE POINTS
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS reward_points (
    id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id          uuid          NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    merchant_id      uuid          REFERENCES merchants(id),
    program_name     text          NOT NULL,
    points_balance   int           NOT NULL CHECK (points_balance >= 0),
    estimated_value  numeric(10,2),
    redeem_by        date          NOT NULL
);

-- ---------------------------------------------------------------------
-- 11. REMINDERS (drives the calendar + notifications)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS reminders (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id    uuid        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    type       text        NOT NULL
               CHECK (type IN ('return','warranty','service','subscription',
                               'coupon','price_drop','points')),
    ref_table  text        NOT NULL,   -- e.g. 'return_windows'
    ref_id     uuid        NOT NULL,   -- row in ref_table
    title      text        NOT NULL,
    due_date   date,
    remind_at  timestamptz NOT NULL,
    channel    text        NOT NULL DEFAULT 'push'
               CHECK (channel IN ('email','push','in_app')),
    status     text        NOT NULL DEFAULT 'pending'
               CHECK (status IN ('pending','sent','dismissed')),
    sent_at    timestamptz
);

-- ---------------------------------------------------------------------
-- INDEXES
-- ---------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_receipts_user_date   ON receipts (user_id, purchase_date DESC);
CREATE INDEX IF NOT EXISTS idx_items_receipt        ON receipt_items (receipt_id);
CREATE INDEX IF NOT EXISTS idx_returns_deadline     ON return_windows (deadline) WHERE status = 'open';
CREATE INDEX IF NOT EXISTS idx_warranty_expiry      ON warranties (expiry_date)  WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_subs_renewal         ON subscriptions (user_id, next_renewal_date);
CREATE INDEX IF NOT EXISTS idx_coupons_expiry       ON coupons (user_id, expiry_date) WHERE status = 'active';
CREATE INDEX IF NOT EXISTS idx_price_hist_item      ON price_history (wishlist_item_id, checked_at DESC);
CREATE INDEX IF NOT EXISTS idx_points_redeem_by     ON reward_points (user_id, redeem_by);
CREATE INDEX IF NOT EXISTS idx_reminders_due        ON reminders (remind_at) WHERE status = 'pending';

-- =====================================================================
-- SAMPLE DATA
-- =====================================================================

-- Users ---------------------------------------------------------------
INSERT INTO users (id, full_name, email, phone) VALUES
 ('a0000000-0000-0000-0000-000000000001', 'Saumya Sarda', 'saumya@example.com', '+91 98100 00001'),
 ('a0000000-0000-0000-0000-000000000002', 'Anvi Garg',    'anvi@example.com',   '+91 98100 00002')
ON CONFLICT DO NOTHING;

-- Merchants -----------------------------------------------------------
INSERT INTO merchants (id, name, category, support_email, default_return_days) VALUES
 ('b0000000-0000-0000-0000-000000000001', 'Croma',            'electronics', 'care@croma.example',    15),
 ('b0000000-0000-0000-0000-000000000002', 'Myntra',           'fashion',     'help@myntra.example',   14),
 ('b0000000-0000-0000-0000-000000000003', 'Amazon',           'marketplace', 'cs@amazon.example',     10),
 ('b0000000-0000-0000-0000-000000000004', 'Reliance Digital', 'electronics', 'care@reliance.example',  7),
 ('b0000000-0000-0000-0000-000000000005', 'Netflix',          'streaming',   'help@netflix.example',   0),
 ('b0000000-0000-0000-0000-000000000006', 'Spotify',          'streaming',   'help@spotify.example',   0)
ON CONFLICT DO NOTHING;

-- Receipts ------------------------------------------------------------
INSERT INTO receipts
 (id, user_id, merchant_id, invoice_no, purchase_date, total_amount, payment_method, source, file_url, ocr_status, ocr_confidence, raw_ocr_json)
VALUES
 ('c0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000001',
  'CR-88421', CURRENT_DATE - 20, 16989.00, 'Credit card', 'upload', 'receipts/saumya/CR-88421.pdf', 'done', 0.962,
  '{"merchant":"Croma","items":2,"warranty_detected":"12 months","return_policy":"30 days"}'),
 ('c0000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000002',
  'MY-55102', CURRENT_DATE - 5, 7598.00, 'UPI', 'email', 'receipts/saumya/MY-55102.pdf', 'done', 0.948,
  '{"merchant":"Myntra","items":2,"return_policy":"14 days"}'),
 ('c0000000-0000-0000-0000-000000000003', 'a0000000-0000-0000-0000-000000000002', 'b0000000-0000-0000-0000-000000000003',
  'AMZ-402-77', CURRENT_DATE - 200, 28990.00, 'Credit card', 'email', 'receipts/anvi/AMZ-402-77.pdf', 'done', 0.931,
  '{"merchant":"Amazon","items":1,"warranty_detected":"24 months"}'),
 ('c0000000-0000-0000-0000-000000000004', 'a0000000-0000-0000-0000-000000000002', 'b0000000-0000-0000-0000-000000000004',
  'RD-9920', CURRENT_DATE - 60, 7499.00, 'UPI', 'upload', 'receipts/anvi/RD-9920.jpg', 'needs_review', 0.781,
  '{"merchant":"Reliance Digital","items":1,"warranty_detected":"24 months"}'),
 ('c0000000-0000-0000-0000-000000000005', 'a0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000005',
  'NF-2026-11', CURRENT_DATE - 25, 649.00, 'UPI', 'sms', NULL, 'done', 0.990,
  '{"merchant":"Netflix","plan":"Premium","cycle":"monthly"}')
ON CONFLICT DO NOTHING;

-- Receipt items -------------------------------------------------------
INSERT INTO receipt_items (id, receipt_id, name, brand, category, quantity, unit_price, serial_number) VALUES
 ('d0000000-0000-0000-0000-000000000001', 'c0000000-0000-0000-0000-000000000001', 'WH-CH720N Wireless Headphones', 'Sony',    'electronics', 1, 14990.00, 'SN-SONY-7720419'),
 ('d0000000-0000-0000-0000-000000000002', 'c0000000-0000-0000-0000-000000000001', '30W USB-C Charger',             'Anker',   'electronics', 1,  1999.00, NULL),
 ('d0000000-0000-0000-0000-000000000003', 'c0000000-0000-0000-0000-000000000002', 'Revolution 7 Running Shoes',    'Nike',    'fashion',     1,  4599.00, NULL),
 ('d0000000-0000-0000-0000-000000000004', 'c0000000-0000-0000-0000-000000000002', 'Packable Windcheater Jacket',   'Roadster','fashion',     1,  2999.00, NULL),
 ('d0000000-0000-0000-0000-000000000005', 'c0000000-0000-0000-0000-000000000003', '43" 4K Smart LED TV',           'Samsung', 'electronics', 1, 28990.00, 'SN-SAM-43U8-55012'),
 ('d0000000-0000-0000-0000-000000000006', 'c0000000-0000-0000-0000-000000000004', 'Pro Air Fryer HD9200',          'Philips', 'appliances',  1,  7499.00, 'SN-PHI-HD9200-3381'),
 ('d0000000-0000-0000-0000-000000000007', 'c0000000-0000-0000-0000-000000000005', 'Premium plan (monthly)',        'Netflix', 'subscription',1,   649.00, NULL)
ON CONFLICT DO NOTHING;

-- Return windows ------------------------------------------------------
INSERT INTO return_windows (id, receipt_id, item_id, window_days, deadline, status) VALUES
 ('f0000000-0000-0000-0000-000000000001', 'c0000000-0000-0000-0000-000000000001', 'd0000000-0000-0000-0000-000000000001', 30, (CURRENT_DATE - 20) + 30, 'open'),
 ('f0000000-0000-0000-0000-000000000002', 'c0000000-0000-0000-0000-000000000002', NULL,                                   14, (CURRENT_DATE - 5)  + 14, 'open'),
 ('f0000000-0000-0000-0000-000000000003', 'c0000000-0000-0000-0000-000000000003', 'd0000000-0000-0000-0000-000000000005', 10, (CURRENT_DATE - 200) + 10, 'expired'),
 ('f0000000-0000-0000-0000-000000000004', 'c0000000-0000-0000-0000-000000000004', 'd0000000-0000-0000-0000-000000000006',  7, (CURRENT_DATE - 60)  + 7,  'expired')
ON CONFLICT DO NOTHING;

-- Warranties ----------------------------------------------------------
INSERT INTO warranties (id, receipt_id, item_id, provider, warranty_months, start_date, expiry_date, next_service_date, status) VALUES
 ('10000000-0000-0000-0000-000000000001', 'c0000000-0000-0000-0000-000000000001', 'd0000000-0000-0000-0000-000000000001',
  'Sony India', 12, CURRENT_DATE - 20,  ((CURRENT_DATE - 20)  + INTERVAL '12 months')::date, NULL, 'active'),
 ('10000000-0000-0000-0000-000000000002', 'c0000000-0000-0000-0000-000000000003', 'd0000000-0000-0000-0000-000000000005',
  'Samsung India', 24, CURRENT_DATE - 200, ((CURRENT_DATE - 200) + INTERVAL '24 months')::date, CURRENT_DATE + 25, 'active'),
 ('10000000-0000-0000-0000-000000000003', 'c0000000-0000-0000-0000-000000000004', 'd0000000-0000-0000-0000-000000000006',
  'Philips', 24, CURRENT_DATE - 60,  ((CURRENT_DATE - 60)  + INTERVAL '24 months')::date, NULL, 'active')
ON CONFLICT DO NOTHING;

-- Subscriptions -------------------------------------------------------
INSERT INTO subscriptions
 (id, user_id, receipt_id, service_name, amount, billing_cycle, start_date, trial_end_date, next_renewal_date, auto_cancel, status)
VALUES
 ('20000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'c0000000-0000-0000-0000-000000000005',
  'Netflix Premium', 649.00, 'monthly', CURRENT_DATE - 25, NULL, CURRENT_DATE + 5, false, 'active'),
 ('20000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001', NULL,
  'Spotify Premium (free trial)', 119.00, 'monthly', CURRENT_DATE - 27, CURRENT_DATE + 3, CURRENT_DATE + 3, true, 'trial'),
 ('20000000-0000-0000-0000-000000000003', 'a0000000-0000-0000-0000-000000000002', NULL,
  'Amazon Prime', 1499.00, 'yearly', CURRENT_DATE - 245, NULL, CURRENT_DATE + 120, false, 'active')
ON CONFLICT DO NOTHING;

-- Coupons -------------------------------------------------------------
INSERT INTO coupons (id, user_id, merchant_id, code, description, discount_type, discount_value, expiry_date, status) VALUES
 ('30000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000002',
  'WINTER20', '20% off on winter wear', 'percent', 20, CURRENT_DATE + 4, 'active'),
 ('30000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000002', 'b0000000-0000-0000-0000-000000000001',
  'CROMA500', 'Rs 500 off on orders above Rs 5,000', 'flat', 500, CURRENT_DATE + 12, 'active'),
 ('30000000-0000-0000-0000-000000000003', 'a0000000-0000-0000-0000-000000000002', 'b0000000-0000-0000-0000-000000000003',
  'PRIME10', '10% off on first grocery order', 'percent', 10, CURRENT_DATE - 3, 'expired')
ON CONFLICT DO NOTHING;

-- Wishlist + price history -------------------------------------------
INSERT INTO wishlist_items (id, user_id, name, product_url, target_price, current_price, last_checked_at) VALUES
 ('e0000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'Apple iPad (10th gen) 64GB',
  'https://shop.example/ipad-10', 29999.00, 29499.00, now() - interval '2 hours'),
 ('e0000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001', 'Kindle Paperwhite 16GB',
  'https://shop.example/kindle-pw', 12999.00, 14999.00, now() - interval '2 hours'),
 ('e0000000-0000-0000-0000-000000000003', 'a0000000-0000-0000-0000-000000000002', 'Dyson Airwrap Styler',
  'https://shop.example/airwrap', 40000.00, 45900.00, now() - interval '5 hours')
ON CONFLICT DO NOTHING;

INSERT INTO price_history (id, wishlist_item_id, price, checked_at) VALUES
 ('50000000-0000-0000-0000-000000000001', 'e0000000-0000-0000-0000-000000000001', 32999.00, now() - interval '14 days'),
 ('50000000-0000-0000-0000-000000000002', 'e0000000-0000-0000-0000-000000000001', 31499.00, now() - interval '7 days'),
 ('50000000-0000-0000-0000-000000000003', 'e0000000-0000-0000-0000-000000000001', 29499.00, now() - interval '2 hours'),
 ('50000000-0000-0000-0000-000000000004', 'e0000000-0000-0000-0000-000000000002', 14999.00, now() - interval '14 days'),
 ('50000000-0000-0000-0000-000000000005', 'e0000000-0000-0000-0000-000000000002', 14999.00, now() - interval '2 hours'),
 ('50000000-0000-0000-0000-000000000006', 'e0000000-0000-0000-0000-000000000003', 47900.00, now() - interval '14 days'),
 ('50000000-0000-0000-0000-000000000007', 'e0000000-0000-0000-0000-000000000003', 45900.00, now() - interval '5 hours')
ON CONFLICT DO NOTHING;

-- Reward points -------------------------------------------------------
INSERT INTO reward_points (id, user_id, merchant_id, program_name, points_balance, estimated_value, redeem_by) VALUES
 ('40000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000001',
  'Croma Rewards', 1700, 170.00, CURRENT_DATE + 9),
 ('40000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000002', 'b0000000-0000-0000-0000-000000000003',
  'Amazon Pay Rewards', 3200, 320.00, CURRENT_DATE + 30),
 ('40000000-0000-0000-0000-000000000003', 'a0000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-000000000002',
  'Myntra Insider', 850, 85.00, CURRENT_DATE + 45)
ON CONFLICT DO NOTHING;

-- Reminders -----------------------------------------------------------
INSERT INTO reminders (id, user_id, type, ref_table, ref_id, title, due_date, remind_at, channel, status, sent_at) VALUES
 ('60000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-000000000001', 'return', 'return_windows', 'f0000000-0000-0000-0000-000000000001',
  'Sony headphones return window closes soon', CURRENT_DATE + 10, (CURRENT_DATE + 7)::timestamp + INTERVAL '10 hours', 'push', 'pending', NULL),
 ('60000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-000000000001', 'return', 'return_windows', 'f0000000-0000-0000-0000-000000000002',
  'Myntra order return window closes soon', CURRENT_DATE + 9, (CURRENT_DATE + 6)::timestamp + INTERVAL '10 hours', 'push', 'pending', NULL),
 ('60000000-0000-0000-0000-000000000003', 'a0000000-0000-0000-0000-000000000001', 'subscription', 'subscriptions', '20000000-0000-0000-0000-000000000002',
  'Spotify trial ends in 3 days: auto-cancel is ON', CURRENT_DATE + 3, (CURRENT_DATE + 2)::timestamp + INTERVAL '9 hours', 'email', 'pending', NULL),
 ('60000000-0000-0000-0000-000000000004', 'a0000000-0000-0000-0000-000000000001', 'subscription', 'subscriptions', '20000000-0000-0000-0000-000000000001',
  'Netflix renews in 5 days (Rs 649)', CURRENT_DATE + 5, (CURRENT_DATE + 4)::timestamp + INTERVAL '9 hours', 'in_app', 'pending', NULL),
 ('60000000-0000-0000-0000-000000000005', 'a0000000-0000-0000-0000-000000000001', 'coupon', 'coupons', '30000000-0000-0000-0000-000000000001',
  'WINTER20 expires in 4 days', CURRENT_DATE + 4, (CURRENT_DATE + 3)::timestamp + INTERVAL '18 hours', 'push', 'pending', NULL),
 ('60000000-0000-0000-0000-000000000006', 'a0000000-0000-0000-0000-000000000001', 'points', 'reward_points', '40000000-0000-0000-0000-000000000001',
  '1,700 Croma points expire in 9 days', CURRENT_DATE + 9, (CURRENT_DATE + 7)::timestamp + INTERVAL '11 hours', 'push', 'pending', NULL),
 ('60000000-0000-0000-0000-000000000007', 'a0000000-0000-0000-0000-000000000001', 'price_drop', 'wishlist_items', 'e0000000-0000-0000-0000-000000000001',
  'iPad dropped to Rs 29,499 (below your target)', NULL, now() - interval '2 hours', 'push', 'sent', now() - interval '2 hours'),
 ('60000000-0000-0000-0000-000000000008', 'a0000000-0000-0000-0000-000000000002', 'service', 'warranties', '10000000-0000-0000-0000-000000000002',
  'Samsung TV service check due', CURRENT_DATE + 25, (CURRENT_DATE + 22)::timestamp + INTERVAL '10 hours', 'email', 'pending', NULL),
 ('60000000-0000-0000-0000-000000000009', 'a0000000-0000-0000-0000-000000000002', 'points', 'reward_points', '40000000-0000-0000-0000-000000000002',
  '3,200 Amazon Pay points expire in 30 days', CURRENT_DATE + 30, (CURRENT_DATE + 27)::timestamp + INTERVAL '11 hours', 'in_app', 'pending', NULL)
ON CONFLICT DO NOTHING;

-- =====================================================================
-- VIEW: one feed of everything with a deadline (powers the calendar)
-- =====================================================================
CREATE OR REPLACE VIEW upcoming_deadlines AS
SELECT r.user_id, 'return'::text AS kind,
       'Return window: ' || COALESCE(i.name, m.name || ' order') AS title,
       rw.deadline AS due_date
FROM return_windows rw
JOIN receipts r        ON r.id = rw.receipt_id
LEFT JOIN merchants m  ON m.id = r.merchant_id
LEFT JOIN receipt_items i ON i.id = rw.item_id
WHERE rw.status = 'open'
UNION ALL
SELECT r.user_id, 'warranty', 'Warranty expires: ' || i.name, w.expiry_date
FROM warranties w
JOIN receipts r ON r.id = w.receipt_id
LEFT JOIN receipt_items i ON i.id = w.item_id
WHERE w.status = 'active'
UNION ALL
SELECT r.user_id, 'service', 'Service due: ' || i.name, w.next_service_date
FROM warranties w
JOIN receipts r ON r.id = w.receipt_id
LEFT JOIN receipt_items i ON i.id = w.item_id
WHERE w.status = 'active' AND w.next_service_date IS NOT NULL
UNION ALL
SELECT user_id, 'subscription', 'Renewal: ' || service_name, next_renewal_date
FROM subscriptions
WHERE status IN ('active','trial')
UNION ALL
SELECT user_id, 'coupon', 'Coupon expires: ' || code, expiry_date
FROM coupons
WHERE status = 'active'
UNION ALL
SELECT user_id, 'points', 'Redeem points: ' || program_name, redeem_by
FROM reward_points;

-- =====================================================================
-- EXAMPLE QUERIES
-- =====================================================================
-- Next 14 days for one user (calendar view):
-- SELECT kind, title, due_date
-- FROM upcoming_deadlines
-- WHERE user_id = 'a0000000-0000-0000-0000-000000000001'
--   AND due_date BETWEEN CURRENT_DATE AND CURRENT_DATE + 14
-- ORDER BY due_date;
--
-- Reminders the scheduler should fire now:
-- SELECT * FROM reminders WHERE status = 'pending' AND remind_at <= now();
--
-- Wishlist items that hit their target price:
-- SELECT name, current_price, target_price FROM wishlist_items
-- WHERE current_price <= target_price;