---
name: android-export-and-cloud-sync
description: >-
  Work on Android APK build configuration, emulator run, Vercel backend endpoints,
  Neon PostgreSQL databases (roleplay & game_db), or Cloud profile synchronization.
  Use when editing export_presets.cfg, build_android.ps1, cloud sync scripts,
  or backend bridge files (index.js, roleplay.js, roleplay_coffee_shop.js).
---

# Android Export, Vercel Backend & Neon Cloud Sync

Gunakan skill ini saat mengubah build APK Roleplay, integrasi backend Vercel (`https://backend-coffeeshopsimulator.vercel.app`), atau sinkronisasi data ke Neon PostgreSQL.

## 1. Peta Neon PostgreSQL (`winter-silence-02390110` — Branch `production`)
Owner semua database: `neondb_owner`.

### A. Database `roleplay` (Env Vercel: `ROLEPLAY_DATABASE_URL`)
Digunakan untuk progres global Roleplay, kontrak pekerjaan, dan checkpoint lokasi. Semua tabel berada di dalam schema **`roleplay`**:
- **`roleplay.players`** menyimpan ID, hash Bearer token, revisi, level, XP, kamera, dan `username` opsional. Indeks unik parsial membiarkan pemain lama tetap memiliki `NULL`. Username 3–24 karakter memakai huruf kecil, angka, atau garis bawah.
- **`roleplay.cloud_accounts`**, **`cloud_devices`**, dan **`cloud_player_extensions`** menyimpan backup, tautan perangkat, dan data tambahan seperti waktu, inventaris, shift, serta tutorial. Kode tautan berlaku 10 menit dan dipakai sekali. Klien menyimpan username serta token perangkat di `user://roleplay_cloud.cfg`.
- **`roleplay.player_job_contracts`**: `player_id`, `job_code` (contoh: `bartender`), `job_level`, `job_xp`.
- **`roleplay.player_checkpoints`**: `player_id`, `zone_id` (`starter_hub` | `city_district` | `coffee_shop_district`), `pos_x`, `pos_y`, `pos_z`, `rotation_y`, `updated_at`.

### B. Database `game_db` (Pool Utama `db.js` di Vercel)
Digunakan untuk profil kedai, daftar bisnis, dan keuangan Coffee Shop.
- **`roleplay_cafe.profiles`** menyimpan progres berversi dengan UUID dari `roleplay.players`. **`roleplay_cafe.public_profiles`** memetakan UUID itu ke ID terpisah milik `public.player_biodata` dan `public.biodata`.
- **`public.player_biodata`** mencatat nama avatar, nama usaha, kategori permainan, gender, preset, gaya rambut dan pakaian, warna kulit, level, `cash`, serta reputasi.
- **`biodata`**: `id`, `player_code`, `display_name`, `business_name`, `game_category_id`, `bio`, `level`, `exp`, `cash`, `reputation`, `active_avatar_id`, `skin_tone`, `custom_hair_color`, `custom_shirt_color`, `status`, `created_at`, `updated_at`.
- **`game_categories`**: `id`, `code` (contoh: `coffee_shop`), `name`, `default_business_label`.
- **`avatar_presets`**: `id`, `code`, `name`, `sprite_key`, `sprite_asset_key`.
- **`business_listings`**: `id`, `biodata_id`, `game_category_id`, `business_name`, `tagline`, `district_zone`, `seating_capacity`, `is_open`, `popularity`, `created_at`, `updated_at`.
- **`coffee_shop_profiles`**: `id`, `biodata_id`, `business_listing_id`, `player_exp`, `business_exp`, `gross_revenue`, `total_buyers`, `cups_sold`, `likes_count`, `reputation`, `business_level`, `player_level`, `house_level`, `balance`, `current_mission`, `active_mission_code`, `mission_progress`, `mission_target`, `review_stars`, `rating_count`, `day_count`, `stamina`, `max_stamina`, `updated_at`.

Saat snapshot kedai akun bernama tersimpan, trigger memperbarui ketiga tabel profil dalam transaksi yang sama. `cash` di kedua biodata dan `balance` di profil kedai berasal dari angka rupiah yang sama. Prefix `RPG_` di `biodata.player_code` dicadangkan untuk akun Roleplay.

### C. Database `neondb`
- Database default bawaan Neon. **DILARANG dipakai** untuk menyimpan data Roleplay maupun Coffee Shop.

## 2. Kontrak Endpoint Backend Vercel (`ayubtjan27/backend-coffee_shop_simulator`)
Base URL Production: `https://backend-coffeeshopsimulator.vercel.app`

### Endpoint Roleplay (`roleplay.js` -> DB `roleplay`)
- **Auth wajib:** Header `Authorization: Bearer <64-char-hex-token>` (di-hash SHA-256 ke `token_hash`), `Cache-Control: no-store`.
- `GET /api/roleplay/profile` : Mengambil snapshot profil (`schema_version: 1`, `revision`, `fields`). Mengembalikan `404` (`roleplay_profile_missing`) jika belum pernah sync.
- `PUT /api/roleplay/profile` : Menyimpan snapshot secara atomik.
  - Validasi ketat: `revision` tidak boleh mundur (HTTP `409`), `is_bartender_contract_signed` dan `has_checkpoint` tidak boleh di-downgrade dari `true` ke `false` (HTTP `409`), batas koordinat zona `coffee_shop_district` (`|x| < 80`, `|z| < 80`, `-1 < y < 9`) dan distrik kota (`|x| <= 598`, `|z| <= 598`, `-1 < y < 30`).
  - Jika `ROLEPLAY_DATABASE_URL` belum di-set di Vercel, semua route `/api/roleplay` mengembalikan HTTP `503` (`roleplay_database_not_configured`).

- `GET/POST /api/roleplay/cloud/account` menampilkan atau menautkan username ke Bearer token. Perangkat lain memakai kode dari `POST /api/roleplay/cloud/pairing`.
- `GET/PUT /api/roleplay/cloud/backup` membaca atau menyimpan backup. Perangkat yang baru ditautkan meminta progres terbaru melalui `?latest=1`. Restore menampilkan konfirmasi sebelum mengganti save yang ada.
- `GET/PUT /api/roleplay/profile/coffee-shop` mengambil atau menyimpan progres berdasarkan kontrak dan revisi. Setelah transaksi, profil publik diperbarui melalui pemetaan UUID.

Jalankan `backend/sql/roleplay_coffee_shop.sql` di `game_db` dan `backend/sql/roleplay_cloud.sql` di `roleplay` sebelum deploy backend. Akun layanan di `ROLEPLAY_DATABASE_URL` perlu `SELECT, INSERT, UPDATE` untuk `cloud_accounts` dan `cloud_player_extensions`, serta `SELECT, INSERT` untuk `cloud_devices`. Tes dua fixture PostgreSQL lokal dengan `node --test test/roleplay_cloud.test.js` dan isi `ROLEPLAY_TEST_DATABASE_URL` serta `ROLEPLAY_TEST_GAME_DATABASE_URL` dengan URL fixture.

### Endpoint Coffee Shop (`index.js` -> DB `game_db`)
- **Tanpa auth Google/email** (publik berdasarkan `biodata.id` / `business_listings.id`). **DILARANG** menambahkan form password atau login Google ke UI Cloud.
- `GET /health` : Cek koneksi ke `game_db` (wajib HTTP `200`).
- `GET /api/biodata?category=coffee_shop`, `GET /api/biodata/:id`, `POST /api/biodata`, `PUT /api/biodata/:id`, `DELETE /api/biodata/:id`.
- `GET /api/businesses?category=coffee_shop`, `GET /api/businesses/:id`, `POST /api/businesses`, `PUT /api/businesses/:id`, `DELETE /api/businesses/:id`.
- **Perilaku `cash` vs `balance` di `PUT /api/biodata/:id`:**
  - Di backend `index.js`, jika `body.balance` dikirim, backend meng-update `coffee_shop_profiles.balance` sekaligus menimpa `biodata.cash = Math.round(Number(body.balance))`. Jika hanya `body.cash` dikirim, hanya `biodata.cash` yang berubah.
  - Pastikan pemetaan field uang konsisten agar saldo `coffee_shop_profiles.balance` dan `biodata.cash` tidak saling menimpa secara salah saat bridge aktif.

## 3. Aturan Client Godot & Build Android Roleplay
1. **Asinkron Wajib:** Semua request HTTP di Godot wajib memakai `HTTPRequest` secara asinkron (dilarang memblokir UI thread) dengan fallback aman ke save lokal `user://`.
2. **Identitas Paket Roleplay:**
   - Package Android aktif: **`com.ayubtjan.roleplay`** (output APK: `releases/Roleplay.apk`).
   - Jangan ubah `package/unique_name`, `config/features` (`4.7`, `GL Compatibility`), atau orientasi landscape (`orientation=4`) tanpa instruksi eksplisit.
3. **Keamanan Secret & Signing:**
   - **DILARANG** meng-commit file `.env`, `*.jks`, `*.keystore`, atau mencetak connection string Neon / `ROLEPLAY_DATABASE_URL` / secret signing ke log atau kode.
4. **Perintah Verifikasi & Build Wajib:**
```powershell
.\verify.ps1 -CheckCloud
.\build_android.ps1 -Install
