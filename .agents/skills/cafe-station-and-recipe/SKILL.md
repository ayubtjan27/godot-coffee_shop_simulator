---
name: cafe-station-and-recipe
description: >-
  Add or modify coffee recipes, barista brewing stations, pickup flow, and POS 2026
  transactions in Coffee Shop Simulator. Use when changing drink recipes, station
  interactions, customer orders, or HUD brewing panels.
---

# Cafe Station, Recipe & Pickup Flow

Gunakan skill ini saat menambah/mengubah resep minuman, stasiun racikan barista, alur pickup pelanggan, atau pencatatan transaksi POS 2026.

## File Terkait

- `scripts/game_manager.gd` : Pusat `STATION_POSITIONS`, `STATION_LABELS`, `STATION_ROLES`, definisi resep, stok bahan, antrean tiket, dan sinyal (`order_changed`, `state_changed`, `pickup_called`, `pos_updated`, `station_mechanic_triggered`).
- `scripts/barista.gd` : Animasi tangan/alat FPP, tampilan gelas (`_build_held_cup`, `_update_cup_appearance`), gestur stasiun (`play_barista_station_gesture`), dan auto-routing (`_route_to_target`).
- `scripts/hud.gd` : Panel racikan, popup stasiun, modal Akademi 5 langkah, panel pickup, dan UI aplikasi **POS 2026** (`_open_pos_2026_app`).
- `scripts/pos_2026_system.gd` : Siklus transaksi (`create_transaction`, `mark_brewing`, `sync_to_pickup`, `settle_transaction`, `expire_transaction`, `format_receipt`).
- `scripts/customer_ai.gd` : Pembuatan pesanan, balon pesanan, menunggu di meja pickup, dan penyelesaian transaksi.

## Langkah Implementasi

1. **Sinkronkan Data Stasiun di `GameManager`**:
   - Jika menambah atau memindahkan stasiun, perbarui `STATION_POSITIONS`, `STATION_LABELS`, dan `STATION_ROLES` secara konsisten.
   - Pastikan posisi fisik furnitur di `scripts/cafe_environment.gd` atau `scripts/exterior_complex.gd` sesuai dengan `STATION_POSITIONS`.
2. **Perbarui Resep & Stok**:
   - Gunakan typed GDScript dan emit `state_changed` / `order_changed` setelah mutasi state—hindari polling di `_process()`.
   - Pastikan stok bahan terhubung ke menu Shop (`start_screen.gd`) dan aplikasi Stok (`hud.gd`).
3. **Sinkronkan Visual Barista & HUD**:
   - Jika menambah bahan/opsi minuman baru (shot, sirup, susu, gula, es), perbarui `_update_cup_appearance` di `barista.gd` serta tombol/ikon di `hud.gd` agar ramah sentuh landscape (`1600x900`).
   - Pastikan transaksi tercatat ke `Pos2026System` dari pembuatan pesanan hingga penyelesaian di meja pickup.

## Validasi

Jalankan test headless berikut untuk memastikan alur racikan, antrean, navigasi, dan HUD tidak regresi:
```powershell
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://verification/coffee_shop/test_pickup_flow.gd
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://verification/coffee_shop/test_customer_queue.gd
& "C:\Data\Project\Game\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://verification/coffee_shop/test_barista_navigation.gd
```
