-- =========================================================================
-- Enterprise Fine Jewellery Master Data & Product Catalogue Seed
-- Database: jewelryb2b (PostgreSQL 19)
-- Tenant: 11111111-1111-4111-8111-111111111111 (DOA Atelier)
-- =========================================================================

-- 1. Tenant
INSERT INTO platform.tenants (id, name, business_type, status, created_at)
VALUES (
    '11111111-1111-4111-8111-111111111111',
    'DOA Luxury Atelier',
    'fine_jewellery',
    'active',
    NOW()
) ON CONFLICT (id) DO NOTHING;

-- 2. Primary Verified Seller / Jeweller
INSERT INTO identity.sellers (id, tenant_id, name, gstin, state_code, is_platform, is_verified, status, created_at)
VALUES (
    '22222222-2222-4222-8222-222222222222',
    '11111111-1111-4111-8111-111111111111',
    'DOA Atelier Pvt Ltd',
    '33AAAAA0000A1Z5',
    '33',
    true,
    true,
    'active',
    NOW()
) ON CONFLICT (id) DO NOTHING;

-- 3. Master Brands
INSERT INTO catalog.brands (id, tenant_id, name, slug) VALUES
    ('ba111111-1111-4111-8111-111111111111', '11111111-1111-4111-8111-111111111111', 'Aurelle', 'aurelle'),
    ('ba222222-2222-4222-8222-222222222222', '11111111-1111-4111-8111-111111111111', 'Kirtilals', 'kirtilals'),
    ('ba333333-3333-4333-8333-333333333333', '11111111-1111-4111-8111-111111111111', 'DOA Signature', 'doa-signature'),
    ('ba444444-4444-4444-8444-444444444444', '11111111-1111-4111-8111-111111111111', 'Royal Heritage', 'royal-heritage')
ON CONFLICT (tenant_id, slug) DO NOTHING;

-- 4. Master Categories
INSERT INTO catalog.categories (id, tenant_id, name, slug, icon_emoji, display_order, is_visible) VALUES
    ('ca111111-1111-4111-8111-111111111111', '11111111-1111-4111-8111-111111111111', 'Rings', 'rings', '💍', 1, true),
    ('ca222222-2222-4222-8222-222222222222', '11111111-1111-4111-8111-111111111111', 'Necklaces', 'necklaces', '📿', 2, true),
    ('ca333333-3333-4333-8333-333333333333', '11111111-1111-4111-8111-111111111111', 'Bangles & Bracelets', 'bangles-bracelets', '👑', 3, true),
    ('ca444444-4444-4444-8444-444444444444', '11111111-1111-4111-8111-111111111111', 'Earrings', 'earrings', '✨', 4, true),
    ('ca555555-5555-4555-8555-555555555555', '11111111-1111-4111-8111-111111111111', 'Pendants', 'pendants', '🎯', 5, true),
    ('ca666666-6666-4666-8666-666666666666', '11111111-1111-4111-8111-111111111111', 'Mangalsutra', 'mangalsutra', '💛', 6, true),
    ('ca777777-7777-4777-8777-777777777777', '11111111-1111-4111-8111-111111111111', 'Solitaires', 'solitaires', '💎', 7, true),
    ('ca888888-8888-4888-8888-888888888888', '11111111-1111-4111-8111-111111111111', 'Gold Coins & Bars', 'coins-bars', '🪙', 8, true)
ON CONFLICT (tenant_id, slug) DO NOTHING;

-- 5. Master Bullion & Metal Rates (All minor units in paise: ₹7,650/g = 765000)
INSERT INTO catalog.gold_rates (id, tenant_id, metal, karat, rate_per_gram_minor, source, effective_at) VALUES
    ('da111111-1111-4111-8111-111111111111', '11111111-1111-4111-8111-111111111111', 'gold', '24K', 765000, 'manual', NOW()),
    ('da222222-2222-4222-8222-222222222222', '11111111-1111-4111-8111-111111111111', 'gold', '22K', 701000, 'manual', NOW()),
    ('da333333-3333-4333-8333-333333333333', '11111111-1111-4111-8111-111111111111', 'gold', '18K', 574000, 'manual', NOW()),
    ('da444444-4444-4444-8444-444444444444', '11111111-1111-4111-8111-111111111111', 'gold', '14K', 447500, 'manual', NOW()),
    ('da555555-5555-4555-8555-555555555555', '11111111-1111-4111-8111-111111111111', 'platinum', '950', 315000, 'manual', NOW()),
    ('da666666-6666-4666-8666-666666666666', '11111111-1111-4111-8111-111111111111', 'silver', '999', 9200, 'manual', NOW())
ON CONFLICT (id) DO NOTHING;

-- 6. Master Taxonomy Terms
INSERT INTO catalog.taxonomy_terms (tenant_id, kind, value, label, position, is_active) VALUES
    ('11111111-1111-4111-8111-111111111111', 'metal', 'Gold', 'Yellow Gold (Au)', 1, true),
    ('11111111-1111-4111-8111-111111111111', 'metal', 'Rose Gold', 'Rose Gold', 2, true),
    ('11111111-1111-4111-8111-111111111111', 'metal', 'White Gold', 'White Gold', 3, true),
    ('11111111-1111-4111-8111-111111111111', 'metal', 'Platinum', 'Platinum (Pt 950)', 4, true),
    ('11111111-1111-4111-8111-111111111111', 'purity', '24K', '24K Fine Gold (999)', 1, true),
    ('11111111-1111-4111-8111-111111111111', 'purity', '22K', '22K Hallmark Gold (BIS 916)', 2, true),
    ('11111111-1111-4111-8111-111111111111', 'purity', '18K', '18K Diamond Standard (750)', 3, true),
    ('11111111-1111-4111-8111-111111111111', 'purity', '14K', '14K Everyday Gold (585)', 4, true),
    ('11111111-1111-4111-8111-111111111111', 'family', 'Plain Gold', 'Plain Gold Fine Jewellery', 1, true),
    ('11111111-1111-4111-8111-111111111111', 'family', 'Diamond', 'Certified Natural Diamond', 2, true),
    ('11111111-1111-4111-8111-111111111111', 'family', 'Polki & Kundan', 'Heritage Polki & Kundan Jadau', 3, true),
    ('11111111-1111-4111-8111-111111111111', 'family', 'Temple', 'Handcrafted South Indian Temple', 4, true),
    ('11111111-1111-4111-8111-111111111111', 'style', 'Classic', 'Classic Elegance', 1, true),
    ('11111111-1111-4111-8111-111111111111', 'style', 'Bridal', 'Royal Bridal Collection', 2, true),
    ('11111111-1111-4111-8111-111111111111', 'style', 'Contemporary', 'Contemporary Chic', 3, true),
    ('11111111-1111-4111-8111-111111111111', 'occasion', 'Daily wear', 'Daily wear', 1, true),
    ('11111111-1111-4111-8111-111111111111', 'occasion', 'Wedding', 'Wedding & Muhurtham', 2, true),
    ('11111111-1111-4111-8111-111111111111', 'occasion', 'Festival', 'Festive Celebrations', 3, true)
ON CONFLICT DO NOTHING;

-- 7. Master Collections
INSERT INTO catalog.collections (id, tenant_id, name, slug, route, visible, position) VALUES
    ('ea111111-1111-4111-8111-111111111111', '11111111-1111-4111-8111-111111111111', 'Voyage of Hearts', 'voyage-of-hearts', '/collection/voyage-of-hearts', true, 1),
    ('ea222222-2222-4222-8222-222222222222', '11111111-1111-4111-8111-111111111111', 'Bandhan Bridal', 'bandhan', '/collection/bandhan', true, 2),
    ('ea333333-3333-4333-8333-333333333333', '11111111-1111-4111-8111-111111111111', 'Royal Solitaires', 'solitaires', '/collection/solitaires', true, 3),
    ('ea444444-4444-4444-8444-444444444444', '11111111-1111-4111-8111-111111111111', 'Divyadarsanam Temple', 'divyadarsanam', '/collection/divyadarsanam', true, 4)
ON CONFLICT DO NOTHING;

-- 8. Master B2B Fine Jewellery Products
INSERT INTO catalog.products (
    id, tenant_id, seller_id, brand_id, category_id,
    name, slug, sku, seo_title, description, status, hsn_code,
    pricing_mode, price_minor, mrp_minor, price_usd_minor,
    net_weight_mg, gross_weight_mg, stone_value_minor,
    making_charge_kind, making_charge_value,
    minimum_order_quantity, delivery_days,
    family, style, metal, purity, audience,
    occasions, highlights,
    rating_sum, review_count, search_text,
    created_at, updated_at
) VALUES
(
    'fa111111-1111-4111-8111-111111111111',
    '11111111-1111-4111-8111-111111111111',
    '22222222-2222-4222-8222-222222222222',
    'ba111111-1111-4111-8111-111111111111',
    'ca111111-1111-4111-8111-111111111111',
    'Aurelle 22K Royal Flourish Gold Ring',
    'aurelle-22k-royal-flourish-gold-ring',
    'AUR-RG-22K-001',
    'Aurelle 22K BIS Hallmarked Royal Flourish Gold Ring',
    'Hand-crafted fine 22K BIS 916 hallmarked yellow gold ring with laser-cut floral filigree.',
    'active',
    '7113 19 10',
    'weight_based',
    5280000, -- ₹52,800
    5850000, -- ₹58,500
    64000,   -- $640
    6800,    -- 6.80 g in mg
    7100,    -- 7.10 g in mg
    0,
    'per_gram',
    45000,   -- ₹450/g making charge in paise
    2,
    3,
    'Plain Gold',
    'Classic',
    'Gold',
    '22K',
    'Women',
    ARRAY['Daily wear', 'Festival'],
    ARRAY['BIS 916 Hallmarked Gold', 'Zero cadmium solder', 'Insured armored dispatch'],
    48, 10,
    'aurelle 22k royal flourish gold ring aur-rg-22k-001',
    NOW(), NOW()
),
(
    'fa222222-2222-4222-8222-222222222222',
    '11111111-1111-4111-8111-111111111111',
    '22222222-2222-4222-8222-222222222222',
    'ba222222-2222-4222-8222-222222222222',
    'ca222222-2222-4222-8222-222222222222',
    'Kirtilals Heritage Kasu Malai 22K Necklace',
    'kirtilals-heritage-kasu-malai-22k-necklace',
    'KIR-NC-22K-042',
    'Kirtilals Heritage Lakshmi Kasu Malai Gold Necklace',
    'Traditional handcrafted temple Lakshmi Kasu Malai with antique finish and certified BIS 916 hallmarks.',
    'active',
    '7113 19 10',
    'weight_based',
    34500000, -- ₹3,45,000
    38000000, -- ₹3,80,000
    415000,   -- $4,150
    42500,    -- 42.50 g in mg
    44000,    -- 44.00 g in mg
    0,
    'per_gram',
    52000,    -- ₹520/g making charge in paise
    1,
    4,
    'Temple',
    'Bridal',
    'Gold',
    '22K',
    'Bridal',
    ARRAY['Wedding', 'Festival'],
    ARRAY['BIS 916 Hallmark with HUID', 'Handcrafted Lakshmi coins', 'Temple antique patina'],
    96, 20,
    'kirtilals heritage kasu malai 22k necklace kir-nc-22k-042',
    NOW(), NOW()
),
(
    'fa333333-3333-4333-8333-333333333333',
    '11111111-1111-4111-8111-111111111111',
    '22222222-2222-4222-8222-222222222222',
    'ba333333-3333-4333-8333-333333333333',
    'ca777777-7777-4777-8777-777777777777',
    'DOA Certified 1.50 Ct Solitaire Diamond Ring 18K',
    'doa-certified-1-50-ct-solitaire-diamond-ring-18k',
    'DOA-SL-18K-007',
    'DOA 1.50 Carat IGI Certified Solitaire Ring 18K White Gold',
    'Exquisite 1.50 Carat VVS1 E-Color ideal cut natural diamond mounted on an 18K white gold micro-pave shank.',
    'active',
    '7113 19 20',
    'fixed',
    48500000, -- ₹4,85,000
    55000000, -- ₹5,50,000
    585000,   -- $5,850
    4100,     -- 4.10 g in mg
    4400,     -- 4.40 g in mg
    41500000, -- stone value
    'flat',
    2500000,
    1,
    2,
    'Diamond',
    'Classic',
    'White Gold',
    '18K',
    'Women',
    ARRAY['Engagement', 'Anniversary'],
    ARRAY['IGI Certified 1.50 Ct Natural Diamond', 'Laser inscribed girdle', '18K Hallmarked White Gold'],
    50, 10,
    'doa certified 1.50 ct solitaire diamond ring 18k doa-sl-18k-007',
    NOW(), NOW()
)
ON CONFLICT (id) DO NOTHING;

-- 9. Stock Levels
INSERT INTO catalog.stock_levels (product_id, on_hand, reserved, low_stock_threshold, updated_at) VALUES
    ('fa111111-1111-4111-8111-111111111111', 25, 0, 5, NOW()),
    ('fa222222-2222-4222-8222-222222222222', 8, 0, 2, NOW()),
    ('fa333333-3333-4333-8333-333333333333', 12, 0, 3, NOW())
ON CONFLICT (product_id) DO NOTHING;

-- 10. Product Specs
INSERT INTO catalog.product_specs (id, product_id, field_key, field_value, position) VALUES
    ('aa111111-1111-4111-8111-111111111111', 'fa111111-1111-4111-8111-111111111111', 'Gross Weight', '7.10 g', 1),
    ('aa222222-2222-4222-8222-222222222222', 'fa111111-1111-4111-8111-111111111111', 'Net Gold Weight', '6.80 g', 2),
    ('aa333333-3333-4333-8333-333333333333', 'fa111111-1111-4111-8111-111111111111', 'Wastage (VA)', '10%', 3),
    ('aa444444-4444-4444-8444-444444444444', 'fa111111-1111-4111-8111-111111111111', 'HUID', 'AB1082', 4),
    ('aa555555-5555-4555-8555-555555555555', 'fa111111-1111-4111-8111-111111111111', 'Purity Standard', 'BIS 916 Hallmarked', 5),
    ('aa666666-6666-4666-8666-666666666666', 'fa222222-2222-4222-8222-222222222222', 'Gross Weight', '44.00 g', 1),
    ('aa777777-7777-4777-8777-777777777777', 'fa222222-2222-4222-8222-222222222222', 'Net Gold Weight', '42.50 g', 2),
    ('aa888888-8888-4888-8888-888888888888', 'fa222222-2222-4222-8222-222222222222', 'HUID', 'KL9921', 3),
    ('aa999999-9999-4999-8999-999999999999', 'fa333333-3333-4333-8333-333333333333', 'Diamond Carat', '1.50 Ct', 1),
    ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'fa333333-3333-4333-8333-333333333333', 'Diamond Clarity', 'VVS1', 2),
    ('aabbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'fa333333-3333-4333-8333-333333333333', 'Diamond Color', 'E Color', 3),
    ('aacccccc-cccc-4ccc-8ccc-cccccccccccc', 'fa333333-3333-4333-8333-333333333333', 'Lab Certificate', 'IGI Certified', 4)
ON CONFLICT (id) DO NOTHING;

-- 11. Wholesale B2B Price Tiers
INSERT INTO catalog.wholesale_price_tiers (id, product_id, minimum_quantity, unit_price_minor) VALUES
    ('ba111111-1111-4111-8111-111111111112', 'fa111111-1111-4111-8111-111111111111', 5, 5100000), -- 5+ units: ₹51,000
    ('ba222222-2222-4222-8222-222222222223', 'fa111111-1111-4111-8111-111111111111', 10, 4950000), -- 10+ units: ₹49,500
    ('ba333333-3333-4333-8333-333333333334', 'fa222222-2222-4222-8222-222222222222', 3, 33500000)  -- 3+ units: ₹3,35,000
ON CONFLICT (id) DO NOTHING;
