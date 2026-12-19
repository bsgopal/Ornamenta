INSERT INTO catalog.products (
    id, tenant_id, seller_id, brand_id, category_id, name, slug, sku, seo_title, description,
    status, hsn_code, pricing_mode, price_minor, mrp_minor, price_usd_minor,
    net_weight_mg, gross_weight_mg, stone_value_minor, making_charge_kind, making_charge_value,
    minimum_order_quantity, delivery_days, family, style, metal, purity, audience, occasions, highlights,
    rating_sum, review_count, search_text, created_at, updated_at
) VALUES
-- 1. Rings
('fa100001-0001-4000-8000-000000000001', '11111111-1111-4111-8111-111111111111', '22222222-2222-4222-8222-222222222222', 'b1111111-1111-4111-8111-111111111111', 'c1111111-1111-4111-8111-111111111111',
 'Aditi 22K Traditional Filigree Cocktail Ring', 'aditi-22k-filigree-cocktail-ring', 'AD-RG-22K-002', 'Aditi 22K Traditional Filigree Cocktail Ring',
 'Handcrafted 22K yellow gold cocktail ring featuring intricate traditional filigree work, BIS 916 hallmarked for certified authenticity.',
 'active', '7113 19 10', 'weight_based', 4650000, 5200000, 56000, 6200, 6500, 0, 'per_gram', 42000, 1, 3, 'Cocktail', 'Traditional', 'Gold', '22K', 'Women', ARRAY['Festive', 'Wedding'], ARRAY['BIS 916 Hallmarked', 'Handcrafted Filigree', '100% Certified Gold'], 88, 18, 'Aditi Filigree Cocktail Ring 22K Gold', NOW(), NOW()),

-- 2. Necklaces
('fa100002-0002-4000-8000-000000000002', '11111111-1111-4111-8111-111111111111', '22222222-2222-4222-8222-222222222222', 'b1111111-1111-4111-8111-111111111111', 'c2222222-2222-4222-8222-222222222222',
 'Padmavati 22K Antique Temple Choker Necklace', 'padmavati-22k-antique-temple-choker', 'PD-NC-22K-003', 'Padmavati 22K Antique Temple Choker Necklace',
 'Majestic 22K antique finish temple choker necklace inspired by royal heritage motifs with emerald embellishments.',
 'active', '7113 19 10', 'weight_based', 28500000, 31500000, 345000, 38500, 41200, 1500000, 'per_gram', 48000, 1, 4, 'Choker', 'Temple', 'Gold', '22K', 'Women', ARRAY['Bridal', 'Heritage'], ARRAY['Royal Temple Motifs', 'Antique Gold Finish', 'Insured Express Shipping'], 144, 30, 'Padmavati Antique Temple Choker 22K Gold Necklace', NOW(), NOW()),

-- 3. Bangles & Bracelets
('fa100003-0003-4000-8000-000000000003', '11111111-1111-4111-8111-111111111111', '22222222-2222-4222-8222-222222222222', 'b1111111-1111-4111-8111-111111111111', 'c3333333-3333-4333-8333-333333333333',
 'Meenakari 22K Floral Kada Bangle Pair', 'meenakari-22k-floral-kada-pair', 'MN-BG-22K-004', 'Meenakari 22K Floral Kada Bangle Pair',
 'Pair of stunning 22K gold kadas adorned with traditional Jaipuri red and green meenakari enamel craftsmanship.',
 'active', '7113 19 10', 'weight_based', 19800000, 22000000, 240000, 26400, 27000, 0, 'per_gram', 45000, 1, 3, 'Kada', 'Meenakari', 'Gold', '22K', 'Women', ARRAY['Wedding', 'Occasion'], ARRAY['Jaipuri Hand Meenakari', 'Pair of 2 Bangles', 'HUID Laser Marked'], 118, 25, 'Meenakari 22K Floral Kada Pair Bangles Gold', NOW(), NOW()),

-- 4. Earrings
('fa100004-0004-4000-8000-000000000004', '11111111-1111-4111-8111-111111111111', '22222222-2222-4222-8222-222222222222', 'b1111111-1111-4111-8111-111111111111', 'c4444444-4444-4444-8444-444444444444',
 'Mayura 22K Peacock Jhumka Earrings', 'mayura-22k-peacock-jhumka-earrings', 'MY-ER-22K-005', 'Mayura 22K Peacock Jhumka Earrings',
 'Exquisite 22K gold peacock drop jhumkas with delicate dangling gold beads and textured floral dome.',
 'active', '7113 19 10', 'weight_based', 9200000, 10400000, 112000, 12400, 12800, 0, 'per_gram', 41000, 1, 3, 'Jhumka', 'Ethnic', 'Gold', '22K', 'Women', ARRAY['Festive', 'Daily Luxury'], ARRAY['Traditional Peacock Design', 'Secure Screw Back', 'Certified 22 Karat'], 192, 40, 'Mayura 22K Peacock Jhumka Earrings Gold', NOW(), NOW()),

-- 5. Pendants
('fa100005-0005-4000-8000-000000000005', '11111111-1111-4111-8111-111111111111', '22222222-2222-4222-8222-222222222222', 'b1111111-1111-4111-8111-111111111111', 'c5555555-5555-4555-8555-555555555555',
 'Surya 18K Diamond Om Sacred Pendant', 'surya-18k-diamond-om-sacred-pendant', 'SR-PD-18K-006', 'Surya 18K Diamond Om Sacred Pendant',
 'Auspicious Om sacred pendant crafted in 18K yellow gold studded with certified VVS-EF brilliant cut diamonds.',
 'active', '7113 19 10', 'fixed', 3850000, 4500000, 47000, 4500, 4700, 1850000, 'flat', 35000, 1, 2, 'Spiritual', 'Modern', 'Gold', '18K', 'Unisex', ARRAY['Auspicious', 'Gifting'], ARRAY['VVS-EF Natural Diamonds', 'Sacred Om Iconography', 'IGI Certificate Included'], 75, 15, 'Surya 18K Diamond Om Sacred Pendant Gold', NOW(), NOW()),

-- 6. Mangalsutra
('fa100006-0006-4000-8000-000000000006', '11111111-1111-4111-8111-111111111111', '22222222-2222-4222-8222-222222222222', 'b1111111-1111-4111-8111-111111111111', 'c6666666-6666-4666-8666-666666666666',
 'Sowbhagya 22K Dual Tone Vati Mangalsutra', 'sowbhagya-22k-dual-tone-vati-mangalsutra', 'SB-MS-22K-007', 'Sowbhagya 22K Dual Tone Vati Mangalsutra',
 'Traditional dual cup Vati mangalsutra strung on double-layer auspicious black beads and 22K gold chain.',
 'active', '7113 19 10', 'weight_based', 14200000, 15800000, 172000, 18800, 19500, 0, 'per_gram', 39000, 1, 3, 'Vati', 'Traditional', 'Gold', '22K', 'Women', ARRAY['Bridal', 'Daily Wear'], ARRAY['Double Strand Black Beads', 'Traditional Vati Auspicious', 'Lifetime Purity Guarantee'], 105, 22, 'Sowbhagya 22K Vati Mangalsutra Gold', NOW(), NOW()),

-- 7. Solitaires
('fa100007-0007-4000-8000-000000000007', '11111111-1111-4111-8111-111111111111', '22222222-2222-4222-8222-222222222222', 'b1111111-1111-4111-8111-111111111111', 'c7777777-7777-4777-8777-777777777777',
 'Crown 18K Platinum-Tipped 2.00 Ct Oval Solitaire', 'crown-18k-2ct-oval-solitaire-ring', 'CR-SL-18K-008', 'Crown 18K Platinum-Tipped 2.00 Ct Oval Solitaire',
 'Magnificent 2.00 Carat Oval Brilliant Solitaire diamond mounted on an 18K white gold micro-pave band.',
 'active', '7113 19 10', 'fixed', 78500000, 89000000, 950000, 5200, 5500, 68000000, 'flat', 50000, 1, 5, 'Solitaire', 'Luxury', 'White Gold', '18K', 'Women', ARRAY['Engagement', 'Anniversary'], ARRAY['2.00 Ct GIA Certified', 'Hearts & Arrows Cut', '100% Buyback Assurance'], 150, 30, 'Crown 2 Carat Oval Solitaire Diamond Ring 18K', NOW(), NOW()),

-- 8. Gold Coins & Bars
('fa100008-0008-4000-8000-000000000008', '11111111-1111-4111-8111-111111111111', '22222222-2222-4222-8222-222222222222', 'b1111111-1111-4111-8111-111111111111', 'c8888888-8888-4888-8888-888888888888',
 'Lakshmi 24K 999 Pure Bullion Gold Bar 50g', 'lakshmi-24k-999-bullion-gold-bar-50g', 'LK-CN-24K-009', 'Lakshmi 24K 999 Pure Bullion Gold Bar 50g',
 'Swiss-standard 50 gram 24 Karat 999 purity investment-grade gold bullion bar with tamper-proof assay certipack.',
 'active', '7113 19 10', 'fixed', 38250000, 39500000, 460000, 50000, 50000, 0, 'flat', 0, 1, 2, 'Bullion', 'Investment', 'Gold', '24K', 'Unisex', ARRAY['Investment', 'Gifting', 'Diwali'], ARRAY['24K 999.0 Purity Assay', 'Tamper-Evident Packaging', 'Zero Making Charges'], 295, 60, 'Lakshmi 24K 999 Pure Gold Bar 50g Bullion Coin', NOW(), NOW())
ON CONFLICT (id) DO NOTHING;
