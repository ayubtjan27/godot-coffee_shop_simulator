# Panduan Kerja & Daftar Skills Roleplay

- Baca [RULES.md](RULES.md) dan [GEMINI.md](GEMINI.md) terlebih dahulu sebelum menyentuh file apa pun.
- Gunakan skill yang sesuai dengan ruang lingkup tugas:
  - [Coffee Shop Module Guard](skills/coffee-shop-module-guard/SKILL.md) — **Wajib aktif** setiap kali menyentuh `modules/coffee_shop` agar tidak mengubah kode/aset yang sudah berjalan dan tidak dibahas.
  - [Modul Pekerjaan Roleplay](skills/roleplay-role-module/SKILL.md) — Struktur modul dan tes, registrasi zona, kontrak, serta progres pekerjaan baru.
  - [Avatar Global](skills/roleplay-global-avatar/SKILL.md) — Peta sumber avatar dan panduan editor fashion, styling, postur, model tubuh, serta seragam per role.
  - [Aset 3D & Blender](skills/godot-3d-assets-and-environment/SKILL.md) — Pipeline Blender dari `games/blender` ke `.glb`, standar hiper-realistis anti-Roblox, animasi halus, dan aturan mutlak 2 tangan.
  - [Resep & Stasiun Kafe](skills/cafe-station-and-recipe/SKILL.md) — Menjaga konsistensi stasiun, resep, kasir, dan alur kerja barista di `modules/coffee_shop`.
  - [Headless Testing](skills/godot-headless-testing/SKILL.md) — Verifikasi Godot 4.7.2 headless via `verify.ps1` dan folder role `verification/coffee_shop`.
  - [Android Export & Cloud Sync](skills/android-export-and-cloud-sync/SKILL.md) — Build APK via `build_android.ps1`, run di Android Emulator, dan sinkronisasi cloud asinkron.

## Alur Eksekusi Wajib Setiap Task
1. Petakan hanya file yang diminta user; kunci semua file lain agar tidak disentuh.
2. Untuk perubahan aset 3D, gunakan Blender di `games/blender` (sumber distrik di `art/world`, GLB runtime di `world/assets`, pastikan kualitas manusia nyata anti-Roblox dan tepat 2 tangan).
3. Gunakan `user://` untuk save lokal (snapshot berversi berisi profil global, kontrak, karier, dan checkpoint) dan API asinkron sesuai skema bersama.
4. Jalankan `.\verify.ps1` (gunakan `.\verify.ps1 -CheckCloud` bila menyentuh API/cloud).
5. **Selalu akhiri dengan `.\build_android.ps1 -Install`** agar APK ter-build, ter-install, dan langsung jalan di Android Emulator, lalu cek log peluncuran serta `git diff --stat`.