---
name: godot-3d-assets-and-environment
description: >-
  Modify 3D character models, animations, procedural cafe interior, exterior zones,
  physics layers, or optional Blender furniture assets. Use when working on 3D scenes,
  maps, seating, stairs, or character visuals.
---

# Godot 3D Assets & Environment

Gunakan skill ini saat mengubah model karakter 3D, animasi, interior kafe, area eksterior, peta multi-lantai, atau pipeline aset Blender.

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
