-- ============================================================================
-- BASE SQL DATABASE: COFFEE SHOP SIMULATOR
-- Target PostgreSQL: 14+ | Encoding: UTF8
-- ============================================================================

-- 1. KATEGORI GAME & PRESET AVATAR
CREATE TABLE IF NOT EXISTS game_categories (
  id SERIAL PRIMARY KEY,
  code VARCHAR(40) NOT NULL UNIQUE,
  name VARCHAR(100) NOT NULL,
  default_business_label VARCHAR(80) NOT NULL DEFAULT 'Nama Tempat Usaha',
  description TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS avatar_presets (
  id SERIAL PRIMARY KEY,
  code VARCHAR(50) NOT NULL UNIQUE,
  name VARCHAR(100) NOT NULL,
  gender VARCHAR(20) NOT NULL DEFAULT 'unspecified',
  hair_style VARCHAR(50) NOT NULL DEFAULT 'default',
  outfit_code VARCHAR(50) NOT NULL DEFAULT 'apron_basic',
  hat_code VARCHAR(50),
  sprite_asset_key VARCHAR(120) NOT NULL DEFAULT 'avatar_default',
  sprite_key VARCHAR(120) NOT NULL DEFAULT 'avatar_default',
  description TEXT,
  is_unlocked_default BOOLEAN NOT NULL DEFAULT TRUE,
  game_category_id INTEGER REFERENCES game_categories(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 2. BIODATA PEMAIN & DAFTAR TEMPAT USAHA
CREATE TABLE IF NOT EXISTS biodata (
  id SERIAL PRIMARY KEY,
  player_code VARCHAR(40) NOT NULL UNIQUE,
  display_name VARCHAR(100) NOT NULL,
  business_name VARCHAR(120) NOT NULL,
  game_category_id INTEGER NOT NULL REFERENCES game_categories(id) ON DELETE RESTRICT,
  bio TEXT,
  level INTEGER NOT NULL DEFAULT 1,
  exp INTEGER NOT NULL DEFAULT 0,
  cash BIGINT NOT NULL DEFAULT 150000,
  reputation INTEGER NOT NULL DEFAULT 10,
  active_avatar_id INTEGER REFERENCES avatar_presets(id) ON DELETE SET NULL,
  skin_tone VARCHAR(30) NOT NULL DEFAULT 'warm_tan',
  custom_hair_color VARCHAR(30) NOT NULL DEFAULT '#2B1B17',
  custom_shirt_color VARCHAR(30) NOT NULL DEFAULT '#E67E22',
  status VARCHAR(20) NOT NULL DEFAULT 'active',
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_biodata_game_category_id
  ON biodata(game_category_id);

CREATE TABLE IF NOT EXISTS business_listings (
  id SERIAL PRIMARY KEY,
  biodata_id INTEGER NOT NULL REFERENCES biodata(id) ON DELETE CASCADE,
  game_category_id INTEGER NOT NULL REFERENCES game_categories(id) ON DELETE RESTRICT,
  business_name VARCHAR(120) NOT NULL,
  tagline VARCHAR(160),
  district_zone VARCHAR(80) NOT NULL DEFAULT 'pusat_kota',
  seating_capacity INTEGER NOT NULL DEFAULT 8,
  is_open BOOLEAN NOT NULL DEFAULT TRUE,
  popularity INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT uq_business_listings_category_name UNIQUE (game_category_id, business_name)
);

CREATE INDEX IF NOT EXISTS idx_business_listings_category
  ON business_listings(game_category_id);

CREATE INDEX IF NOT EXISTS idx_business_listings_biodata
  ON business_listings(biodata_id);

-- 3. PROFIL COFFEE SHOP & PENGATURAN KAMERA / ZOOM
CREATE TABLE IF NOT EXISTS coffee_shop_profiles (
  id SERIAL PRIMARY KEY,
  biodata_id INTEGER NOT NULL UNIQUE REFERENCES biodata(id) ON DELETE CASCADE,
  business_listing_id INTEGER UNIQUE REFERENCES business_listings(id) ON DELETE SET NULL,
  player_exp INTEGER NOT NULL DEFAULT 0,
  business_exp INTEGER NOT NULL DEFAULT 0,
  gross_revenue NUMERIC(14, 2) NOT NULL DEFAULT 0.00,
  total_buyers INTEGER NOT NULL DEFAULT 0,
  cups_sold INTEGER NOT NULL DEFAULT 0,
  likes_count INTEGER NOT NULL DEFAULT 0,
  reputation INTEGER NOT NULL DEFAULT 10,
  business_level INTEGER NOT NULL DEFAULT 1,
  player_level INTEGER NOT NULL DEFAULT 1,
  house_level INTEGER NOT NULL DEFAULT 1,
  balance NUMERIC(14, 2) NOT NULL DEFAULT 150000.00,
  current_mission VARCHAR(160) NOT NULL DEFAULT 'Selesaikan misi harian dari Kepala Toko',
  active_mission_code VARCHAR(60) NOT NULL DEFAULT 'MSN_STORE_001',
  mission_progress INTEGER NOT NULL DEFAULT 0,
  mission_target INTEGER NOT NULL DEFAULT 5,
  review_stars NUMERIC(3, 2) NOT NULL DEFAULT 5.00,
  rating_count INTEGER NOT NULL DEFAULT 0,
  day_count INTEGER NOT NULL DEFAULT 1,
  stamina INTEGER NOT NULL DEFAULT 100,
  max_stamina INTEGER NOT NULL DEFAULT 100,
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS camera_settings (
  id SERIAL PRIMARY KEY,
  biodata_id INTEGER NOT NULL UNIQUE REFERENCES biodata(id) ON DELETE CASCADE,
  view_mode VARCHAR(30) NOT NULL DEFAULT 'first_person_hands',
  -- Pilihan view_mode:
  -- 'first_person_hands' : Mata avatar / hanya kedua tangan terlihat (FPP barista)
  -- 'third_person_back'  : Di belakang avatar (TPP standar)
  -- 'five_person_wide'   : Sudut pandang luas / bird-eye wide overview
  zoom_distance NUMERIC(5, 2) NOT NULL DEFAULT 1.50,
  min_zoom NUMERIC(5, 2) NOT NULL DEFAULT 0.60,
  max_zoom NUMERIC(5, 2) NOT NULL DEFAULT 8.50,
  pinch_sensitivity NUMERIC(5, 2) NOT NULL DEFAULT 1.00,
  wheel_sensitivity NUMERIC(5, 2) NOT NULL DEFAULT 1.00,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 4. STASIUN BAR, MESIN KASIR, ALAT RACIK & MEJA PICK-UP
CREATE TABLE IF NOT EXISTS coffee_stations (
  id SERIAL PRIMARY KEY,
  business_listing_id INTEGER NOT NULL REFERENCES business_listings(id) ON DELETE CASCADE,
  station_code VARCHAR(50) NOT NULL,
  station_name VARCHAR(100) NOT NULL,
  station_type VARCHAR(40) NOT NULL,
  -- 'cashier_pos', 'espresso_maker', 'syrup_station', 'sugar_station',
  -- 'milk_steamer', 'mixer_finishing', 'cup_rack', 'pickup_counter',
  -- 'customer_academy', 'customer_self_service'
  role_owner VARCHAR(20) NOT NULL DEFAULT 'bartender',
  -- 'bartender' atau 'customer' (academy & self service khusus pelanggan)
  pos_library_ref VARCHAR(100),
  blender_asset_key VARCHAR(120),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT uq_station_per_business UNIQUE (business_listing_id, station_code)
);

CREATE TABLE IF NOT EXISTS drink_recipes (
  id SERIAL PRIMARY KEY,
  code VARCHAR(50) NOT NULL UNIQUE,
  name VARCHAR(100) NOT NULL,
  base_price NUMERIC(12, 2) NOT NULL DEFAULT 25000.00,
  prep_time_sec INTEGER NOT NULL DEFAULT 18,
  order_timeout_sec INTEGER NOT NULL DEFAULT 200,
  requires_espresso BOOLEAN NOT NULL DEFAULT TRUE,
  requires_syrup BOOLEAN NOT NULL DEFAULT FALSE,
  requires_sugar BOOLEAN NOT NULL DEFAULT FALSE,
  requires_steamed_milk BOOLEAN NOT NULL DEFAULT FALSE,
  requires_mixing_finishing BOOLEAN NOT NULL DEFAULT TRUE,
  is_active BOOLEAN NOT NULL DEFAULT TRUE
);

-- 5. ANTREAN ORDER PELANGGAN & MEJA PICK-UP
CREATE TABLE IF NOT EXISTS customer_orders (
  id SERIAL PRIMARY KEY,
  business_listing_id INTEGER NOT NULL REFERENCES business_listings(id) ON DELETE CASCADE,
  order_code VARCHAR(40) NOT NULL UNIQUE,
  customer_name VARCHAR(80) NOT NULL,
  service_mode VARCHAR(20) NOT NULL DEFAULT 'dine_in',
  -- 'dine_in' (pakai gelas/cup dine-in) atau 'take_away'
  order_status VARCHAR(30) NOT NULL DEFAULT 'waiting_queue',
  -- 'waiting_queue' (antre/diam saat barista meracik)
  -- 'accepted' (order sudah diambil barista)
  -- 'brewing' (sedang diracik / batch brew)
  -- 'ready_at_pickup' (siap di meja pick-up, nama dipanggil)
  -- 'picked_up' (pelanggan sudah mengambil kopi)
  -- 'expired' (waktu tunggu habis)
  total_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
  remaining_wait_sec INTEGER NOT NULL DEFAULT 200,
  customer_called BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS customer_order_items (
  id SERIAL PRIMARY KEY,
  order_id INTEGER NOT NULL REFERENCES customer_orders(id) ON DELETE CASCADE,
  recipe_id INTEGER NOT NULL REFERENCES drink_recipes(id) ON DELETE RESTRICT,
  quantity INTEGER NOT NULL DEFAULT 1,
  batch_group_key VARCHAR(80),
  item_status VARCHAR(25) NOT NULL DEFAULT 'pending',
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 6. KEPALA TOKO & MISI HARIAN
CREATE TABLE IF NOT EXISTS store_managers (
  id SERIAL PRIMARY KEY,
  business_listing_id INTEGER NOT NULL UNIQUE REFERENCES business_listings(id) ON DELETE CASCADE,
  manager_name VARCHAR(80) NOT NULL,
  title VARCHAR(80) NOT NULL DEFAULT 'Kepala Toko',
  greeting_quote TEXT,
  avatar_key VARCHAR(100) NOT NULL DEFAULT 'manager_store_01',
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS daily_missions (
  id SERIAL PRIMARY KEY,
  business_listing_id INTEGER NOT NULL REFERENCES business_listings(id) ON DELETE CASCADE,
  manager_id INTEGER REFERENCES store_managers(id) ON DELETE SET NULL,
  mission_code VARCHAR(60) NOT NULL,
  day_number INTEGER NOT NULL DEFAULT 1,
  title VARCHAR(140) NOT NULL,
  description TEXT,
  target_type VARCHAR(40) NOT NULL,
  -- 'brew_cups', 'batch_brew_same_drink', 'pickup_served', 'zoom_view_check'
  target_count INTEGER NOT NULL DEFAULT 5,
  current_count INTEGER NOT NULL DEFAULT 0,
  reward_cash NUMERIC(12, 2) NOT NULL DEFAULT 25000.00,
  reward_exp INTEGER NOT NULL DEFAULT 50,
  reward_reputation INTEGER NOT NULL DEFAULT 5,
  is_completed BOOLEAN NOT NULL DEFAULT FALSE,
  claimed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT uq_daily_mission UNIQUE (business_listing_id, day_number, mission_code)
);

-- 7. MANIFEST ASET BLENDER 5.3
CREATE TABLE IF NOT EXISTS blender_asset_manifests (
  id SERIAL PRIMARY KEY,
  asset_key VARCHAR(120) NOT NULL UNIQUE,
  category VARCHAR(50) NOT NULL,
  -- 'chair', 'table', 'pos_machine', 'coffee_equipment', 'pickup_desk', 'avatar_rig'
  blender_version VARCHAR(30) NOT NULL DEFAULT '5.3',
  blend_file_path TEXT NOT NULL,
  exported_scene_path TEXT NOT NULL,
  seat_anchor_offset JSONB,
  collision_profile VARCHAR(60) NOT NULL DEFAULT 'trimesh_safe',
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================================
-- SEED DATA AWAL (BASE DATA)
-- ============================================================================
INSERT INTO game_categories (code, name, default_business_label, description)
VALUES
  ('coffee_shop', 'Coffee Shop Simulator', 'Nama Coffee Shop', 'Kelola kedai kopi, racik minuman, atur menu, dan kembangkan tempat nongkrong.'),
  ('warung', 'Warung Life Simulator', 'Nama Warung', 'Kelola warung harian, stok bahan, menu masakan, dan layani pembeli.'),
  ('warkop', 'Warkop Simulator', 'Nama Warkop', 'Kelola warung kopi santai, aneka kopi sachet/seduh, gorengan, dan pelanggan setia.'),
  ('warnet', 'Warnet Simulator', 'Nama Warnet', 'Kelola bilik PC, spesifikasi komputer, paket billing, dan koneksi internet.'),
  ('merchant', 'Merchant & Stall Simulator', 'Nama Lapak / Toko', 'Kelola lapak dagang, kios, atau gerobak usaha berbagai jenis.')
ON CONFLICT (code) DO NOTHING;

INSERT INTO avatar_presets (
  code, name, gender, hair_style, outfit_code, hat_code,
  sprite_asset_key, sprite_key, description, is_unlocked_default, game_category_id
)
SELECT
  'AVT_BARISTA_01', 'Barista Klasik', 'male', 'short_undercut', 'apron_espresso', NULL,
  'sprites/avatars/barista_01.png', 'barista_01', 'Preset barista utama untuk Coffee Shop', TRUE, gc.id
FROM game_categories gc
WHERE gc.code = 'coffee_shop'
  AND NOT EXISTS (SELECT 1 FROM avatar_presets WHERE code = 'AVT_BARISTA_01');

INSERT INTO avatar_presets (
  code, name, gender, hair_style, outfit_code, hat_code,
  sprite_asset_key, sprite_key, description, is_unlocked_default, game_category_id
)
SELECT
  'AVT_ROASTER_02', 'Roaster & Brewer', 'female', 'long_wavy', 'apron_linen', NULL,
  'sprites/avatars/roaster_02.png', 'roaster_02', 'Preset brewer & barista untuk Coffee Shop', TRUE, gc.id
FROM game_categories gc
WHERE gc.code = 'coffee_shop'
  AND NOT EXISTS (SELECT 1 FROM avatar_presets WHERE code = 'AVT_ROASTER_02');

INSERT INTO biodata (
  player_code, display_name, business_name, game_category_id, bio,
  level, exp, cash, reputation, active_avatar_id,
  skin_tone, custom_hair_color, custom_shirt_color, status
)
SELECT
  'PLY_CS_001', 'Raka Pratama', 'Kopi Senja Corner', gc.id,
  'Pegawai barista yang merintis kedai kopi hangat dengan bimbingan Kepala Toko.',
  1, 0, 150000, 10, ap.id,
  'warm_tan', '#2B1B17', '#E67E22', 'active'
FROM game_categories gc
LEFT JOIN avatar_presets ap ON ap.code = 'AVT_BARISTA_01'
WHERE gc.code = 'coffee_shop'
  AND NOT EXISTS (SELECT 1 FROM biodata WHERE player_code = 'PLY_CS_001');

INSERT INTO business_listings (
  biodata_id, game_category_id, business_name, tagline,
  district_zone, seating_capacity, is_open, popularity
)
SELECT
  b.id, b.game_category_id, b.business_name,
  'Espresso bar hangat & manual brew pilihan di sudut kota',
  'taman_kota', 8, TRUE, 15
FROM biodata b
JOIN game_categories gc ON b.game_category_id = gc.id
WHERE gc.code = 'coffee_shop'
  AND b.business_name = 'Kopi Senja Corner'
  AND NOT EXISTS (
    SELECT 1 FROM business_listings bl
    WHERE bl.biodata_id = b.id AND bl.business_name = b.business_name
  );

INSERT INTO coffee_shop_profiles (
  biodata_id, business_listing_id, player_exp, business_exp,
  gross_revenue, total_buyers, cups_sold, likes_count, reputation,
  business_level, player_level, house_level, balance,
  current_mission, active_mission_code, mission_progress, mission_target,
  review_stars, rating_count, day_count, stamina, max_stamina
)
SELECT
  b.id, bl.id, b.exp, 0,
  0.00, 0, 0, 0, b.reputation,
  1, b.level, 1, b.cash::NUMERIC(14, 2),
  'Selesaikan 5 gelas kopi sesuai pesanan dari Kepala Toko', 'MSN_STORE_001', 0, 5,
  5.00, 0, 1, 100, 100
FROM biodata b
JOIN game_categories gc ON b.game_category_id = gc.id
LEFT JOIN business_listings bl
  ON bl.biodata_id = b.id AND bl.business_name = b.business_name
WHERE gc.code = 'coffee_shop'
  AND NOT EXISTS (SELECT 1 FROM coffee_shop_profiles csp WHERE csp.biodata_id = b.id);

INSERT INTO camera_settings (
  biodata_id, view_mode, zoom_distance, min_zoom, max_zoom, pinch_sensitivity, wheel_sensitivity
)
SELECT b.id, 'first_person_hands', 1.20, 0.50, 9.00, 1.00, 1.00
FROM biodata b
WHERE b.player_code = 'PLY_CS_001'
  AND NOT EXISTS (SELECT 1 FROM camera_settings cs WHERE cs.biodata_id = b.id);

INSERT INTO drink_recipes (
  code, name, base_price, prep_time_sec, order_timeout_sec,
  requires_espresso, requires_syrup, requires_sugar, requires_steamed_milk, requires_mixing_finishing
)
VALUES
  ('ESP_HOT', 'Espresso Shot', 20000.00, 12, 180, TRUE, FALSE, FALSE, FALSE, TRUE),
  ('AMER_ICE', 'Americano', 24000.00, 14, 195, TRUE, FALSE, FALSE, FALSE, TRUE),
  ('LATTE_ART', 'Cafe Latte', 28000.00, 20, 220, TRUE, FALSE, FALSE, TRUE, TRUE),
  ('CAPPUCCINO', 'Cappuccino', 30000.00, 20, 225, TRUE, FALSE, FALSE, TRUE, TRUE),
  ('GULA_AREN', 'Kopi Susu Gula Aren', 30000.00, 22, 240, TRUE, TRUE, TRUE, TRUE, TRUE),
  ('CARAMEL_MAC', 'Caramel Macchiato', 34000.00, 24, 255, TRUE, TRUE, FALSE, TRUE, TRUE)
ON CONFLICT (code) DO UPDATE SET
  order_timeout_sec = EXCLUDED.order_timeout_sec,
  prep_time_sec = EXCLUDED.prep_time_sec;

INSERT INTO coffee_stations (
  business_listing_id, station_code, station_name, station_type, role_owner, pos_library_ref, blender_asset_key
)
SELECT
  bl.id, v.station_code, v.station_name, v.station_type, v.role_owner, v.pos_library_ref, v.blender_asset_key
FROM business_listings bl
CROSS JOIN (
  VALUES
    ('ST_POS_2026', 'Mesin Kasir POS 2026', 'cashier_pos', 'bartender', 'pos_sdk_2026_v1', 'blender_pos_2026'),
    ('ST_ESPRESSO', 'Coffee Maker Espresso', 'espresso_maker', 'bartender', NULL, 'blender_coffee_maker'),
    ('ST_SYRUP', 'Dispenser Sirup', 'syrup_station', 'bartender', NULL, 'blender_syrup_rack'),
    ('ST_SUGAR', 'Wadah Gula & Pemanis', 'sugar_station', 'bartender', NULL, 'blender_sugar_dispenser'),
    ('ST_STEAMER', 'Milk Steamer', 'milk_steamer', 'bartender', NULL, 'blender_milk_steamer'),
    ('ST_MIX_FINISH', 'Mixing & Finishing Bar', 'mixer_finishing', 'bartender', NULL, 'blender_mixer_finishing'),
    ('ST_CUP_RACK', 'Rak Gelas / Cup Dine-In', 'cup_rack', 'bartender', NULL, 'blender_dinein_cups'),
    ('ST_PICKUP', 'Meja Pick-Up Pesanan', 'pickup_counter', 'bartender', NULL, 'blender_pickup_table'),
    ('ST_ACADEMY', 'Coffee Academy (Pelanggan)', 'customer_academy', 'customer', NULL, 'blender_academy_zone'),
    ('ST_SELF_SRV', 'Self Service (Pelanggan)', 'customer_self_service', 'customer', NULL, 'blender_self_service')
) AS v(station_code, station_name, station_type, role_owner, pos_library_ref, blender_asset_key)
WHERE bl.business_name = 'Kopi Senja Corner'
ON CONFLICT (business_listing_id, station_code) DO NOTHING;

INSERT INTO store_managers (
  business_listing_id, manager_name, title, greeting_quote, avatar_key
)
SELECT
  bl.id, 'Bu Ratna Wijaya', 'Kepala Toko',
  'Selamat bertugas hari ini! Pastikan alur kasir, racikan kopi, dan meja pick-up berjalan rapi.',
  'manager_store_01'
FROM business_listings bl
WHERE bl.business_name = 'Kopi Senja Corner'
  AND NOT EXISTS (SELECT 1 FROM store_managers sm WHERE sm.business_listing_id = bl.id);

INSERT INTO daily_missions (
  business_listing_id, manager_id, mission_code, day_number,
  title, description, target_type, target_count, reward_cash, reward_exp, reward_reputation
)
SELECT
  bl.id, sm.id, v.mission_code, 1, v.title, v.description, v.target_type, v.target_count,
  v.reward_cash, v.reward_exp, v.reward_reputation
FROM business_listings bl
LEFT JOIN store_managers sm ON sm.business_listing_id = bl.id
CROSS JOIN (
  VALUES
    ('MSN_STORE_001', 'Racik 5 Gelas Kopi', 'Selesaikan 5 pesanan kopi hingga diletakkan di meja pick-up.', 'brew_cups', 5, 35000.00, 60, 5),
    ('MSN_STORE_002', 'Batch Brewing Efisien', 'Racik minimal 2 kopi berjenis sama sekaligus dalam satu sesi.', 'batch_brew_same_drink', 1, 25000.00, 45, 4),
    ('MSN_STORE_003', 'Panggil & Layani Pick-Up', 'Layani pelanggan mengambil kopinya di meja pick-up setelah nama dipanggil.', 'pickup_served', 4, 30000.00, 50, 5)
) AS v(mission_code, title, description, target_type, target_count, reward_cash, reward_exp, reward_reputation)
WHERE bl.business_name = 'Kopi Senja Corner'
ON CONFLICT (business_listing_id, day_number, mission_code) DO NOTHING;

INSERT INTO blender_asset_manifests (
  asset_key, category, blender_version, blend_file_path, exported_scene_path, seat_anchor_offset, collision_profile
)
VALUES
  ('blender_pos_2026', 'pos_machine', '5.3', 'C:/Data/Project/Game/blender/pos_2026.blend', 'res://assets/models/pos_2026.glb', NULL, 'box_safe'),
  ('blender_coffee_maker', 'coffee_equipment', '5.3', 'C:/Data/Project/Game/blender/coffee_bar_suite.blend', 'res://assets/models/coffee_maker.glb', NULL, 'box_safe'),
  ('blender_syrup_rack', 'coffee_equipment', '5.3', 'C:/Data/Project/Game/blender/coffee_bar_suite.blend', 'res://assets/models/syrup_station.glb', NULL, 'box_safe'),
  ('blender_sugar_dispenser', 'coffee_equipment', '5.3', 'C:/Data/Project/Game/blender/coffee_bar_suite.blend', 'res://assets/models/sugar_station.glb', NULL, 'box_safe'),
  ('blender_milk_steamer', 'coffee_equipment', '5.3', 'C:/Data/Project/Game/blender/coffee_bar_suite.blend', 'res://assets/models/milk_steamer.glb', NULL, 'box_safe'),
  ('blender_mixer_finishing', 'coffee_equipment', '5.3', 'C:/Data/Project/Game/blender/coffee_bar_suite.blend', 'res://assets/models/mixer_finishing.glb', NULL, 'box_safe'),
  ('blender_dinein_cups', 'coffee_equipment', '5.3', 'C:/Data/Project/Game/blender/coffee_bar_suite.blend', 'res://assets/models/dinein_cups.glb', NULL, 'box_safe'),
  ('blender_pickup_table', 'pickup_desk', '5.3', 'C:/Data/Project/Game/blender/pickup_table.blend', 'res://assets/models/pickup_table.glb', NULL, 'trimesh_safe'),
  ('blender_chair_lounge', 'chair', '5.3', 'C:/Data/Project/Game/blender/seating_set.blend', 'res://assets/models/chair_lounge.glb', '{"x": 0.0, "y": 0.45, "z": 0.05, "pitch_deg": 0.0}'::jsonb, 'convex_safe'),
  ('blender_chair_stool', 'chair', '5.3', 'C:/Data/Project/Game/blender/seating_set.blend', 'res://assets/models/chair_stool.glb', '{"x": 0.0, "y": 0.62, "z": 0.02, "pitch_deg": 0.0}'::jsonb, 'convex_safe')
ON CONFLICT (asset_key) DO NOTHING;
