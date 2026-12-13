---
name: coffee-shop-module-guard
description: Temukan kode, scene, UI, aset, dan tes Coffee Shop di Roleplay serta lindungi baseline gameplay, progres kedai, dan integrasinya saat mengerjakan perubahan.
---

# Skill: Coffee Shop Module Guard

## Kapan Digunakan
Wajib diaktifkan setiap kali menerima instruksi yang berkaitan dengan `mobile_apps\roleplay\modules\coffee_shop`, sinkronisasi profil/saldo kedai, NPC/pelanggan kedai, atau perbaikan bug di area Coffee Shop.

## Peta Proyek

Semua jalur berikut relatif terhadap root `mobile_apps/roleplay`.

| Lokasi | Isi |
| --- | --- |
| `modules/coffee_shop/scripts/` | `game_manager.gd` mengelola resep, stasiun, antrean, dan state kedai. `customer_ai.gd` dan `customer_dialogue_bank.gd` menangani pelanggan. `pos_2026_system.gd` menangani transaksi. |
| `modules/coffee_shop/scenes/` | `main_cafe.tscn` dan scene karakter kedai. |
| `modules/coffee_shop/ui/` | Scene HUD dan layar khusus kedai dengan logika di `scripts/hud.gd` dan `scripts/start_screen.gd`. |
| `modules/coffee_shop/assets/` | Model, tekstur, ikon, branding, dan dokumentasi animasi kedai. |
| `verification/coffee_shop/` | Skrip verifikasi dan regresi khusus kedai. Perubahan gameplay, scene, UI, dan aset dilakukan di `modules/coffee_shop/`. |
| `global/`, `interface/`, `avatar/`, `world/` | Navigasi, state pemain, HUD dan pengaturan bersama, avatar, serta dunia Roleplay yang dipakai kedai. |

Roleplay memulai menu di `interface/main_menu.tscn`. `global/world_manager.gd` memuat `world/city.tscn`, yang memasang `modules/coffee_shop/scenes/main_cafe.tscn` di distrik yang sama sebagai gedung sebenarnya. `world/city.gd` mengaktifkan HUD kerja saat avatar masuk dalam shift aktif. Koordinat checkpoint kedai memakai koordinat global di distrik. Checkpoint kota tetap memakai koordinat lokal kota agar save lama kompatibel.

Alur Bu Ratna dan akses lift Manager ada di `world/bartender_orientation.gd`. Shift dan progres tiga pesanan panduan tersimpan di `global/player_state.gd`. Rute kedatangan dari jalan kota ada di `world/coffee_arrivals.gd` dan serah terima pelanggan memakai `GameManager.register_customer()` yang sudah ada. Seluruh runtime dan build Roleplay berasal dari proyek `roleplay`. Proyek standalone lama `mobile_apps/coffee_shop_simulator` tetap read-only.

Titik Bu Ratna pada pagi hari dan untuk perekrutan berada di dalam lobi di sisi pintu Academy. Lift Pengunjung di `modules/coffee_shop/scripts/public_access.gd` melayani B1, lobi, lantai dua, dan lantai tiga lewat jalur umum ke rooftop. Alur kontrak tetap memakai lift Manager dari lantai dua. Akses ruang staf memakai tangga dan pintu dengan kontrak aktif. Pertahankan ruang depan kedai terbuka saat mengubah interior.

## 1. Aturan Kunci Scope (Strict Minimal-Diff)
1. **Daftar File Sebelum Edit:** Tentukan file spesifik yang memang perlu diubah untuk menjawab prompt user. Dilarang membuka dan memodifikasi file lain di luar daftar tersebut.
2. **Dilarang Sentuh yang Tidak Dibahas:**
   - Jangan ubah layout UI/UX, posisi tombol, font, atau desain layar kasir jika user tidak meminta ubah UI.
   - Jangan ubah resep minuman, daftar harga, dialog pelanggan, atau alur kontrak **Bu Ratna** jika tidak diminta.
   - Jangan ubah scene/script global di luar `modules/coffee_shop` kecuali ada kontrak integrasi yang eksplisit dibahas.
   - Jangan sentuh folder `C:\Data\Project\Game\mobile_apps\coffee_shop_simulator`.
3. **Pertahankan Struktur Godot:** Jangan rename node `.tscn`, jangan ubah nama `signal` existing, dan jangan hapus file `.uid`.

## 2. Guardrail Integrasi Cloud & Data
- Saat menghubungkan profil Roleplay dengan progres/saldo Coffee Shop:
  - Pastikan endpoint `/health`, checkpoint lokasi (`city_district`, `coffee_shop_district`), kontrak Bartender, dan XP Bartender tetap bekerja tanpa regresi.
  - Petakan uang kedai ke field yang sesuai (`cash`) tanpa menimpa field `balance` secara tidak sah.
  - Semua request API wajib asinkron (`HTTPRequest`) dengan fallback aman ke state lokal bila jaringan bermasalah.

## 3. Verifikasi Role, Build APK & Run Android Emulator (Wajib)
Jangan anggap pekerjaan selesai sebelum semua langkah ini lolos:
1. Cek `git status` dan `git diff --stat`: pastikan hanya file dalam scope yang berubah.
2. Jalankan test verifikasi khusus Coffee Shop di `mobile_apps\roleplay\verification\coffee_shop` dan jalankan `.\verify.ps1`.
3. Build APK terbaru menggunakan `.\build_android.ps1`.
4. Install dan jalankan APK di **Android Emulator**:
   - Pastikan aplikasi terbuka tanpa crash dan log bersih dari error fatal.
   - Uji fitur yang diubah (misalnya transaksi + cold restart -> klik **Lanjutkan** -> cek posisi checkpoint & saldo tetap tersimpan).
