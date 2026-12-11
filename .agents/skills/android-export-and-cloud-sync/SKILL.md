---
name: android-export-and-cloud-sync
description: >-
  Work on Android APK build configuration, GitHub Actions export workflow, or Cloud
  profile API synchronization. Use when editing export_presets.cfg, build scripts,
  start_screen.gd Cloud menu, or GameManager/PostgresDataBridge API calls.
---

# Android Export & Cloud Sync

Gunakan skill ini saat mengubah alur build APK Android, workflow CI, atau integrasi backend Cloud REST API (`https://backend-coffeeshopsimulator.vercel.app/api`).

## Aturan Cloud Profile & Backend API

1. **Pola Asinkron Wajib**:
   - Seluruh pemanggilan HTTP harus asinkron memakai `HTTPRequest` di `scripts/game_manager.gd` / `scripts/postgres_data_bridge.gd` — **dilarang** memblokir UI thread.
2. **Batasan Profil Publik (Tanpa Auth)**:
   - Endpoint saat ini (`GET /api/biodata?category=coffee_shop`, `GET /api/businesses`, `GET /api/biodata/{id}`, `POST /api/biodata`, `POST /api/businesses`, `PUT /api/biodata/{id}`) belum memiliki autentikasi Google/email.
   - **DILARANG** menambahkan input password atau token Google ke form Cloud di `scripts/start_screen.gd`.
3. **Pemetaan Field Keuangan**:
   - Petakan uang game ke field `cash`. **DILARANG** menimpa field `balance` milik backend.

## Aturan Build & Export Android

1. **Identitas & Konfigurasi Tetap**:
   - Jangan mengubah `package/unique_name` (`com.example.coffee_shop_simulator`), `config/features` (`4.7`, `GL Compatibility`), atau orientasi landscape (`orientation=4`) tanpa instruksi eksplisit.
   - Pertahankan pengecualian `legacy_flutter/` di `.gitignore` dan `.github/workflows/godot-android.yml`.
2. **Keamanan Signing & Kredensial**:
   - **DILARANG** meng-commit file `*.jks`, `*.keystore`, atau mencetak secret `RELEASE_KEYSTORE_*` / `GODOT_ANDROID_RELEASE_*` ke log.
   - Build Linux/CI dijalankan via `build_android.ps1` dan `build_android.ps1` (output: `releases/Roleplay.apk`).

## Validasi

```powershell
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://verification/coffee_shop/test_start_screen.gd
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://verification/coffee_shop/test_cloud_api.gd
```
