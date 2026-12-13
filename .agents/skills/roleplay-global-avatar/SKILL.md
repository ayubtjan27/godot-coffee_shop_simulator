---
name: roleplay-global-avatar
description: Panduan memperbarui avatar bersama, merancang editor avatar pemain, serta memasang seragam dan aksesori khusus role di Roleplay.
---

# Avatar Global Roleplay

Gunakan jalur relatif terhadap root `mobile_apps/roleplay`.

| Lokasi | Isi |
| --- | --- |
| `avatar/avatar.tscn` | Scene avatar pemain yang dipakai lintas role. |
| `avatar/roleplay_avatar.gd`, `avatar/appearance.gd` | Controller avatar dan pemuatan tampilan visual. |
| `avatar/avatar_camera.gd` | Kamera global FPP, SPP, dan TPP. |
| `art/avatar/` | Sumber Blender, rig, dan skrip ekspor avatar. |
| `avatar/assets/` | GLB avatar, animasi, dan perlengkapan global yang dimuat game. |
| `modules/<role>/assets/` | GLB, material, dan tekstur seragam atau aksesori khusus pekerjaan. |

Scene avatar bersama mewarisi scene Barista dan `appearance.gd` memuat `modules/coffee_shop/scripts/character_visual.gd`. Aset casual dan daypack dimuat dari `avatar/assets/`. Seragam Coffee Shop dimuat dari `modules/coffee_shop/assets/uniforms/bartender.glb`. `world/city.gd` memakai `set_work_uniform()` ketika pemain masuk atau keluar dari mode kerja. Rig dan klip kedua tampilan berasal dari satu sumber di `art/avatar/build_characters.py`. Regenerasi avatar pemain, seragam, dan daypack dengan argumen Blender `-- --player-only`.

## Editor dan Tampilan Pemain

Editor avatar global untuk pemain belum tersedia. Jika diminta mengimplementasikannya:

1. Buat UI editor atau lemari pakaian di `interface/` dan gunakan avatar global untuk preview serta pemakaian saat bermain. Simpan pilihan pribadi di snapshot berversi di `global/player_state.gd`, dengan nilai default untuk save lama. Gunakan ID aset stabil untuk model tubuh atau gender, rambut, warna, pakaian, dan aksesori, serta nilai slider yang tervalidasi untuk postur atau proporsi.
2. Definisikan penggantian seragam per slot di modul role. Saat pemain mulai bekerja atau role aktif berubah, terapkan hanya slot yang ditentukan role. Saat pemain berhenti bekerja, pulihkan pilihan pribadi dari snapshot. Perubahan seragam tidak menimpa pilihan fashion pemain.
3. Buat varian tubuh, pakaian, dan morph target yang diperlukan di Blender lalu ekspor lewat `art/avatar/` ke `avatar/assets/` atau ke aset modul untuk perlengkapan kerja. Jaga kompatibilitas skeleton, animasi, dan socket. Variasi postur atau proporsi tubuh perlu diuji terhadap posisi kamera dan collider, serta supaya pakaian, tas, dan aksesori tetap pas. Ikuti [Aset 3D & Blender](../godot-3d-assets-and-environment/SKILL.md), termasuk aturan tepat dua tangan.
4. Uji simpan dan muat ulang tampilan pribadi, pergantian role, pulihnya pakaian pribadi, serta tampilan dan aksesori di FPP, SPP, dan TPP. Jika pengguna meminta sinkronisasi avatar ke Cloud, gunakan [Android Export & Cloud Sync](../android-export-and-cloud-sync/SKILL.md).

## Environment Blender 5.3, Tool Karakter & Folder Referensi (Terverifikasi)
- **Blender Executable:** `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe` (Blender 5.3.0).
- **Rigify (Otomatis/Headless):** Modul `rigify` aktif (humanoid untuk karakter manusia & quadruped `animals.wolf` untuk Balto).
- **MPFB2 (Otomatis/Headless):** Extension `bl_ext.blender_org.mpfb` aktif dengan asset packs di `C:\Users\Intikom\AppData\Roaming\Blender Foundation\Blender\5.3\extensions\.user\blender_org\mpfb\data` (`clothes`, `eyebrows`, `eyelashes`, `eyes`, `hair`, `proxymeshes`, `skins`, `targets`, `teeth`, `tongue`). Gunakan import `bl_ext.blender_org.mpfb.services.*` (bukan bare `import mpfb`).
- **ActorCore AccuRIG (Manual GUI):** Terpasang di `C:\Data\Project\Game\AccuRIG`. Hanya dioperasikan manual oleh user untuk auto-rig humanoid statis bila diperlukan (jangan dipaksa jalan headless dan tidak untuk quadruped Balto).
- **Folder Referensi Special Avatar:** `C:\Data\Project\Game\material\specialAvatar`
  - `ayubTjan\`
  - `Balto\`
  - `Dr.Rio\`
  - `MomIlla\`
  - `SaraGabriella\`