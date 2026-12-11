# Aturan Workspace Roleplay (Strict Non-Destructive Mode)

## 1. Batas Workspace & Proteksi Kode Existing
- Kerjakan perubahan game hanya di `C:\Data\Project\Game\mobile_apps\roleplay` (file backend/API di luar folder ini hanya boleh disentuh bila secara eksplisit diminta pada task sinkronisasi cloud). Folder `C:\Data\Project\Game\mobile_apps\coffee_shop_simulator` selalu **READ-ONLY** (hanya boleh dibaca/disalin, dilarang diubah atau dihapus).
- **DILARANG mengubah fitur, file, scene, UI, aset, atau logika yang sudah berjalan dan tidak sedang dibahas.**
- **DILARANG refactor, cleanup, rename, atau menambah "improvement" di luar permintaan eksplisit user.**
- Jika menemukan bug di luar scope task saat ini, jangan langsung diubah; laporkan saja di ringkasan akhir.
- Sebelum mengakhiri task, wajib cek `git status` dan `git diff --stat`. Kembalikan file mana pun yang berubah di luar scope.
- Jangan membuat folder bernama `docker`, `backend`, `flutter`, `ver2`, `tools`, atau `database` di dalam `roleplay`. Infrastruktur server berada di luar proyek ini. Jangan mengubah skema, kredensial, layanan, atau keystore/signing tanpa izin eksplisit.

## 2. Kunci Modul `modules/coffee_shop`
- Roleplay memiliki menu utama, navigasi, state pemain, avatar terpusat, kamera global, dan pengelola zona di root project.
- Modul Coffee Shop berada di `mobile_apps\roleplay\modules\coffee_shop`.
- Pertahankan 100% utuh fitur baseline yang sudah terverifikasi: UI/UX kedai, resep & stasiun racik, dialog pelanggan, antrean pesanan, kasir, dialog kontrak Bartender Bu Ratna, sinkronisasi Neon & checkpoint lokasi, file `.uid`, dan berkas lisensi.
- Perubahan di `modules/coffee_shop` wajib **minimal-diff / additive** — jangan menulis ulang script gameplay yang sudah berjalan normal.
- Verifikasi tiap role berada di `mobile_apps\roleplay\verification\<nama_role>` (untuk Coffee Shop: `mobile_apps\roleplay\verification\coffee_shop`).

## 3. Standar Coding & Data
- Gunakan typed GDScript, `snake_case` untuk file/fungsi/variabel/signal, `PascalCase` untuk node/`class_name`, dan `signal` untuk perubahan state.
- Pisahkan `Player Level` (global Roleplay) dari `Bartender Level` (level pekerjaan).
- Jangan tinggalkan komentar meta AI di dalam source code.

## 4. Standar 3D Blender, Realisme & Anatomi 2 Tangan (WAJIB)
- Semua pembuatan dan modifikasi aset 3D wajib menggunakan Blender yang berada di `games/blender` lalu diekspor ke `.glb`.
- **STRICT ANTI-ROBLOX:** Dilarang keras membuat karakter, bangunan, furnitur, atau lingkungan bergaya kotak/blocky/voxel/mainan seperti Roblox.
- **Standar Visual Hiper-Realistis:** Lingkungan dan bangunan harus memiliki proporsi arsitektur nyata, pencahayaan/kedalaman atmosfer realistis, dan material PBR setara **GTA VI / PUBG**. Karakter/avatar dan NPC harus memiliki proporsi anatomi, detail kulit/wajah/pakaian, dan shading realistis menyerupai manusia nyata setara **Monster Hunter Outlanders**.
- **Animasi Halus (Smooth Motion):** Seluruh transisi gerakan (idle, berjalan, interaksi, meracik, menyerahkan pesanan, perpindahan kamera) wajib halus tanpa patah/snap kasar.
- **Aturan Mutlak 2 Tangan:** Karakter manusia **hanya boleh memiliki tepat 2 tangan (1 kiri, 1 kanan)**. Dilarang muncul tangan ganda, tangan melayang, atau overlap antara mesh tangan FPP dan mesh tubuh TPP/SPP. Setiap perubahan gerak tangan (memegang gelas, menuang, menekan mesin, berinteraksi) wajib melalui rig/IK yang presisi, menyatu alami dengan lengan dan bahu, serta bebas clipping.

## 5. Wajib Build APK & Run di Android Emulator
- **Setiap kali selesai mengerjakan perubahan apa pun**, wajib:
  1. Menjalankan `.\verify.ps1` (atau `.\verify.ps1 -CheckCloud` jika terkait cloud/API) dari root `mobile_apps\roleplay`.
  2. Mem-build, meng-install, dan langsung menjalankan APK di Android Emulator menggunakan `.\build_android.ps1 -Install`.
  3. Memastikan aplikasi `com.ayubtjan.roleplay` berjalan di Android Emulator tanpa error/crash saat runtime.

## 6. Protokol Multi-Agent Handoff (Wajib Saat Mulai & Selesai)
- **Sebelum mulai bekerja:** Wajib baca `.agents/HANDOFF.md` dan jalankan `git status -s` untuk melihat pekerjaan WIP dari agent sebelumnya. Dilarang membatalkan atau menulis ulang WIP agent sebelumnya kecuali memang error/di luar scope.
- **Sebelum selesai / saat berhenti:** Wajib perbarui `.agents/HANDOFF.md` dengan ringkasan singkat: status task, daftar file yang disentuh, status build APK/emulator, dan langkah persis berikutnya agar agent selanjutnya bisa langsung meneruskan tanpa mengulang dari awal.