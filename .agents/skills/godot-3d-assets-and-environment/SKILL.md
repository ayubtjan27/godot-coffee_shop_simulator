---
name: godot-3d-assets-and-environment
description: >-
  Modify 3D character models, animations, procedural cafe interior, exterior zones,
  physics layers, or optional Blender furniture assets. Use when working on 3D scenes,
  maps, seating, stairs, or character visuals.
---

# Godot 3D Assets & Environment

Gunakan skill ini saat mengubah model karakter 3D, animasi, interior kafe, area eksterior, peta multi-lantai, atau pipeline aset Blender.

## Standar Pipeline `games/blender`, Realisme Manusia & Aturan Mutlak 2 Tangan

### 1. Lokasi Blender & Output Aset
- Gunakan executable Blender yang tersedia di folder `games/blender` untuk seluruh pembuatan, perbaikan rig, animasi, dan ekspor aset 3D ke `.glb`.
- Jangan menghasilkan aset 3D primitif/kotak kasar sebagai hasil akhir bila diminta aset Blender.

### 2. Strict Anti-Roblox & Kualitas Hiper-Realistis
- **DILARANG KERAS gaya Roblox:** Tidak boleh ada bentuk blocky, siluet kaku/kotak, proporsi mainan/voxel, atau shading plastik datar.
- **Lingkungan & Properti:** Proporsi arsitektur realistis, bevel/siluet detail, tekstur PBR lengkap (Albedo, Normal, Roughness, Metallic), serta pencahayaan/kedalaman realistis sekelas **GTA VI / PUBG**.
- **Karakter & NPC:** Proporsi tubuh manusia nyata (kepala, leher, bahu, torso, lengan, jari, kaki proporsional), lipatan pakaian natural, detail wajah/rambut realistis, dan shading sekelas **Monster Hunter Outlanders** sambil tetap mematuhi budget performa mobile Android.

### 3. Animasi Halus & Aturan Mutlak 2 Tangan
- **Smooth Motion:** Gunakan interpolasi kurva animasi yang mulus (ease-in/ease-out) serta blend time pada `AnimationTree` / `AnimationPlayer` agar transisi antar-pose (idle, jalan, meracik, pegang gelas, kasih pesanan, ngobrol) mengalir natural seperti gerakan manusia asli.
- **Hanya 2 Tangan (1 Kiri, 1 Kanan):**
  - Pastikan rig dan hierarki scene karakter hanya merender **tepat 2 tangan**.
  - Saat berpindah mode kamera (`FPP`, `SPP`, `TPP`), pastikan tidak pernah terjadi duplikasi tangan (misalnya mesh lengan FPP tampil bersamaan dengan lengan TPP). Hanya satu representasi tangan yang boleh terlihat pada satu waktu.
  - Setiap perubahan gerak tangan (mengambil cangkir, menuang kopi/susu, mengoperasikan mesin espresso, menyerahkan pesanan) wajib memiliki posisi grip/socket yang presisi, rotasi pergelangan/siku/bahu yang wajar secara anatomi, tanpa patah, melayang, atau menembus objek/tubuh.
  
## Baca Dokumentasi Terkait Terlebih Dahulu

- Model 3D & furnitur: `assets/models/README.md`
- Animasi karakter: `assets/animations/README.md`
- Tekstur & material: `assets/textures/README.md`

## Aturan Wajib

1. **Pertahankan Fallback Geometri Prosedural**:
   - File `.glb` dan `.blend` di `assets/models/` di-ignore Git dan bersifat opsional.
   - Kode di `scripts/cafe_environment.gd` dan `scripts/exterior_complex.gd` **wajib** selalu menyediakan geometri prosedural fallback jika file `.glb` tidak tersedia.
2. **Patuhi 3D Physics Layers (`project.godot`)**:
   - Layer 1: `Player`
   - Layer 2: `Customers`
   - Layer 3: `Walls`
   - Layer 4: `CeilingRoof`
   - Layer 5: `Furniture`
   - Pastikan tangga memakai collision miring agar karakter tidak tersangkut antar-flight, dan kursi mendukung toggle collision saat duduk (`_set_chair_collision_disabled`).
3. **Sinkronkan Zona & Peta (`CafeMap`)**:
   - Jika menambah zona/area baru di interior/eksterior, daftarkan koordinatnya di `ZONE_DESTINATIONS` (`scripts/game_manager.gd`) dan perbarui `CafeMap` di `scripts/hud.gd` (lantai dasar, mezzanine, atau outdoor).
4. **Lisensi & File `.uid`**:
   - Gunakan hanya aset berlisensi kompatibel (seperti Quaternius CC0 di `assets/models/characters/`).
   - Jangan menghapus berkas `LICENSE-*.txt` atau file `.import`/`.uid` yang masih dipakai.

## Regenerasi Aset Blender (Opsional)

```powershell
blender --background --python art/cafe/build_cafe_furniture.py
blender --background --python art/cafe/build_furniture.py
```

## Validasi

```powershell
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://verification/coffee_shop/test_character_models.gd
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://verification/coffee_shop/test_world_zones.gd
```
