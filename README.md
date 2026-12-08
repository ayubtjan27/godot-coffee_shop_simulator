# Coffee Shop Simulator — Godot 3D

Proyek utama sekarang menggunakan **Godot 4.7 dan GDScript**. Repo GitHub
tujuan untuk versi Godot adalah
[ayubtjan27/godot-coffee_shop_simulator](https://github.com/ayubtjan27/godot-coffee_shop_simulator).
Source Flutter/Flame sebelumnya dipindahkan ke
[`legacy_flutter/`](legacy_flutter/) sebagai arsip referensi dan tidak
digunakan untuk APK Godot.

## Fitur prototipe

- Layar pembuka beranimasi memakai logo Ayub Tjan Corporation transparan dengan
  ruang aman di sekeliling mark agar tidak tertutup atau terpotong, lalu memuat
  scene kedai sebelum menampilkan menu Lanjutkan Main, Shop, Cloud, dan Keluar.
  Menu Cloud dapat memilih profil biodata yang ada atau membuat biodata dan
  listing coffee shop baru; profil aktif disimpan untuk pemuatan lokal berikutnya.
- Profil Cloud saat ini belum menggunakan autentikasi. Backend yang tersedia
  belum menyediakan endpoint Google/email login maupun pengaitan akun ke
  biodata, sehingga layar Cloud menandai profil sebagai belum terikat akun.
- Orientasi Android dipaksa landscape saat aplikasi mulai. HUD menampilkan
  profil toko, level, hari, saldo, dan pengaturan di bagian atas; antrean tugas
  yang dapat dilipat di kiri; panel racikan, pickup, dan peta di sisi kanan;
  serta ikon telepon dan joystick di kiri bawah.
- Pergerakan barista bebas di dalam kafe. Interaksi pesanan, espresso, susu,
  sirup/mixing, dan pickup tersedia saat avatar mendekati stasiun terkait.
- Minuman dine-in/take-away diserahkan di meja pickup. Pelanggan berjalan ke
  meja tersebut, menunggu 3–9 detik, dan dapat dipanggil ulang; transaksi
  diselesaikan saat pelanggan mengambil minumannya.
- Interior kafe 3D prosedural: kasir, mesin espresso, steamer susu, syrup,
  pickup counter, tempat duduk, pencahayaan hangat, dan batas tabrakan.
- Kedai dua lantai dengan tangga dua flight dan landing ringkas di dalam bangunan,
  permukaan collision tangga berbentuk bidang agar tepi flight tidak menjadi
  dinding penghalang, serta rute otomatis menuju mezzanine yang mengikuti posisi
  tangga aktual,
  lounge mezzanine, patio/pergola parsial, taman, serta jalan sisi timur.
  Tangga memiliki permukaan collision miring agar barista tetap menapak saat
  berpindah flight; furnitur dan struktur utama menghalangi karakter.
- Barista dapat duduk/berdiri di kursi. Pelanggan dine-in mengambil kursi kosong,
  menunggu sebentar, lalu meninggalkan kursi; jam kedai bergerak satu jam game
  per menit nyata dan cuaca berganti cerah, berawan, atau hujan.
- Peta dibuka dari aplikasi Peta di HP, dapat diperluas memenuhi layar, memiliki
  tampilan terpisah untuk lantai dasar, mezzanine, dan outdoor, serta mendukung
  teleport ke area atau stasiun yang dipilih.
- Avatar barista orang ketiga dengan joystick sentuh, kontrol keyboard, kamera
  orbit, dan pinch-to-zoom.
- Pelanggan prosedural dengan balon pesanan, tiket yang dibuat sejak masuk
  antrean, navigasi, dan kedatangan otomatis saat toko buka. Pilih tiket di
  daftar antrean untuk melihat ringkasan pesanannya.
- Tiga resep dengan opsi shot, syrup, suhu susu, gula, es, dan cara penyajian.
  Kesalahan racikan memengaruhi rating 1–3 bintang.
- Stok bahan, restock berbayar, transaksi, reputasi, dan sinkronisasi opsional
  ke API Express yang sudah ada.
- Avatar barista dan pelanggan memakai model manusia 3D dengan skeleton serta
  animasi idle/jalan. Barista memakai seragam hijau generik dan apron; pelanggan
  dipilih dari variasi model pria/wanita.
- Model PBR stasiun espresso opsional yang dapat dibuat dengan Blender; ada
  geometri prosedural sebagai fallback.
- HUD Android memakai ikon bahan dan aksi, target sentuh yang lebih besar,
  panel kontras tinggi, serta teks yang diperbesar untuk layar ponsel. Kamera
  otomatis mendekat saat terhalang dinding/langit-langit/furnitur; marker kursi
  menyelaraskan posisi duduk barista dan pelanggan.

Aset karakter berasal dari paket Quaternius Animated Men/Women berlisensi CC0;
berkas lisensi disertakan bersama model di
[`assets/models/characters/`](assets/models/characters/). Modelnya bergaya
low-poly/stylized, bukan manusia fotorealistis. Avatar dan pelanggan memakai
animasi idle dan jalan yang tersedia pada model. Peta ruko luar, mart, jembatan
ke pemancingan, etalase, serta gameplay fishing dan menebang pohon Flutter lama
**belum dimigrasikan**. Jadi gameplay Godot saat ini belum sama dengan Flutter
lama.

Validasi pemuatan model, seragam, dan animasinya dapat dijalankan dengan:

```powershell
Set-Location C:\Data\Project\Game\mobile_apps\coffee_shop_simulator
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/test_character_models.gd
```

## Persiapan build di Linux

Jalankan di server Linux, bukan PowerShell/Windows. Script memasang Godot 4.3
dan export templates, memakai Android SDK yang tersedia, serta membuat debug
keystore Android bila belum ada.

```bash
sudo apt update
sudo apt install -y openjdk-17-jdk unzip wget curl xvfb blender
chmod +x tools/setup_godot_android.sh tools/build_apk.sh
tools/setup_godot_android.sh
```

Komponen SDK: Android platform 34, build-tools 34.0.0, CMake 3.10.2.4988404,
dan NDK 23.2.8568313. Terima lisensi Android SDK sebelum build. Package ID
tetap `com.example.coffee_shop_simulator`; APK hanya dapat memperbarui aplikasi
yang terpasang bila package ID dan sertifikat signing sama. APK debug perlu
dihapus sebelum memasang APK release bertanda tangan berbeda.

## Jalankan di Android Emulator (Windows)

Pastikan Android Studio menyediakan SDK, Android Emulator, dan AVD
`Medium_Phone_API_37.0`. Jalankan dari PowerShell di folder
`C:\Data\Project\Game`:

```powershell
.\run-coffee-game.ps1 -SetupAll
.\run-coffee-game.ps1
```

Runner menggunakan proyek Godot di
`C:\Data\Project\Game\mobile_apps\coffee_shop_simulator`, Godot 4.7 yang ada di
`C:\Data\Project\Game\godot`, dan Android SDK di
`C:\Data\Project\Game\Android\Sdk`. `-SetupAll` memakai Godot lokal jika ada,
memasang export templates yang cocok dengan versinya, menyiapkan JDK 17+,
dan memasang komponen SDK Android yang diperlukan ke lokasi SDK tersebut.
Template yang diunduh diverifikasi sebagai arsip ZIP dan kelengkapannya
diperiksa sebelum dipasang. Runner membangun APK debug ke
`releases\downloads\CoffeeShopSimulator.apk`, menjalankan emulator,
memasang APK, dan membuka game.
Runner menunggu emulator sampai delapan menit secara default, memeriksa status
ADB dan proses emulator, serta menyertakan petunjuk diagnostik bila boot gagal.

Jika lebih suka menginstal satu bagian pada satu waktu, gunakan
`-SetupGodot -SetupOnly`, `-SetupJava -SetupOnly`, atau
`-SetupAndroidSdk -SetupOnly`.

Opsi PowerShell:

```powershell
.\run-coffee-game.ps1 -NoInstall              # Build saja
.\run-coffee-game.ps1 -SkipBuild              # Pasang APK hasil build terakhir
.\run-coffee-game.ps1 -OpenEditor             # Buka Godot Editor
.\run-coffee-game.ps1 -AvdName "Nama_AVD"     # Pilih AVD lain
.\run-coffee-game.ps1 -EmulatorBootTimeoutMinutes 12 # Tambah waktu boot
.\run-coffee-game.ps1 -GodotPath "C:\Data\Project\Game\godot"
.\run-coffee-game.ps1 -SdkRoot "C:\Data\Project\Game\Android\Sdk"
```

Godot yang dipakai script berada di `C:\Data\Project\Game\godot` (atau
`%LOCALAPPDATA%\CoffeeShopSimulator\Godot` jika belum tersedia secara lokal).
Unity tidak dibutuhkan untuk proyek ini. Pipeline
Blender ada di `mobile_apps\coffee_shop_simulator\tools\blender_scripts\`;
Blender dan Python bukan prasyarat build APK. Blender dipakai opsional untuk
menghasilkan furnitur kafe dan model espresso, sedangkan Godot memakai geometri fallback bila
Blender tidak tersedia.

## Build APK (Linux / GitHub Actions)

```bash
tools/build_apk.sh
```

Hasilnya `releases/downloads/CoffeeShopSimulator.apk`. Jika perangkat Android tersambung,
script memasangnya dengan `adb install -r`. Tanpa konfigurasi signing, hasil
build adalah APK debug. Untuk release lokal, atur variabel lingkungan
`GODOT_ANDROID_RELEASE_KEYSTORE`, `GODOT_ANDROID_RELEASE_ALIAS`,
`GODOT_ANDROID_RELEASE_KEY_PASSWORD`, dan
`GODOT_ANDROID_RELEASE_STORE_PASSWORD`. Script menyiapkan keystore sementara
yang kompatibel dengan Godot tanpa mencetak atau meng-commit kredensial.
Keystore JKS mendukung password key/store yang berbeda; PKCS12 memerlukan
password yang sama. Gunakan `INSTALL_APK=0` untuk melewati instalasi atau
`BUILD_BLENDER_ASSETS=0` untuk melewati generator Blender.

Workflow GitHub Actions memakai repository secrets
`RELEASE_KEYSTORE_BASE64`, `RELEASE_KEY_ALIAS`, `RELEASE_KEY_PASSWORD`, dan
`RELEASE_STORE_PASSWORD`, lalu mengunggah APK sebagai workflow artifact.
Secrets harus diatur pada repo Godot yang baru—secrets repo Flutter lama tidak
ikut dipindahkan.
Push yang berhasil ke branch `main` menerbitkan GitHub Release saat keystore
release tersedia. APK versi terbaru dapat diunduh di
[tautan unduhan APK](https://github.com/ayubtjan27/godot-coffee_shop_simulator/releases/latest/download/CoffeeShopSimulator.apk).
Aplikasi Godot saat ini **belum** memeriksa update atau mengunduh APK dari
dalam aplikasi. Android mensyaratkan persetujuan pengguna pada proses
pemasangan APK. `versionCode` memakai waktu Unix UTC saat build agar setiap build baru
memiliki versi lebih tinggi dari build sebelumnya.
versi berikutnya dapat mengganti versi sebelumnya.

## Sinkronisasi profil

Menu **Cloud** memakai endpoint publik `GET /api/biodata?category=coffee_shop`
dan `GET /api/businesses` untuk memuat daftar. Pemilihan profil memuat
`GET /api/biodata/{id}` dan menyimpan ID profil serta cache gameplay di
perangkat. Form **Buat Profil Baru** mengirim `POST /api/biodata`, lalu
memeriksa listing berdasarkan `biodata_id` sebelum membuat `POST /api/businesses`
bila belum ada. Progres gameplay tersinkron melalui `PUT /api/biodata/{id}`.

Profil Cloud belum merupakan login atau akun privat: endpoint autentikasi
Google/email dan relasi identitas-akun belum tersedia pada backend. Jangan
memasukkan password atau token Google ke form profil ini. Untuk memakai profil
tertentu saat pengujian, Godot tetap menerima argumen ID:

```bash
godot --path . -- --player-id=1
```

Godot dan service Flutter memakai base URL Vercel yang sama.
Godot saat ini menyinkronkan subset profil—`cash`, reputasi, penjualan,
stamina, level, hari, dan status toko—bukan seluruh sistem atau fitur gameplay
Flutter. Nilai `cash` dipetakan ke field `cash`; field `balance` terpisah tidak
ditimpa oleh penyimpanan game. Tanpa `--player-id`, game berjalan lokal. Error
jaringan ditampilkan di HUD.

Tes antrean pesanan, alur pickup, dan layout HUD:

```powershell
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/test_pickup_flow.gd
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/test_hud_layout.gd
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/test_customer_queue.gd
```

## Aset Blender

```bash
blender --background --python tools/blender_scripts/build_cafe_furniture.py
blender --background --python tools/blender_scripts/build_furniture.py
```

Pipeline tersebut menghasilkan model kursi/meja kafe dan
`assets/models/espresso_equipment.glb`; file hasil generate diabaikan Git.
Build APK menjalankan kedua generator secara otomatis bila Blender tersedia.
Scene tetap memakai geometri prosedural jika Blender atau GLB tidak tersedia.
Gunakan aset dan animasi yang lisensinya mengizinkan penggunaan di game.

## Arsip Flutter

[`legacy_flutter/`](legacy_flutter/) menyimpan source Flutter/Flame,
platform scaffolding, README, dan struktur build lama untuk referensi. Arsip
tersebut tidak menjadi bagian dari APK Godot; materi signing lokal tetap
diabaikan Git.
