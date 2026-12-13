# Aset Dormitory (Kosan 4 Lantai), Komplek Perumahan & Koridor Tol Layang

Folder `assets/dormitory/` menyimpan aset `.glb` runtime untuk kawasan belakang Coffee Shop → Jalan Luar Tol Layang → Komplek Perumahan Griya Galaxy (50–100 rumah) → Gedung Kosan 4 Lantai (60 kamar + Rooftop Jemuran).

## 1. Sumber Blender & Regenerasi

- **Script Builder Blender 5.3:** `art/dormitory/build_dormitory_assets.py`
- **Sumber `.blend`:** `art/dormitory/source/` (di-ignore oleh Godot melalui `.gdignore`)
- **Perintah Regenerasi:**
  ```powershell
  & "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python-exit-code 1 --python art/dormitory/build_dormitory_assets.py
  ```

## 2. Daftar Berkas `.glb` Runtime di `assets/dormitory/`

| Berkas | Isi & Fungsi |
| --- | --- |
| `viaduct_corridor.glb` | Rute jalan penghubung dari belakang/luar Coffee Shop mengarah ke kiri menuju jalan luar ber-Tol Layang (tiang pier pita merah-putih, box girder, parapet, guardrail, kerb hitam-putih, pohon tropis), lalu belok kanan ±200 meter beserta gerbang & jalan blok Komplek Perumahan di sisi kiri jalan. |
| `dormitory_building.glb` | Gedung Kosan 4 Lantai: Lantai 1–3 masing-masing 20 kamar (total 60 kamar `101–320`), koridor lebar 2.8 m, tangga ramp collision mulus anti-nyangkut, parkir motor kosan, interior lengkap Kamar Ayub Tjan (`101`: kasur, lemari, meja, kursi, lampu meja), dan Lantai 4 Rooftop (area cuci, rak jemuran pakaian realistis, pagar pengaman, bangku santai menghadap komplek & tol layang). |
| `dormitory_room_door.glb` | Daun pintu kayu interaktif Kamar 101 Ayub Tjan dengan pivot engsel di tepi kusen untuk animasi buka-tutup halus. |
| `house_variants.glb` | 8 variasi rumah tapak khas Indonesia (`HouseVariant_0` s/d `HouseVariant_7`) dengan material PBR untuk di-instansikan efisien menjadi 76 rumah (50–100 rumah) melalui `MultiMeshInstance3D` di `world/dormitory_district.gd`. |

## 3. Tata Koordinat Dunia (`City-Local` / Peta Galaxy)

- **Titik Awal Rute Belakang Coffee Shop:** `(40.0, 0.0, -95.0)` — sepenuhnya di luar zona parkir belakang & jalur kendaraan Coffee Shop (`z >= -90.5`).
- **Tikungan Jalan Luar Tol Layang (Belok Kanan):** `(-50.0, 0.0, -105.0)`
- **Bentang Jalan Luar Tol Layang (±200 m):** `x = -50.0`, `z = -105.0` hingga `z = -315.0` (panjang lurus `210 m`), dengan Viaduct Tol Layang membentang di sisi kanan (`x = -39.5`) dan Komplek Perumahan di sebelah kiri jalan (`x < -56.0`).
- **Gerbang Utama Komplek Perumahan:** `(-58.0, 0.0, -195.0)`
- **Gedung Kosan 4 Lantai:** Berpusat di `(-92.0, 0.0, -195.0)`, dengan Kamar 101 Ayub Tjan di lantai dasar sayap depan (`(-87.4, 0.16, -187.4)`).
