# Coffee Shop Simulator — Godot 3D

Game simulasi kedai kopi 3D berbasis **Godot 4.7 (`GL Compatibility`) dan GDScript** dengan target platform Android (`com.example.coffee_shop_simulator`) dan desktop Windows.  
Repositori GitHub: [ayubtjan27/godot-coffee_shop_simulator](https://github.com/ayubtjan27/godot-coffee_shop_simulator).

> Source Flutter/Flame lama diarsipkan di [`legacy_flutter/`](legacy_flutter/) sebagai referensi saja dan **tidak** menjadi bagian dari build APK Godot.

## Fitur Utama Saat Ini

- **Layar Pembuka, Shop & Profil Cloud (`start_screen.gd`)**
  - Intro beranimasi memakai logo Ayub Tjan Corporation transparan sambil memuat `main_cafe.tscn` secara asinkron di latar belakang.
  - Menu utama: **Lanjutkan Main**, **Shop** (pembelian stok bahan), **Cloud** (pilih profil biodata yang ada atau buat profil & listing coffee shop baru), dan **Keluar**.
  - Profil Cloud terhubung ke REST API (`https://backend-coffeeshopsimulator.vercel.app/api`) tanpa autentikasi akun (belum ada login Google/email; profil ditandai belum terikat akun).
- **Lingkungan Kafe 2 Lantai & Kompleks Eksterior (`cafe_environment.gd`, `exterior_complex.gd`)**
  - **Lantai Dasar & Mezzanine**: kasir, rak gelas/cup, mesin espresso, dispenser sirup, stasiun gula, steamer susu, stasiun es, meja finishing/mixing, meja pickup, kursi pelanggan/lounge mezzanine, serta tangga dua flight dengan permukaan collision miring.
  - **Eksterior & Zona Tambahan (`ExteriorComplexBuilder`)**: Akademi Kopi (dengan modal racik 5 langkah), Bar Mandiri (*Self-Service*), patio/pergola, taman dengan bangku, gerbang, jalan sisi timur, area parkir dengan mobil low-poly, dan NPC Manajer Toko (`StoreManagerNPC`).
  - **Siklus Waktu & Cuaca**: jam kedai bergerak 1 jam game per menit nyata dengan perubahan cuaca cerah, berawan, atau hujan serta pencahayaan hangat.
- **Kontrol Barista, Kamera TPP/FPP & Animasi 3D (`barista.gd`, `character_visual.gd`)**
  - Mode kamera **TPP (Third-Person)** dan **FPP (First-Person)** lengkap dengan tampilan tangan & peralatan barista di FPP, kamera orbit, *pinch-to-zoom*, dan auto-zoom saat terhalang dinding/langit-langit/furnitur.
  - Pergerakan via **Virtual Joystick** sentuh, keyboard (`WASD`/panah + sprint), auto-navigasi ke stasiun/zona, serta interaksi duduk/berdiri di kursi.
  - Avatar barista dan pelanggan memakai model manusia 3D Quaternius Animated Men/Women berlisensi CC0 ([`assets/models/characters/`](assets/models/characters/)) dengan animasi *idle* dan jalan, seragam hijau & apron untuk barista, serta visual gelas racikan yang dipegang.
- **Pelanggan Prosedural & Alur Pesanan (`customer_ai.gd`, `customer_dialogue_bank.gd`)**
  - Pelanggan pria/wanita datang otomatis saat toko buka, membawa balon pesanan dan tiket antrean, serta mendukung dialog pelanggan.
  - Tiga resep utama dengan variasi shot, sirup, suhu susu, gula, es, dan penyajian (dine-in atau take-away) yang memengaruhi rating 1–3 bintang.
  - Penyerahan pesanan dilakukan di meja pickup (pelanggan menunggu beberapa detik dan dapat dipanggil ulang); pelanggan dine-in dapat menempati kursi kosong sebelum pergi.
- **HUD Android Landscape & Sistem Smartphone (`hud.gd`, `pos_2026_system.gd`, `postgres_data_bridge.gd`)**
  - Viewport `1600x900` (`canvas_items`/`expand`) dengan orientasi Android dipaksa landscape (`orientation=4`), target sentuh besar, kontras tinggi, daftar antrean yang dapat dilipat, panel racikan & pickup, quick dock, dan menu pengaturan.
  - **HP / Smartphone In-Game** berisi aplikasi:
    - **Peta Multi-Lantai**: tampilan lantai dasar, mezzanine, dan outdoor dengan teleport cepat ke stasiun atau area.
    - **POS 2026 (`Pos2026System`)**: pencatatan transaksi, status *brewing* hingga *pickup*, dan tampilan struk.
    - **Misi Harian (`PostgresDataBridge`)**, **Stok Bahan & Restock**, **Harga Menu**, **Pesan Pelanggan**, **Kalender & Cuaca**, serta **Laporan Keuangan**.

> Catatan: Fitur Flutter lama seperti peta ruko luar, mart, jembatan pemancingan, etalase, fishing, dan menebang pohon **belum dimigrasikan** ke versi Godot.

## Struktur Proyek

```text
.
├── project.godot              # Konfigurasi utama Godot 4.7, autoload GameManager, physics layers
├── export_presets.cfg         # Preset export Android (com.example.coffee_shop_simulator)
├── GEMINI.md                  # Aturan proyek & panduan kerja untuk Antigravity
├── assets/
│   ├── branding/              # Logo & ikon aplikasi Ayub Tjan Corporation
│   ├── models/                # Model karakter CC0 (characters/) & aset Blender opsional
│   ├── animations/            # Dokumentasi animasi karakter
│   └── textures/              # Dokumentasi & aset tekstur
├── scenes/
│   ├── main_cafe.tscn         # Scene utama 3D kedai kopi
│   └── characters/            # Scene barista.tscn & customer.tscn
├── ui/
│   ├── start_screen.tscn      # Main scene (layar pembuka, shop, cloud)
│   └── hud.tscn               # HUD gameplay & overlay smartphone/pengaturan
├── scripts/
│   ├── game_manager.gd        # Autoload singleton pusat state, resep, antrean, ekonomi, API
│   ├── main_cafe.gd           # Inisialisasi scene utama & siklus waktu/cuaca
│   ├── cafe_environment.gd    # Interior kafe 2 lantai prosedural + fallback Blender GLB
│   ├── exterior_complex.gd    # Area akademi, self-service, patio, taman, parkir
│   ├── barista.gd             # Kontrol barista, kamera TPP/FPP, duduk, held cup
│   ├── customer_ai.gd         # AI pelanggan, antrean, tempat duduk, pickup
│   ├── store_manager_npc.gd   # NPC manajer toko
│   ├── character_visual.gd    # Loader model karakter 3D, seragam, & animasi
│   ├── customer_dialogue_bank.gd
│   ├── hud.gd                 # HUD, peta, modal racikan, overlay smartphone & settings
│   ├── start_screen.gd        # Start screen, shop, dan menu Cloud
│   ├── virtual_joystick.gd    # Joystick sentuh untuk Android
│   ├── pos_2026_system.gd     # Sistem POS & struk transaksi
│   └── postgres_data_bridge.gd# Misi harian & bridge data backend
├── tools/
│   ├── run_all_tests.ps1      # Runner import headless & seluruh test suite Windows
│   ├── test_*.gd              # Unit & integration test headless GDScript
│   ├── blender_scripts/       # Generator furnitur & peralatan espresso opsional
│   ├── setup_godot_android.sh # Setup Godot & Android SDK di Linux
│   └── build_apk.sh           # Build APK Android di Linux / CI
└── legacy_flutter/            # Arsip source Flutter/Flame lama (di-ignore Git)
```

## Verifikasi & Pengujian Headless (Windows)

Gunakan **Godot 4.7 Console** (`C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe`) dari root repositori:

```powershell
# Jalankan import + seluruh test suite utama
.\tools\run_all_tests.ps1
```

Suite di `tools/run_all_tests.ps1` mencakup:
- `res://tools/test_start_screen.gd`
- `res://tools/test_character_models.gd`
- `res://tools/test_barista_movement.gd`
- `res://tools/test_pickup_flow.gd`
- `res://tools/test_customer_queue.gd`
- `res://tools/test_barista_navigation.gd`
- `res://tools/test_hud_layout.gd`
- `res://tools/test_comprehensive_upgrade.gd`

Menjalankan test spesifik secara langsung:

```powershell
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/test_character_models.gd
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/test_pickup_flow.gd
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/test_hud_layout.gd
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/test_customer_queue.gd
```

Test tambahan yang juga tersedia di `tools/`: `test_cloud_api.gd` dan `test_world_zones.gd`.

## Aset Blender (Opsional)

Blender dan Python **bukan** prasyarat build APK. Jika ingin menghasilkan ulang model furnitur kafe dan `assets/models/espresso_equipment.glb` (di-ignore Git; scene tetap memakai geometri prosedural sebagai fallback bila tidak ada):

```powershell
blender --background --python tools/blender_scripts/build_cafe_furniture.py
blender --background --python tools/blender_scripts/build_furniture.py
```

## Build APK & Setup Linux / CI

### Persiapan di Linux

```bash
sudo apt update
sudo apt install -y openjdk-17-jdk unzip wget curl xvfb blender
chmod +x tools/setup_godot_android.sh tools/build_apk.sh
tools/setup_godot_android.sh
```

> Catatan: `tools/setup_godot_android.sh` dan `tools/build_apk.sh` saat ini memasang/memverifikasi Godot `4.3` beserta export templates, Android platform 34, build-tools `34.0.0`, CMake `3.10.2.4988404`, dan NDK `23.2.8568313`. Package ID tetap `com.example.coffee_shop_simulator`.

### Build APK

```bash
tools/build_apk.sh
```

Output APK berada di `releases/downloads/CoffeeShopSimulator.apk`.
- Tanpa konfigurasi signing release, output berupa APK debug (jika perangkat Android terhubung, dipasang via `adb install -r` kecuali `INSTALL_APK=0`).
- Untuk release signing lokal, atur variabel lingkungan `GODOT_ANDROID_RELEASE_KEYSTORE`, `GODOT_ANDROID_RELEASE_ALIAS`, `GODOT_ANDROID_RELEASE_KEY_PASSWORD`, dan `GODOT_ANDROID_RELEASE_STORE_PASSWORD`.
- Gunakan `BUILD_BLENDER_ASSETS=0` untuk melewati generator Blender.
- Di GitHub Actions (`.github/workflows/godot-android.yml`), build berjalan otomatis pada push/PR (kecuali perubahan hanya di `legacy_flutter/**`), dan push ke `main` menerbitkan GitHub Release bila secret `RELEASE_KEYSTORE_BASE64`, `RELEASE_KEY_ALIAS`, `RELEASE_KEY_PASSWORD`, dan `RELEASE_STORE_PASSWORD` tersedia.

### Jalankan di Android Emulator (Windows)

Jika menggunakan runner eksternal di `C:\Data\Project\Game` (dengan Android Studio AVD, misalnya `Medium_Phone_API_37.0`):

```powershell
.\run-coffee-game.ps1 -SetupAll
.\run-coffee-game.ps1
```

Opsi umum: `-NoInstall`, `-SkipBuild`, `-OpenEditor`, `-AvdName "Nama_AVD"`, `-GodotPath "C:\Data\Project\Game\godot"`, `-SdkRoot "C:\Data\Project\Game\Android\Sdk"`.

## Sinkronisasi Profil & Backend API

Menu **Cloud** memakai base URL `https://backend-coffeeshopsimulator.vercel.app/api`:
- `GET /api/biodata?category=coffee_shop` & `GET /api/businesses` untuk daftar profil.
- `GET /api/biodata/{id}` untuk memuat profil terpilih dan menyimpannya ke cache lokal.
- `POST /api/biodata` & `POST /api/businesses` untuk membuat profil dan listing baru.
- `PUT /api/biodata/{id}` untuk sinkronisasi progres (`cash`, reputasi, penjualan, stamina, level, hari, dan status toko). Nilai uang dipetakan ke `cash` tanpa menimpa field `balance`.

Untuk pengujian lokal langsung memakai ID profil tertentu:

```powershell
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --path . -- --player-id=1
```

Tanpa `--player-id` atau profil Cloud aktif, game berjalan secara lokal.
