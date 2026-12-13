# Roleplay

Game Godot 4.7.2 untuk Android landscape dan Windows. Permainan baru dimulai di Central Hall. Ikuti petunjuk Coffee Shop, temui Bu Ratna di lobi, lalu tanda tangani kontrak Bartender untuk membuka seragam dan pintu ke kedai.

Menu utama merender distrik dan avatar secara langsung. Geser latar untuk mengubah sudut kamera. Gunakan joystick sentuh atau WASD dan panah untuk berjalan. Gunakan E untuk berinteraksi dan C untuk mengganti mode kamera. Pemain dapat membuka Shop dan Cloud kafe dari tab Karier setelah kontrak aktif.

Jalan Melati dapat dicapai dari pintu depan Central Hall. Ikuti trotoar ke timur menuju ruko, perumahan, dan Taman Melati. Pejalan kaki memakai jalur taman, sementara pengendara motor mengikuti dua lajur jalan. [Struktur aset kendaraan](assets/vehicle/README.md)

Sentuh minimap di bawah navigasi kiri atau tekan **M** untuk membuka Peta Galaxy. Pilih penanda lokasi, geser, atau perbesar peta tanpa keluar dari game. [Sumber dan lisensi data peta](world/geo/README.md)

## Pengembangan

- Buka `project.godot` dari folder ini. Aturan dan alur kerja ada di `.agents`.
- Paket Coffee Shop berada di `modules/coffee_shop`. Distrik dan impor GLB berada di `world`. Sumber Blender berada di `art`.
- Jalankan `./verify.ps1` untuk import, regresi kafe, serta uji jalan kaki, kontrak, dan pemulihan setelah peluncuran ulang. Tambahkan `-CheckCloud` untuk menguji pembacaan profil Coffee Shop dari layanan yang sudah dikonfigurasi.

### Build dan jalankan di Android Emulator

Dari folder Roleplay, jalankan di PowerShell.

```powershell
.\build_android.ps1 -RebuildAssets -Install
```

Perintah ini mengekspor ulang avatar, daypack, seragam, ruang Manager, blok Melati, dan motor kota di Blender. Godot mengimpor aset dan membuat APK debug di `releases/Roleplay.apk`. Skrip membuka atau memakai ulang emulator, menunggu Android siap, memasang APK, lalu menjalankan Roleplay.

- Jalankan `.\build_android.ps1 -Install` untuk memakai aset yang sudah diekspor.
- Jalankan `.\build_android.ps1` untuk menghasilkan APK saja.
- Tambahkan `-AvdName Medium_Phone_API_37.0` untuk memilih emulator. Buat AVD melalui Android Studio Device Manager bila belum ada.
- Gunakan `-BlenderPath`, `-GodotPath`, atau `-SdkRoot` jika alat terpasang di lokasi berbeda. Gunakan `-BootTimeoutSeconds 360` jika emulator perlu waktu lebih lama untuk boot.

## Penyimpanan

Roleplay menyimpan profil global, progres Bartender, kamera, kontrak, dan lokasi dalam dua snapshot bergantian di `user://`. Lokasi disimpan berkala, saat batas zona atau pintu dilewati, ketika kembali ke menu, dan saat Android menangguhkan aplikasi. Klien memakai URL HTTPS di `roleplay/cloud/profile_endpoint` untuk sinkronisasi ke Neon melalui backend. Sinkronisasi aktif setelah endpoint dideploy dengan `ROLEPLAY_DATABASE_URL` yang menunjuk ke database `roleplay`. Saat uji desktop, variabel `ROLEPLAY_PROFILE_ENDPOINT` mengesampingkan URL itu. Menu Cloud kafe tetap memakai API profil Coffee Shop yang terhubung ke `game_db`.

