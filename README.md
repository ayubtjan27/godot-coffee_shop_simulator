# Roleplay

Game Godot 4.7.2 untuk Android landscape dan Windows. Permainan baru dimulai di Central Hall. Ikuti petunjuk Coffee Shop, temui Bu Ratna di lobi, lalu tanda tangani kontrak Bartender untuk membuka seragam dan pintu ke kedai.

Menu utama merender distrik dan avatar secara langsung. Geser latar untuk mengubah sudut kamera. Gunakan joystick sentuh atau WASD dan panah untuk berjalan. Gunakan E untuk berinteraksi dan C untuk mengganti mode kamera. Pemain dapat membuka Shop dan Cloud kafe dari tab Karier setelah kontrak aktif.

## Pengembangan

- Buka `project.godot` dari folder ini. Aturan dan alur kerja ada di `.agents`.
- Paket Coffee Shop berada di `modules/coffee_shop`. Distrik dan impor GLB berada di `world`. Sumber Blender berada di `art`.
- Jalankan `./verify.ps1` untuk import, regresi kafe, serta uji jalan kaki, kontrak, dan pemulihan setelah peluncuran ulang. Tambahkan `-CheckCloud` untuk menguji pembacaan profil Coffee Shop dari layanan yang sudah dikonfigurasi.
- Jalankan `./build_android.ps1 -Install` dengan Android Emulator yang sudah aktif untuk membuat APK debug, memasangnya, dan membuka Roleplay. Hasilnya ada di `releases/Roleplay.apk` dengan paket `com.ayubtjan.roleplay`.

## Penyimpanan

Roleplay menyimpan profil global, progres Bartender, kamera, kontrak, dan lokasi dalam dua snapshot bergantian di `user://`. Lokasi disimpan berkala, saat batas zona atau pintu dilewati, ketika kembali ke menu, dan saat Android menangguhkan aplikasi. Klien memakai URL HTTPS di `roleplay/cloud/profile_endpoint` untuk sinkronisasi ke Neon melalui backend. Sinkronisasi aktif setelah endpoint dideploy dengan `ROLEPLAY_DATABASE_URL` yang menunjuk ke database `roleplay`. Saat uji desktop, variabel `ROLEPLAY_PROFILE_ENDPOINT` mengesampingkan URL itu. Menu Cloud kafe tetap memakai API profil Coffee Shop yang terhubung ke `game_db`.

