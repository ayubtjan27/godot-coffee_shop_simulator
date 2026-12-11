---
trigger: always_on
---
# Project Overview & Context
- **Project Name**: Coffee Shop Simulator (`godot-coffee_shop_simulator`)
- **Description**: Game simulasi kedai kopi 3D berbasis Godot 4.7 dan GDScript (migrasi dari prototype Flutter/Flame lama di `legacy_flutter/`), dengan target platform Android (`com.example.coffee_shop_simulator`) dan desktop Windows, dilengkapi sinkronisasi profil opsional ke backend REST API (`https://backend-coffeeshopsimulator.vercel.app/api`).
- **Primary Tech Stack**:
  - **Engine & Language**: Godot 4.7 (`4.7.2-stable`), GDScript, Renderer `gl_compatibility` (desktop & mobile), `config_version=5`.
  - **UI & Input**: Godot Control Nodes (`ui/start_screen.tscn`, `ui/hud.tscn`), custom `VirtualJoystick` (`scripts/virtual_joystick.gd`), orientasi Android landscape (`orientation=4`), viewport `1600x900` (`canvas_items`, `expand`).
  - **Architecture & State**: Autoload Singleton `GameManager` (`res://scripts/game_manager.gd`) dengan pola event-driven `signal` (`state_changed`, `order_changed`, `feedback_changed`, dll.), serta modul pendukung di `scripts/` (`pos_2026_system.gd`, `postgres_data_bridge.gd`).
  - **3D Assets & Animation**: Model karakter Quaternius Animated Men/Women berlisensi CC0 (`.fbx` & `.glb`) di `assets/models/characters/`, plus aset furnitur & peralatan espresso opsional via Blender (`tools/blender_scripts/`) dengan fallback geometri prosedural di GDScript.
  - **Physics & Layers**: 3D Physics Layers (`Player`, `Customers`, `Walls`, `CeilingRoof`, `Furniture`).
  - **Testing & Automation**: Headless GDScript test scripts di `tools/test_*.gd` via `tools/run_all_tests.ps1`, serta Android APK build via `tools/build_apk.sh` dan `.github/workflows/godot-android.yml`.

## Architecture & Folder Structure
- `project.godot` & `export_presets.cfg` : Konfigurasi utama Godot, autoload `GameManager`, physics layers, dan preset export Android (`com.example.coffee_shop_simulator`).
- `scripts/` : Seluruh logika gameplay & UI dalam GDScript:
  - `game_manager.gd` : Autoload pusat untuk state toko, resep, antrean pesanan, stok, keuangan, cuaca/waktu, misi, POS, dan sinkronisasi API.
  - `main_cafe.gd`, `cafe_environment.gd`, `exterior_complex.gd` : Inisialisasi scene utama, interior kafe 2 lantai prosedural, serta area eksterior.
  - `barista.gd`, `customer_ai.gd`, `store_manager_npc.gd`, `character_visual.gd`, `customer_dialogue_bank.gd` : Kontrol karakter barista (TPP/FPP, duduk, interaksi stasiun), AI pelanggan, NPC manajer, dan visual/animasi 3D.
  - `hud.gd`, `start_screen.gd`, `virtual_joystick.gd` : Kontrol UI, layar pembuka, menu Cloud, peta, dan joystick sentuh.
  - `pos_2026_system.gd`, `postgres_data_bridge.gd` : Sistem POS dan bridge sinkronisasi data ke backend API.
- `scenes/` : Scene 3D (`scenes/main_cafe.tscn`, `scenes/characters/barista.tscn`, `scenes/characters/customer.tscn`).
- `ui/` : Scene UI (`ui/start_screen.tscn` sebagai main scene, `ui/hud.tscn`).
- `assets/` : Aset branding (`assets/branding/`), model karakter & furnitur (`assets/models/`), tekstur (`assets/textures/`), dan dokumentasi animasi (`assets/animations/`). Catatan: `assets/models/*.glb` dan `*.blend` hasil generate di-ignore Git.
- `tools/` : Script verifikasi headless (`tools/test_*.gd`, `tools/run_all_tests.ps1`), generator aset Blender (`tools/blender_scripts/`), serta script setup & build APK (`tools/setup_godot_android.sh`, `tools/build_apk.sh`).
- `legacy_flutter/` : Arsip source Flutter/Flame lama (di-ignore Git, hanya referensi, **bukan** bagian dari build APK Godot).

## Coding & Style Conventions
- **Naming & File Organization**:
  - Nama file script, scene, dan resource wajib `snake_case` (contoh: `game_manager.gd`, `main_cafe.tscn`, `virtual_joystick.gd`).
  - Gunakan `PascalCase` untuk `class_name` atau referensi tipe/node, `snake_case` untuk fungsi, variabel, `signal`, dan parameter, serta `UPPER_SNAKE_CASE` untuk konstanta (`const`) dan key enum.
  - Selalu gunakan **typed GDScript** (`var speed: float = 4.0`, `func get_order() -> Dictionary:`) agar error tipe tertangkap saat import/verifikasi headless.
  - Pertahankan file `.uid` yang di-generate Godot (`.gd.uid`, `.tscn.uid`); jangan dihapus manual jika masih direferensikan.
- **State, Signals & Node Lifecycle**:
  - State global, antrean pesanan, ekonomi, dan sinkronisasi API terpusat di autoload `GameManager` (`scripts/game_manager.gd`).
  - Komunikasi dari `GameManager` ke UI (`hud.gd`, `start_screen.gd`) atau entity (`barista.gd`, `customer_ai.gd`) wajib memakai `signal` yang dihubungkan di `_ready()`; hindari polling berat di `_process()` bila cukup dengan event/signal.
  - Pastikan interaksi stasiun (kasir, espresso, steamer susu, sirup, gula, es, mixing, pickup) dan kursi tetap konsisten dengan `STATION_POSITIONS`, `STATION_ROLES`, dan `ZONE_DESTINATIONS` di `GameManager`.
- **3D Assets, Physics & UI**:
  - Aset model Blender di `assets/models/` bersifat opsional: kode environment/furniture wajib mempertahankan **geometri prosedural sebagai fallback** bila file `.glb` tidak tersedia.
  - Patuhi 3D Physics Layers di `project.godot`: Layer 1 `Player`, Layer 2 `Customers`, Layer 3 `Walls`, Layer 4 `CeilingRoof`, Layer 5 `Furniture`.
  - UI Android (`hud.tscn`, `start_screen.tscn`) harus ramah layar sentuh landscape (target sentuh besar, kontras tinggi, dan responsif terhadap viewport `1600x900` mode `canvas_items`/`expand`).
- **Backend & Cloud Profile**:
  - Endpoint Cloud (`GET /api/biodata`, `GET /api/businesses`, `POST /api/biodata`, `PUT /api/biodata/{id}`) belum memiliki autentikasi Google/email; petakan uang ke `cash` dan jangan menimpa field `balance`.
- **On-Demand Project Docs**:
  - Baca `README.md` sebelum mengubah alur build, emulator, test, atau Cloud API.
  - Baca `assets/models/README.md`, `assets/animations/README.md`, dan `assets/textures/README.md` sebelum mengubah aset 3D, animasi, atau tekstur.

## Build, Godot & Verification Commands
- **Godot Executable (Windows)**:
  - Gunakan Godot Console 4.7 di `C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe` (atau jalankan `tools/run_all_tests.ps1` yang otomatis mendeteksi executable lokal).
- **Headless Import & Test Suite (PowerShell)**:
  - Jalankan seluruh suite verifikasi setelah mengubah script atau scene:
    ```powershell
    .\tools\run_all_tests.ps1
    ```
  - Jalankan test spesifik secara headless:
    ```powershell
    & "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/test_character_models.gd
    & "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/test_pickup_flow.gd
    & "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/test_hud_layout.gd
    & "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/test_customer_queue.gd
    ```
  - Test headless lain di `tools/`: `test_start_screen.gd`, `test_barista_movement.gd`, `test_barista_navigation.gd`, `test_comprehensive_upgrade.gd`, `test_cloud_api.gd`, `test_world_zones.gd`.
  - Jika perintah terminal membutuhkan akses ke `C:\Data\Project\Game\godot` atau `%LOCALAPPDATA%\CoffeeShopSimulator` di luar workspace, jalankan dengan `BypassSandbox: true`.
- **Blender Assets (Opsional)**:
  ```powershell
  blender --background --python tools/blender_scripts/build_cafe_furniture.py
  blender --background --python tools/blender_scripts/build_furniture.py
  ```
- **Android Build (Linux / CI)**:
  - Build APK menggunakan `tools/build_apk.sh` (output: `releases/downloads/CoffeeShopSimulator.apk`).

## Git, Branching & Commit Conventions
- **Branching**: Gunakan huruf kecil dengan pemisah dash (`-`), contoh: `feature/<nama-fitur>` atau `fix/<deskripsi-singkat>`.
- **Commit Message**: Ringkas dan jelas menggambarkan perubahan (contoh: `<type>(<scope>): <deskripsi>` atau deskripsi singkat yang informatif).

## Hard Guardrails (Dilarang Keras)
1. **DILARANG** mengubah atau meng-commit kredensial, keystore release/debug, atau secret signing (`*.jks`, `*.keystore`, variabel `RELEASE_KEYSTORE_*`).
2. **DILARANG** menghapus atau memodifikasi arsip `legacy_flutter/` atau menjadikannya bagian dari build APK Godot.
3. **DILARANG** menghapus fallback geometri prosedural di `cafe_environment.gd` / `exterior_complex.gd` — game harus tetap berjalan normal tanpa file `.glb` hasil generate Blender.
4. **DILARANG** mengubah `package/unique_name` (`com.example.coffee_shop_simulator`), `config/features` (`4.7`, `GL Compatibility`), atau autoload `GameManager` di `project.godot` / `export_presets.cfg` tanpa instruksi eksplisit.
5. **DILARANG** menambahkan form password/token Google ke menu Cloud atau menimpa field `balance` backend (backend saat ini hanya memakai `cash` dan profil publik tanpa auth).
6. **DILARANG** menghapus file `.uid` atau berkas lisensi aset (`assets/models/characters/LICENSE-*.txt`) tanpa instruksi eksplisit.
7. **DILARANG** melakukan `git commit`, checkout branch baru, atau `git push` secara otomatis tanpa instruksi eksplisit.
8. **DILARANG** memanggil network API secara sinkron/memblokir UI thread; gunakan pola asinkron (`HTTPRequest`) melalui `GameManager` / `postgres_data_bridge.gd`.
