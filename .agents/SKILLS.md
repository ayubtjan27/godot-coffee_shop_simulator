# Panduan kerja Roleplay

- Baca [GEMINI.md](GEMINI.md) dan skill [aset 3D](skills/godot-3d-assets-and-environment/SKILL.md), [resep dan stasiun](skills/cafe-station-and-recipe/SKILL.md), [headless](skills/godot-headless-testing/SKILL.md), dan [Android dan Cloud](skills/android-export-and-cloud-sync/SKILL.md).
- Gunakan Godot 4.7.2 Console dan Android SDK yang tersedia di workspace bersama. Jalankan `verify.ps1` dari Roleplay untuk import dan pengujian. Jalankan `build_android.ps1` untuk membuat APK Roleplay.
- Pipeline distrik menggunakan Blender 5.3. Jalankan `blender --background --python art/world/build_district.py` dari root Roleplay. Sumber Blender disimpan di `art/world`, GLB runtime di `world/assets`.
- Gunakan `user://` untuk save lokal. Simpan profil global, kontrak, kemajuan karier, dan checkpoint dalam satu snapshot berversi. Ikuti nama field inti skema bersama. Akses jaringan harus asinkron dan hanya melalui API server yang sudah disetujui.
- Uji ulang menu, kontrol sentuh, transisi zona, sign contract, penyimpanan dan restart, serta suite kafe. Verifikasi APK menggunakan paket Roleplay dan periksa log saat peluncuran.

