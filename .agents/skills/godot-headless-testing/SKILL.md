---
name: godot-headless-testing
description: >-
  Run and author headless Godot 4.7 verification tests for Coffee Shop Simulator.
  Use when modifying GDScript files, scenes, UI layouts, or debugging failing tests.
---

# Godot Headless Testing

Untuk salinan modul Roleplay, gunakan skill ini setiap kali mengubah script GDScript, scene `.tscn`, atau UI untuk memverifikasi proyek secara headless menggunakan Godot Console 4.7.

## Prasyarat & Lokasi Executable

- Executable lokal Windows: `C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe`
- Runner utama: `verify.ps1` (otomatis menjalankan `--import --quit` lalu seluruh test suite utama).
- Karena `C:\Data\Project\Game\godot` berada di luar direktori workspace, jalankan perintah PowerShell terkait dengan `BypassSandbox: true`.

## Langkah Eksekusi

1. **Jalankan Full Test Suite** setelah perubahan besar atau lintas modul:
   ```powershell
   .\verify.ps1
   ```
2. **Jalankan Test Spesifik** untuk iterasi cepat sesuai area yang diubah:
   - Start screen & menu Cloud: `res://verification/coffee_shop/test_start_screen.gd`
   - Model karakter 3D, seragam & animasi: `res://verification/coffee_shop/test_character_models.gd`
   - Pergerakan & fisika barista: `res://verification/coffee_shop/test_barista_movement.gd`
   - Navigasi stasiun & tangga: `res://verification/coffee_shop/test_barista_navigation.gd`
   - Alur racikan & pickup: `res://verification/coffee_shop/test_pickup_flow.gd`
   - Antrean & AI pelanggan: `res://verification/coffee_shop/test_customer_queue.gd`
   - Layout HUD & viewport 1600x900: `res://verification/coffee_shop/test_hud_layout.gd`
   - Upgrade & sistem terintegrasi: `res://verification/coffee_shop/test_comprehensive_upgrade.gd`
   - Cloud API & zona dunia: `res://verification/coffee_shop/test_cloud_api.gd`, `res://verification/coffee_shop/test_world_zones.gd`

   Contoh perintah:
   ```powershell
   & "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://verification/coffee_shop/test_pickup_flow.gd
   ```
3. **Import Resource Baru**: Jika menambah aset, scene, atau script baru, jalankan import terlebih dahulu:
   ```powershell
   & "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --editor --path . --import --quit
   ```

## Menambah Test Headless Baru

- Buat file `verification/coffee_shop/test_<nama_fitur>.gd` dengan `extends SceneTree`.
- Gunakan typed GDScript, verifikasi state/node dengan `assert` atau exit code non-zero (`quit(1)`) saat gagal, dan akhiri dengan `quit(0)` saat seluruh pengecekan lulus.
- Jangan meninggalkan file sementara atau script debug (`tmp_*.gd`) di `tools/`.

## Validasi

- Pastikan exit code `0` dan tidak ada `SCRIPT ERROR` atau `Parse Error` pada output headless Godot.
