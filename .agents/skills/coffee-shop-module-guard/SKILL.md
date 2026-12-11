---
name: coffee-shop-module-guard
description: Mengunci modul mobile_apps/roleplay/modules/coffee_shop agar perubahan hanya menyentuh hal yang diminta user, tidak merusak fitur existing, terverifikasi lewat verification/coffee_shop, dan selalu ditutup dengan build APK + run di Android Emulator.
---

# Skill: Coffee Shop Module Guard

## Kapan Digunakan
Wajib diaktifkan setiap kali menerima instruksi yang berkaitan dengan `mobile_apps\roleplay\modules\coffee_shop`, sinkronisasi profil/saldo kedai, NPC/pelanggan kedai, atau perbaikan bug di area Coffee Shop.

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