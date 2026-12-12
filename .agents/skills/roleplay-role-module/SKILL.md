---
name: roleplay-role-module
description: Panduan menambah modul pekerjaan baru ke Roleplay dengan penempatan gameplay dan tes, registrasi zona, progres pekerjaan, dan integrasi avatar global.
---

# Modul Pekerjaan Roleplay

Gunakan jalur relatif terhadap root `mobile_apps/roleplay`. Untuk pekerjaan baru seperti kurir, gunakan `modules/courier/` dan `verification/courier/`. Gunakan ID yang konsisten di modul, zona, state, dan API yang memang masuk cakupan.

| Lokasi | Isi |
| --- | --- |
| `modules/<role>/scripts/` | Controller dan aturan gameplay, kontrak, NPC, atau progres khusus pekerjaan. |
| `modules/<role>/scenes/` | Scene lokasi dan karakter khusus pekerjaan. |
| `modules/<role>/ui/` | Panel kerja atau dialog khusus pekerjaan. |
| `modules/<role>/assets/` | Model, tekstur, ikon, seragam, dan aksesori khusus pekerjaan. |
| `verification/<role>/` | Tes khusus pekerjaan. Tambahkan ke runner `verify.ps1` jika perlu dijalankan bersama suite proyek. |

## Hubungkan ke Roleplay

1. Periksa model zona di `global/world_manager.gd`. Hubungkan scene, syarat akses, titik kedatangan, dan jalan kembali. Untuk lokasi yang tersambung dengan jalan kota, lihat cara `world/city.gd` memasang scene Coffee Shop, memakai avatar yang sama, dan mengganti mode kerja di ambang lokasi. Perbarui alur `resume()` serta validasi checkpoint di `global/player_state.gd` jika pekerjaan memakai zona baru. Folder modul saja belum mendaftarkan role atau zona.
2. Pakai avatar bersama dari `avatar/avatar.tscn`, daftarkan lewat `WorldManager.attach_avatar()`, dan pakai HUD, kamera, serta kontrol bersama dari `avatar/` dan `interface/`. Untuk seragam dan aksesori, ikuti [Avatar Global](../roleplay-global-avatar/SKILL.md).
3. Jika role punya kontrak, level, atau XP, simpan progres per pekerjaan dan pertahankan Player Level sebagai progres global. Autoload `GameManager` saat ini menjalankan `modules/coffee_shop/scripts/game_manager.gd`. Taruh aturan pekerjaan baru di controller modulnya sendiri. Pastikan save lama dapat dimuat. Pertimbangkan backend dan skema Cloud hanya jika diminta untuk progres tersebut.
4. Uji masuk dan keluar, checkpoint serta `Lanjutkan`, state kontrak, dan pemisahan progres pemain dari progres pekerjaan sesuai scope. Gunakan [Coffee Shop Module Guard](../coffee-shop-module-guard/SKILL.md) jika perubahan menyentuh modul kedai.
