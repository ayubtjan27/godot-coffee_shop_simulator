# Aset kendaraan

Simpan model GLB tiap kendaraan dalam folder tersendiri.

| Jenis | Lokasi |
| --- | --- |
| Motor | `motorcycles/<nama_model>/` |
| Mobil | `cars/<nama_model>/` |
| Sepeda | `bicycles/<nama_model>/` |

Motor pertama ada di `motorcycles/city_scooter`. `scooter.glb` memuat motor dengan dua pivot roda. `rider.glb` memuat pengendara berhelm yang bisa dipasang saat motor dipakai NPC. Sumber Blender ada di `art/vehicle/build_city_scooter.py`.

Gunakan skala meter, origin di permukaan jalan, dan arah depan (+Z) di Godot. Pisahkan roda sebagai node berporos lokal (X). Buat model pengendara dan animasinya sebagai aset pendamping agar model kendaraan bisa dipakai kembali.

Jalankan `.\build_android.ps1 -RebuildAssets -Install` dari folder Roleplay untuk regenerasi, impor Godot, dan uji di emulator.
