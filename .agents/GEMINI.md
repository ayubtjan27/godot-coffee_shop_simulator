---
trigger: always_on
---
# Project Overview & Context
- **Project Name**: Roleplay (`mobile_apps/roleplay`) — dengan modul aktif `modules/coffee_shop` (migrasi penuh dari `coffee_shop_simulator`, sumber asli tetap read-only).
- **Description**: Game open-world Roleplay 3D berbasis Godot 4.7 (`4.7.2-stable`) dan GDScript untuk target Android (build APK + Android Emulator) dan Windows desktop, dengan sinkronisasi cloud asinkron ke backend REST API & Neon Production.
- **Primary Tech Stack**:
  - **Engine & Language**: Godot 4.7 (`4.7.2-stable`), typed GDScript, Renderer `gl_compatibility` (desktop & mobile), `config_version=5`.
  - **UI & Input**: Godot Control Nodes, Menu Utama 3D interaktif, custom `VirtualJoystick`, orientasi Android landscape (`orientation=4`), viewport `1600x900` (`canvas_items`, `expand`).
  - **Architecture & State**: Sistem global (Menu Utama, navigasi, avatar terpusat, kamera FPP/SPP/TPP, world/zone manager, save snapshot `user://`) berada di root `roleplay`. Modul Coffee Shop terisolasi di `modules/coffee_shop` dengan pola event-driven `signal` dan sinkronisasi asinkron (`HTTPRequest`).
  - **3D Assets & Animation**: Dibuat menggunakan Blender di `games/blender` dan diekspor ke `.glb`. Sumber Blender distrik di `art/world`, GLB runtime di `world/assets`. Standar visual hiper-realistis (GTA VI / PUBG / Monster Hunter Outlanders), anti-Roblox, animasi halus, dan karakter hanya memiliki tepat 2 tangan.
  - **Physics & Layers**: 3D Physics Layers (`Player`, `Customers`, `Walls`, `CeilingRoof`, `Furniture`).
  - **Verification & Build**: Verifikasi per role di `verification/<role>` (khusus kedai kopi: `verification/coffee_shop`), runner utama `verify.ps1`, dan Android APK build melalui `build_android.ps1`.

## Strict Non-Destructive Scope (Fokus `modules/coffee_shop`)
- **Dilarang mengubah kode, scene, UI, resep, dialog, aset 3D, atau sistem lain yang sudah berfungsi dan tidak diminta oleh user.**
- Saat mengerjakan task di `modules/coffee_shop`, batasi perubahan hanya pada file terkait di dalam `modules/coffee_shop` (serta file jembatan/verifikasi yang secara eksplisit disebut).
- Jangan menyentuh sistem root `roleplay` atau modul job lain di luar pembahasan.
- Baseline terverifikasi yang **harus tetap utuh**:
  - Menu Utama 3D interaktif & tombol **Lanjutkan** (cold restart -> kembali ke checkpoint terakhir dengan selisih 0 meter).
  - Kontrak Bartender **Bu Ratna**, status kontrak aktif, pemisahan `Player Level` global dan `Bartender Level`/XP.
  - Gameplay Coffee Shop: antrean pesanan, meracik di stasiun kopi, menyerahkan pesanan, kasir, dan pencatatan penjualan.
  - Sinkronisasi cloud asinkron (tetap jaga pemetaan `cash` tanpa menimpa field `balance` secara tidak sah).

## Backend Vercel & Peta Database Neon (Ringkasan Wajib Ingat)
- **Backend Production (Vercel):** `https://backend-coffeeshopsimulator.vercel.app` (Repo: `ayubtjan27/backend-coffee_shop_simulator`, entry: `index.js` & `roleplay.js`).
- **Neon Project:** `winter-silence-02390110` (Branch: `production`, Owner: `neondb_owner`).
- **Pemisahan Database:**
  - **`roleplay`** (`ROLEPLAY_DATABASE_URL`) → Data global Roleplay lewat `/api/roleplay/profile` (schema `roleplay`: tabel `players`, `player_job_contracts`, `player_checkpoints`).
  - **`game_db`** (`db.js` / pool utama) → Data modul Coffee Shop lewat `/health`, `/api/biodata`, `/api/businesses` (tabel: `biodata`, `game_categories`, `avatar_presets`, `business_listings`, `coffee_shop_profiles`).
  - **`neondb`** → Database bawaan Neon (**jangan dipakai** untuk data game).
- Detail kolom, auth token, dan aturan payload lengkap ada di `.agents/skills/android-export-and-cloud-sync/SKILL.md`.

## Coding & Style Conventions
- **Naming**: `snake_case` untuk nama file, fungsi, variabel, parameter, dan `signal`; `PascalCase` untuk `class_name` dan node; `UPPER_SNAKE_CASE` untuk konstanta dan enum key.
- **Typed GDScript**: Selalu tulis tipe data eksplisit pada variabel, parameter, dan return fungsi agar error langsung terdeteksi saat headless check.
- **Signals & Lifecycle**: Hubungkan `signal` di `_ready()`, hindari polling berat di `_process()`.
- **UID & Lisensi**: Jangan hapus file `.uid` maupun berkas lisensi aset (`LICENSE-*.txt`).
- **3D & Physics**: Pertahankan Physics Layers (`Player`, `Customers`, `Walls`, `CeilingRoof`, `Furniture`), collision sederhana yang akurat, dan budget render mobile. Jangan menghapus fallback prosedural yang masih digunakan oleh modul existing kecuali diminta.

## Build, Verification & Emulator Commands (WAJIB TIAP SELESAI TASK)
- **Godot Console (Windows)**: `C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe`
- **Blender Executable**: Gunakan instalasi Blender di `games/blender`.
- **Package Android**: `com.ayubtjan.roleplay` (output APK: `releases/Roleplay.apk`).
- **Verifikasi Suite & Role**:
  - Jalankan `.\verify.ps1` dari root `mobile_apps\roleplay` (otomatis menjalankan semua test di `verification/coffee_shop/` dan `verification/test_roleplay.gd`).
  - Tambahkan `-CheckCloud` (`.\verify.ps1 -CheckCloud`) setiap kali menyentuh sinkronisasi API/cloud.
- **Build APK & Run Android Emulator (Wajib di Akhir Setiap Pekerjaan)**:
  - Jalankan `.\build_android.ps1 -Install` dari root `mobile_apps\roleplay` untuk build `releases/Roleplay.apk`, install ke Android Emulator aktif, dan meluncurkan `com.ayubtjan.roleplay` secara otomatis.
  - Periksa log runtime setelah peluncuran untuk memastikan tidak ada crash atau regresi.

## Hard Guardrails (Dilarang Keras)
1. **DILARANG** mengubah, memindahkan, atau menghapus apa pun di `C:\Data\Project\Game\mobile_apps\coffee_shop_simulator`.
2. **DILARANG** membuat folder `docker`, `backend`, `flutter`, `ver2`, `tools`, atau `database` di dalam `roleplay`.
3. **DILARANG** mengubah atau meng-commit kredensial, keystore (`*.jks`, `*.keystore`), atau secret signing.
4. **DILARANG** membuat aset bergaya Roblox atau merender karakter dengan lebih dari 2 tangan / tangan ganda saat transisi kamera atau interaksi.
5. **DILARANG** memanggil network API secara sinkron/memblokir UI thread; wajib asinkron via `HTTPRequest`.
6. **DILARANG** melakukan `git commit`, checkout branch baru, atau `git push` otomatis tanpa instruksi eksplisit dari user.
7. **DILARANG** melaporkan selesai sebelum APK selesai di-build dan berhasil dijalankan di Android Emulator.

