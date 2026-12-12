# Handoff Roleplay

## Coffee Shop di distrik Global

- `world/city.gd` memasang scene produksi dari `modules/coffee_shop/scenes/main_cafe.tscn`. Avatar berjalan dari kota ke kedai dan kembali melalui pintu yang sama. HUD kerja beralih sesuai lokasi dan shift. Save lama tetap memakai basis koordinat zona asal.
- Bu Ratna merekrut di kiri pintu utama. Auto Direct membawa pemain ke pintu Manager di lantai dua, naik lift, lalu duduk di ruang pertemuan lantai tiga. Setelah kontrak, pembekalan berlangsung di kasir. Mantan bartender dapat mendaftar lagi dengan XP dan level lama.
- Shift 07:00–15:00, 15:00–21:00, dan 21:00–05:00 memakai jam global. Papan OPEN, pembukaan otomatis saat datang terlambat, panduan tiga pesanan, dan Penginapan Central Hall terhubung ke state lokal. Pembukaan di luar jam shift berlaku jika shift itu terlewat dan kedai belum dibuka pada periode tersebut.
- Pelanggan dari beberapa arah berjalan ke pintu masuk dan masuk ke antrean yang sudah ada. Lalu lintas mobil tersambung ke persimpangan kota. Reputasi minimal 90 dan 12 cangkir terjual menaikkan kapasitas dan frekuensi kedatangan.
- Sumber ruang Manager dan lift ada di `art/world/build_coffee_manager_suite.py` dengan GLB di `world/assets/`. Dibuat dengan Blender 5.3 yang terpasang di workstation. Ruang tamu dan ruang pertemuan tersedia, sementara Kamar Pribadi dan Ruang Kerja masih berupa area terkunci.
- File integrasi meliputi `world/{city,district_stage,bartender_orientation,coffee_arrivals}.gd`, `global/{player_state,world_manager,bartender_schedule}.gd`, `avatar/roleplay_avatar.gd`, `modules/coffee_shop/scripts/{barista,cafe_environment,exterior_complex,hud,main_cafe}.gd`, dan `verification/test_roleplay.gd`. Panduan lokasi modul diperbarui di skill Coffee Shop dan Roleplay Role Module.
- Kepemilikan rumah pemain dan sinkronisasi lintas perangkat untuk status kerja, jadwal, dan langkah panduan menjadi pekerjaan terpisah. Profil Cloud lama tetap membaca checkpoint dan riwayat kontrak.

## Panduan skill untuk agent

- `coffee-shop-module-guard` memetakan kode, scene, UI, aset runtime, dan suite tes Coffee Shop.
- `roleplay-role-module` memandu penempatan modul serta tes, registrasi zona, dan progres pekerjaan baru.
- `roleplay-global-avatar` memetakan sumber Blender dan aset avatar global. Skill ini mencatat rancangan editor pemain, penyimpanan gaya pribadi, dan seragam atau aksesori yang diterapkan oleh role aktif.
- Tautan masuk ada di `AGENTS.md` dan `.agents/SKILLS.md`. Perubahan ini mendokumentasikan cara kerja. Status runtime dan pekerjaan Cloud tercatat di bagian berikut.
- Verifikasi panduan skill lulus. `verify.ps1` lulus dan `build_android.ps1 -Install` menghasilkan APK yang berhasil dibuka di emulator. Hash APK serta tanda tangan yang sudah ada di workspace dipertahankan.

## Lingkup dan baseline

- Runtime dan build Roleplay menggunakan `modules/coffee_shop/`. Kode, scene, UI, dan aset kedai tetap di modul tersebut. `verification/coffee_shop/` berisi suite headless kedai.
- Proyek lama `mobile_apps/coffee_shop_simulator` hanya diaudit. 55 entri Git yang sudah ada sejak awal dan hash file terkait serta indeks Git cocok sesudah pekerjaan.
- Pertahankan resep, antrean, pelanggan, kasir, kontrak Bu Ratna, pemisahan XP, dan checkpoint. Uji baseline resep, antrean, POS, kontrak, dan cold restart berjalan melalui runner Roleplay.
- HUD dan pengaturan kini di `interface/`. Jam global disimpan di snapshot. Avatar menggunakan kamera, area sentuh, serta joystick bersama. Racikan dan panel kerja tetap milik modul kedai.
- Klip RPG, backpack, botol, senter, dan buku dibuat atau diekspor menggunakan Blender 5.3 dari pipeline `art/avatar/`. Salinan rig sumber yang dilacak di proyek memiliki SHA-256 yang sama dengan `Game/blender/barista_rig_53.blend`. Aset GLB runtime berada di `avatar/assets/`.

## File yang disentuh

- `avatar/avatar.tscn`, `avatar/avatar_camera.gd`, `avatar/roleplay_avatar.gd`, `avatar/equipment_data.gd`
- `art/avatar/build_characters.py`, `art/avatar/build_rpg.py`, `avatar/assets/player.glb`, `avatar/assets/{backpack,flashlight,notebook,water_bottle}.glb` dan metadata impor baru
- `interface/main_menu.gd`, `interface/gameplay_nav.gd`, `interface/rpg_controls.gd`, `interface/global_settings.gd`, `interface/virtual_joystick.gd`, `interface/camera_touch_area.gd`, `interface/cloud_panel.gd`, `interface/icons/*.svg` dan berkas UID/impor baru
- `global/player_state.gd`, `global/world_manager.gd`, `global/roleplay_cloud.gd`, `global/cafe_exit.gd`, `world/city.gd`
- `modules/coffee_shop/scripts/{barista,game_manager,hud,main_cafe,virtual_joystick}.gd`
- `verification/test_roleplay.gd`, `releases/Roleplay.apk`, `releases/Roleplay.apk.idsig`, `.agents/HANDOFF.md`
- Repositori backend terpisah di `Game/backend` mencakup `roleplay.js`, `roleplay_cloud.js`, dan `sql/roleplay_cloud.sql`.

## Cloud

- Username ditautkan ke identitas Roleplay yang sudah diautentikasi. Untuk berpindah perangkat, buat kode di panel Cloud perangkat yang sudah terhubung. Kode berlaku 10 menit dan dapat dipakai sekali. Server menyimpan hash token dan memakai identitas pemain yang sama untuk profil Roleplay dan entri progres di `game_db.roleplay_cafe.profiles`.
- Backup menyimpan salinan profil, jam, inventaris, kontrak, lokasi, dan progres kedai. Restore meminta konfirmasi saat akan mengganti save yang ada dan memuat ulang zona aktif setelah save selesai.
- Verifikasi integrasi berhasil dengan dua database PostgreSQL lokal. Pengujian mencakup username yang sama, kode sekali pakai, rollback revisi, Rp28.000 pendapatan, checkpoint kedai, dan kontrak aktif.
- Produksi Vercel mengembalikan HTTP 200 untuk `/health` dan HTTP 404 untuk `/api/roleplay/cloud/backup`. Migrasi dan deploy produksi masih menunggu. Terapkan `backend/sql/roleplay_cloud.sql` pada database Neon `roleplay` setelah `sql/roleplay.sql`. Pastikan `sql/roleplay_coffee_shop.sql` sudah tersedia di `game_db`. Deploy perubahan backend melalui alur Vercel repo tersebut, lalu uji satu akun emu dari Hubungkan → Backup → Restore serta Lanjutkan setelah cold restart.

## Verifikasi dan Android

- Suite `verify.ps1 -CheckCloud` mencakup headless kedai, perjalanan Roleplay, kontrak, lokasi, jam, kontrol RPG, dan pembacaan endpoint Coffee Shop produksi.
- `verify.ps1 -CheckCloud` lulus termasuk `ROLEPLAY_FRESH_OK`, `ROLEPLAY_RESTART_OK`, serta pembacaan dua biodata dan dua bisnis produksi. Ada peringatan kebocoran ObjectDB di test start screen yang juga muncul pada baseline.
- `build_android.ps1 -Install` berhasil menandatangani dan memasang APK `com.ayubtjan.roleplay` pada `Medium_Phone_API_37.0`. Cold launch sesudah instalasi berhasil. SHA-256 APK `8B125FA2F064F193DB065AAC2DA05815DA2188960377BD4A4B1A51A3065B13CE`.
- Emulator diperiksa untuk judul, geser latar 3D, navbar, jam, Settings, smartphone, tas, posisi nunduk/tiarap selama bergerak, pickup, senter di tangan kanan, inventaris, Use, dan Drop. Skenario headless juga menguji jump/landing, Put, Throw, ambil ulang barang, serta satu pasang tangan FPP kedai.
- Di emulator, tandatangani kontrak Bu Ratna melalui dialog, buka pintu staf, lalu pulihkan kedai melalui Lanjutkan setelah cold restart. Pisahkan area sentuh RPG dan pintasan kedai, serta verifikasi Put → Ambil → Throw pada botol. `release-cafe-rpg.png` memperlihatkan layout akhir dan order aktif.
- Screenshot Android lokal ada di `.artifacts/android/`. Pemeriksaan log setelah cold launch APK koreksi bebas pesan fatal atau parse/script error. Model manusia dasar tetap bergaya sederhana dan kualitas visual target GTA VI / PUBG / Monster Hunter Outlanders belum tercapai.
