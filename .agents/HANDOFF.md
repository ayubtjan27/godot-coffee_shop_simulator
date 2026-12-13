# Handoff Roleplay

## Ruang pertemuan, percakapan, dan Peta Galaxy

- Ruang pertemuan Manager diperbesar menjadi sekitar 7,7 × 5,2 meter dengan tujuh kursi, jalur keliling meja, dan kamera percakapan yang menampilkan posisi pemain dan Bu Ratna. Posisi lift, checkpoint kontrak, dan rute kembali ke lobi mengikuti alur yang sama.
- Percakapan Bu Ratna dan pelanggan memakai `interface/conversation_panel.gd`. Teks terbagi per halaman di panel bawah setinggi sekitar 20% layar, potret 3D transparan ada di atas sisi kiri, dan tindakan ada di kanan atas. Morph mulut bergerak mengikuti huruf vokal dan beberapa konsonan yang sedang tampil. Potret berasal dari model NPC proyek, tanpa suara sintetis.
- Pertemuan memakai langkah Baca kontrak lalu Tanda tangani, disusul pilihan shift di lobi. Setelah shift tersimpan, tombol Detail membuka informasi akses dan panduan kerja di kiri. Pilihan lantai lift pengunjung dan penginapan juga pindah dari tengah layar.
- Minimap berada di kiri tepat di bawah navigasi, termasuk saat bekerja. Sentuh peta atau tekan M untuk membuka atlas distrik. Pemain dapat memperbesar, menggeser, mencari kembali posisinya, atau memilih penanda tujuan. Coffee Shop mengacu pada `-6.2541698, 106.9684482` dan posisi lokal di save yang sudah ada tetap dipakai.
- Data peta vektor berasal dari ekstrak OpenStreetMap Taman Galaxy dan tersedia secara offline. Desain peta orisinal. Jalan dalam ekstrak dari `world/geo/galaxy_roads.json` dipakai oleh atlas dan generator permukaan jalan Blender. Jaringan disesuaikan agar tersambung ke koridor kedai, Central Hall, dan Melati. Atribusi dan lisensi data ada di `world/geo/README.md`.
- Sumber Blender mencakup `art/world/{build_coffee_manager_suite,prepare_galaxy_map,build_galaxy_roads}.py` dan `art/avatar/build_dialogue_portraits.py`. Runtime mencakup `interface/{conversation_panel,district_map}.gd`, `world/{bartender_orientation,city,district_stage}.gd`, dan `modules/coffee_shop/scripts/{hud,public_access,character_visual}.gd`. `build_android.ps1 -RebuildAssets` meregenerasi GLB. `export_presets.cfg` memasukkan JSON jalan ke APK.
- `verify.ps1` lulus. Tes mencakup penanda minimap, potret pelanggan, tata letak dialog, tombol konfirmasi kontrak, pemilihan shift, detail akses, dan regresi kedai. APK diluncurkan dari kondisi tertutup di `Medium_Phone_API_37.0`. Verifikasi di emulator mencakup Lanjutkan, Peta Galaxy, dialog Bu Ratna di lobi, perjalanan dengan lift, dan konfirmasi di ruang pertemuan. Kontrak dibiarkan menunggu konfirmasi. SHA-256 `releases/Roleplay.apk` adalah `F6497FA754DDB62B6136976ADC4F1E546C41BA2D787438CA0C43B8E784EC7AC8`.

## Lobi Coffee Shop, lift pengunjung, dan koridor jalan

- Di distrik aktif Roleplay, Bu Ratna berdiri di dalam lobi, tepat di sisi pintu kaca menuju Academy dekat ujung bar. Titik itu dipakai pada pagi hari dan untuk perekrutan sebelum kontrak aktif. Mulai pukul 12.00 setelah memilih shift, ia berkeliling ke Academy, area pengunjung, depan jalan, lantai dua, ruang staf, dan ruang Manager. Rute tanda tangan tetap memakai lift Manager yang masuk dari lantai dua.
- Lift Pengunjung berada di sisi kanan lobi. Pemberhentian meliputi parkir B1, lobi, mezzanine, dan lantai tiga. Pengunjung lantai tiga masuk ke rooftop lewat lorong umum. Tangga staf ada di samping akses Manager lantai dua dan pintu ruang staf memeriksa kontrak kerja aktif. Pengunjung NPC sesekali memakai lift saat kedai buka. Staf memakai lift umum setelah kedai tutup dan akses untuk turun kembali ke lobi selalu tersedia. Jika game ditutup di B1, Lanjutkan memakai checkpoint terakhir di atas tanah agar format save yang ada tetap kompatibel.
- Hapus pos jaga depan dan pisahkan bangunan pratinjau dari gedung Coffee Shop yang dipakai pemain. Area teras, Academy, dan fasad kedai tetap dapat diakses lewat jalur lama. Empat blok gedung distrik digeser untuk membuka jalan dan penempatannya di menu tetap sama.
- Footage ditinjau tanpa audio dari sejumlah bagian, termasuk sekitar 01:27, 08:16–08:45, dan 13:03. Koridor kedai memakai unsur visual footage berupa kerb hitam-putih, barisan pohon, semak, garis tepi pudar, dan bentang jalan layang. Rute pejalan kaki dan motor memiliki variasi waktu kedatangan, arah, dan kecepatan. Kepadatan motor naik pada 07.00–09.15 serta 16.00–19.00. Geometri kota masih menyesuaikan tata letak Roleplay.
- Sumber Blender ada di `art/world/{build_coffee_public_access,build_coffee_roadside,build_district}.py`, dengan GLB dan metadata impor di `world/assets/`. Regenerasi tersedia melalui `build_android.ps1 -RebuildAssets`. Runtime di `world/{bartender_orientation,city,coffee_arrivals,district_stage}.gd` dan `modules/coffee_shop/scripts/{cafe_environment,exterior_complex,public_access}.gd`. Skenario headless berada di `verification/test_roleplay.gd`.
- `verify.ps1` lulus, termasuk rute perekrutan dari lobi, semua pemberhentian lift pengunjung, tangga ruang staf, pembukaan dan penutupan kedai, tutorial tiga pesanan, dan cold restart. Uji headless tambahan mengonfirmasi NPC lift kembali ke lobi. Posisi Bu Ratna, fasad, lift, rooftop, B1, dan jalan ditinjau lewat render Godot desktop. APK berhasil dipasang dan dibuka di `Medium_Phone_API_37.0` tanpa error fatal atau parse error saat startup. SHA-256 `releases/Roleplay.apk` adalah `807FBDC88AF916FA68C73A05C14F3013B6DDC9BBB0D73915EE864F9740DFC97D`. Folder simulator lama tidak disentuh.

## Jalan Melati dan aset kendaraan

- Blok baru menyambung ke Central Hall pada scene kota yang sama. Dari pintu depan Hall, ikuti trotoar ke timur menuju Jalan Melati dan Taman Melati. Blok berisi dua ruko, tiga rumah, dua arah lalu lintas kiri, zebra cross, kerb hitam-putih, taman, bangku, pohon, dan lampu jalan. Taman menempati petak gedung placeholder dari GLB distrik lama.
- `world/melati_neighborhood.gd` menggerakkan tiga pejalan kaki dan dua NPC bermotor. Motor memakai putaran roda sesuai jarak tempuh. Kendaraan pada blok ini masih lalu lintas ambient dengan rute tetap. Progres perjalanan ke taman diuji dari Central Hall dengan gerakan pemain.
- Sumber Blender ada di `art/world/build_melati_neighborhood.py` dan `art/vehicle/build_city_scooter.py`. Ekspor distrik ada di `world/assets/melati_neighborhood.glb` beserta tekstur dan metadata impor. Motor dan pengendara berhelm memakai GLB terpisah di `assets/vehicle/motorcycles/city_scooter/`. Lihat `assets/vehicle/README.md` untuk lokasi penambahan motor, mobil, dan sepeda.
- Integrasi dan regresi ada di `world/{city,district_stage,melati_neighborhood}.gd` dan `verification/test_roleplay.gd`. Panduan pengguna ada di `README.md`. Rumah dan ruko baru berupa eksterior. Motor baru dipakai NPC.
- `verify.ps1 -CheckCloud` lulus, termasuk regresi Coffee Shop, perjalanan Roleplay, cold restart, serta pembacaan biodata dan bisnis. Tes perjalanan dan restart dijalankan kembali setelah perbaikan posisi sepatu pengendara. Visual jalan, taman, dan motor diperiksa di Godot desktop.

## Build Android mandiri

- `build_android.ps1 -RebuildAssets -Install` menjalankan ekspor Blender, impor Godot, ekspor debug APK, pemasangan, dan peluncuran di emulator. `-Install` memakai aset yang sudah diekspor. Tanpa opsi skrip hanya menghasilkan APK. Panduan dan pengaturan path ada di `README.md`.
- Skrip memakai emulator aktif atau membuka AVD yang terpilih, menunggu `sys.boot_completed`, memasang APK ke serial tersebut, dan memulai activity peluncur. Jalur startup AVD dari kondisi mati dan jalur pemakaian ulang `Medium_Phone_API_37.0` diuji.
- APK dengan blok Melati berhasil dipasang dan dibuka dari kondisi aplikasi tertutup di `Medium_Phone_API_37.0`. SHA-256 `releases/Roleplay.apk` adalah `2605548CA6A860B4D977EE4C7E76C3AB414FC3BB37DB0FF3A49764FF71C7D0B7`. Folder simulator lama tidak disentuh.

## Registrasi Cloud dan pakaian kerja Bartender

- WIP distrik dari commit `69f9ac0` diregresi dengan `verify.ps1 -CheckCloud`. Tes mencakup kontrak Bu Ratna, lift lantai 2–3, briefing kasir, shift, tiga pesanan panduan, masuk dan keluar kedai di distrik yang sama, serta pemulihan posisi dan progres. Runner memakai direktori `APPDATA` sementara supaya status kedai dari save desktop tidak memengaruhi tes.
- Username opsional dan unik ditambahkan di `roleplay.players`. Panel Cloud Menu Utama dan Settings memakai token perangkat yang tersimpan di `user://roleplay_cloud.cfg`. Perangkat baru memakai kode sekali pakai. Backup eksplisit tetap bisa di-restore, sedangkan perangkat baru mengambil progres terbaru ketika ditautkan.
- Akun Roleplay bernama yang menyimpan progres kedai memperbarui `game_db.roleplay_cafe.profiles` serta proyeksi ke `public.player_biodata`, `public.biodata`, dan `public.coffee_shop_profiles` dalam satu transaksi. Ketiga saldo berasal dari nilai rupiah yang sama. Riwayat kontrak dan checkpoint tetap disimpan melalui endpoint lama.
- Migrasi sudah diterapkan pada kedua database Neon di cabang `production`. Inspeksi via Chrome menunjukkan 3 pemain Roleplay lama, indeks username unik, 2 profil Coffee Shop lama, dan trigger baru yang aktif. Backend commit `684e761` sudah dipush ke `main` dan terverifikasi Ready di Vercel Production. `/health`, `/api/biodata`, dan `/api/businesses` mengembalikan HTTP 200. Token uji tanpa profil menerima `roleplay_profile_missing` pada endpoint profil dan `roleplay_storage_unavailable` pada Cloud.
- Tes integrasi dua PostgreSQL lokal lulus untuk login ulang, kode tautan sekali pakai, backup, progres terbaru, shift dan checkpoint, serta saldo Rp30.000 yang sama di ketiga tabel setelah simulasi penjualan.
- Model casual dan daypack diekspor dari Blender 5.3 dengan rig bersama. Seragam memakai polo gelap dan apron hijau dengan saku yang mengikuti rig. Aset seragam berada di `modules/coffee_shop/assets/uniforms/bartender.glb`. Avatar memakai seragam saat mode kerja aktif dan kembali ke pakaian casual saat keluar dari mode kerja. Tes memeriksa apron di depan avatar dan satu pasang tangan pada mode FPP. Model masih bergaya stylized.
- File Roleplay mencakup `art/avatar/{build_characters,build_rpg}.py`, `avatar/{appearance,roleplay_avatar}.gd`, GLB avatar dan daypack, `interface/{main_menu,cloud_panel}.gd`, `global/roleplay_cloud.gd`, `world/{city,bartender_orientation}.gd`, `modules/coffee_shop/scripts/{barista,game_manager}.gd`, dan `verification/test_roleplay.gd`. Tekstur grain ruang Manager yang dikeluarkan importer Godot melengkapi WIP Blender sebelumnya.
- File backend mencakup `index.js`, `roleplay.js`, `roleplay_cloud.js`, `roleplay_coffee_shop.js`, `sql/roleplay_cloud.sql`, `sql/roleplay_coffee_shop.sql`, dan `test/roleplay_cloud.test.js`.
- `build_android.ps1 -Install` memasang `com.ayubtjan.roleplay` di `Medium_Phone_API_37.0` dengan renderer host. Cold launch berhasil. SHA-256 `releases/Roleplay.apk` adalah `F56D9C32B2C5DED982C259FAA19086C05C6B824E62A1130FDA5CC5CC86701AFB`. Panel Cloud dan jalur Lanjutkan ke checkpoint kedai diperiksa di emulator. Pratinjau seragam dan daypack diperiksa di Godot desktop.
- Langkah produksi yang menunggu otorisasi adalah akses minimum `roleplay_backend` ke tabel Cloud baru. Tes lokal membuktikan endpoint profil lama tetap bisa membaca dan menyimpan checkpoint dengan role yang belum mendapat akses itu. Sesudah akses diberikan, verifikasi dari akun uji Android melalui Daftar / Masuk, transaksi kedai, Backup, Restore, dan cold restart → Lanjutkan.

## Coffee Shop di distrik Global

- `world/city.gd` memasang scene produksi dari `modules/coffee_shop/scenes/main_cafe.tscn`. Avatar berjalan dari kota ke kedai dan kembali melalui pintu yang sama. HUD kerja beralih sesuai lokasi dan shift. Save lama tetap memakai basis koordinat zona asal.
- Bu Ratna merekrut di kiri pintu utama. Auto Direct membawa pemain ke pintu Manager di lantai dua, naik lift, lalu duduk di ruang pertemuan lantai tiga. Setelah kontrak, pembekalan berlangsung di kasir. Mantan bartender dapat mendaftar lagi dengan XP dan level lama.
- Shift 07:00–15:00, 15:00–21:00, dan 21:00–05:00 memakai jam global. Papan OPEN, pembukaan otomatis saat datang terlambat, panduan tiga pesanan, dan Penginapan Central Hall terhubung ke state lokal. Pembukaan di luar jam shift berlaku jika shift itu terlewat dan kedai belum dibuka pada periode tersebut.
- Pelanggan dari beberapa arah berjalan ke pintu masuk dan masuk ke antrean yang sudah ada. Lalu lintas mobil tersambung ke persimpangan kota. Reputasi minimal 90 dan 12 cangkir terjual menaikkan kapasitas dan frekuensi kedatangan.
- Sumber ruang Manager dan lift ada di `art/world/build_coffee_manager_suite.py` dengan GLB di `world/assets/`. Dibuat dengan Blender 5.3 yang terpasang di workstation. Ruang tamu dan ruang pertemuan tersedia, sementara Kamar Pribadi dan Ruang Kerja masih berupa area terkunci.
- File integrasi meliputi `world/{city,district_stage,bartender_orientation,coffee_arrivals}.gd`, `global/{player_state,world_manager,bartender_schedule}.gd`, `avatar/roleplay_avatar.gd`, `modules/coffee_shop/scripts/{barista,cafe_environment,exterior_complex,hud,main_cafe}.gd`, dan `verification/test_roleplay.gd`. Panduan lokasi modul diperbarui di skill Coffee Shop dan Roleplay Role Module.
- Kepemilikan rumah pemain masih menjadi pekerjaan terpisah. Backend Cloud baru mendukung sinkronisasi status kerja, jadwal, dan langkah panduan saat deployment produksi aktif.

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
