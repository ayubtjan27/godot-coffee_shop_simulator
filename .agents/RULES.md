# Aturan workspace Roleplay

- Kerjakan perubahan produk hanya di `C:\Data\Project\Game\mobile_apps\roleplay`. `coffee_shop_simulator` selalu read-only. Salin atau baca sumbernya. Jalankan Godot, Blender yang menyimpan berkas, build, dan test hanya terhadap salinan Roleplay.
- Jangan buat folder bernama docker, backend, flutter, ver2, tools, atau database. Infrastruktur server berada di luar proyek ini. Baca skema bersama hanya bila relevan. Jangan ubah skema, kredensial, layanan, atau penandatanganan.
- Kerjakan hanya fitur yang diminta. Jangan membuat job lain, layar tambahan, integrasi, atau proposal fitur tanpa arahan pengguna.
- Roleplay memiliki menu, navigasi, state pemain, avatar, kamera, dan pengelola zona bersama. Coffee Shop berada di `modules/coffee_shop`. Pertahankan UI, resep, dialog, antrean, kasir, lisensi, dan UID dari sumber.
- Gunakan typed GDScript, snake_case untuk file dan fungsi, PascalCase untuk node, dan sinyal untuk perubahan state. Simpan Player Level global terpisah dari Bartender Level.
- Gunakan aset Blender GLB untuk lingkungan baru. Pertahankan skala manusia dan arsitektur, material PBR, collision sederhana, dan budget render mobile.

