# Special Avatars — Standar Rig, Bone & Pipeline AccuRIG / MPFB2 + Rigify

Dokumen ini menjelaskan arsitektur 5 Special Avatar untuk Prolog 1 Bulan & Dunia Global Roleplay, serta panduan penukaran langsung (hot-swap) file `.glb` bila model kepala/tubuh dipoles ulang secara manual di Blender atau **ActorCore AccuRIG**.

## 1. Lokasi File

| Jenis | Direktori | Berkas |
| --- | --- | --- |
| Script Builder Blender 5.3 | `art/special_avatar/build_special_avatars.py` | Generator otomatis 5 Special Avatar |
| Sumber `.blend` (di-ignore Godot via `.gdignore`) | `art/special_avatar/source/` | `ayub_tjan.blend`, `balto.blend`, `dr_rio.blend`, `mom_illa.blend`, `sara_gabriella.blend` |
| Runtime `.glb` Godot 4.7 | `avatar/special_avatars/` | `ayub_tjan.glb`, `balto.glb`, `dr_rio.glb`, `mom_illa.glb`, `sara_gabriella.glb` |
| Referensi Foto | `C:\Data\Project\Game\material\specialAvatar\` | `ayubTjan\`, `Balto\`, `Dr.Rio\`, `MomIlla\`, `SaraGabriella\` |

Regenerasi seluruh Special Avatar menggunakan Blender 5.3:
```powershell
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python-exit-code 1 --python art/special_avatar/build_special_avatars.py
```

## 2. Spesifikasi 5 Special Avatar

1. **Ayub Tjan (`ayub_tjan.glb`)** — Protagonis utama selama Fase 1 Prolog (`prologue_ayub`, Hari 1–30), penghuni kosan Kamar 101. Dibangun dengan MPFB2 + Rigify Humanoid, kaos putih bersih, sling bag hitam, celana chino hitam, jam tangan, dan sneakers putih-krem.
2. **Balto (`balto.glb`)** — Anjing peliharaan mixed-breed putih-cokelat chestnut dengan kalung toska-oranye dan medali kuningan `BALTO`. Dibangun dengan mesh organik subdivisi halus + tekstur PBR serat bulu + **Rigify Quadruped (`animals.wolf`)**. Selalu menemani Sara membeli kopi dan duduk bersamanya di taman tiap pagi & sore.
3. **Dr. Rio (`dr_rio.glb`)** — Ayah Sara (keturunan Ambon + Belanda, Dokter Senior). Dibangun dengan MPFB2 + Rigify Humanoid, rambut perak rapi, kemeja putih, dasi navy, jas dokter putih, stetoskop medis, ID badge dokter, celana bahan abu arang, dan pantofel cokelat.
4. **Mom Illa (`mom_illa.glb`)** — Ibu Sara (keturunan Ambon + Belanda, Ibu Rumah Tangga & Pelayan Gereja bagian Usher/Dekorasi). Dibangun dengan MPFB2 + Rigify Humanoid, blazer brokat marun-emas, blus gading, kalung salib emas, pin Usher, gelang giok, dan celana bahan hitam elegan.
5. **Sara Gabriella (`sara_gabriella.glb`)** — Usia 30, keturunan Ambon + Belanda ("Latina Ambon"), diplomat/staf Kedutaan Brazil untuk ASEAN di Jakarta. Dibangun dengan MPFB2 + Rigify Humanoid, rambut sebahu hitam bergelombang, kacamata bulat tortoiseshell, blazer abu arang tailored, lanyard ID Kedutaan/ASEAN, dan celana bahan hitam.

## 3. Standar Skala, Orientasi & Aturan Mutlak 2 Tangan

- **Skala Dunia Nyata (1:1 Meter):**
  - Manusia: tinggi `1.62 m – 1.80 m`, telapak kaki menyentuh `Y = 0.0` (`Z = 0.0` di Blender).
  - Balto: tinggi puncak kepala `~0.52 m`, telapak kaki menyentuh `Y = 0.0`.
  - Loader `avatar/special_avatar_loader.gd` otomatis menormalisasi skala AABB saat runtime, sehingga model hasil ekspor Blender (1:1 m) maupun AccuRIG (1:1 m atau cm yang dikonversi glTF) langsung berdiri proporsional tanpa melayang atau tenggelam.
- **Orientasi Hadap:** Menghadap **`-Y` di Blender** (terekspor sebagai **`+Z` di Godot 4.7**).
- **Aturan Mutlak 2 Tangan:** Setiap karakter manusia wajib hanya memiliki tepat 2 tangan (1 kiri, 1 kanan) pada mesh tubuh. Jangan menyertakan mesh lengan FPP terpisah di dalam `.glb` karakter.

## 4. Standar Bone & Kompatibilitas Hot-Swap AccuRIG

Controller Godot (`avatar/roleplay_avatar.gd` dan `avatar/special_avatar_loader.gd`) mendukung **3 konvensi penamaan bone sekaligus** tanpa perlu mengubah scene Godot bila `.glb` ditukar dengan hasil **AccuRIG** (`C:\Data\Project\Game\AccuRIG`):

| Socket / Fungsi | Rigify (`MPFB2 + Rigify`) | ActorCore AccuRIG (`CC_Base` / Unity / UE) | Legacy Roleplay |
| --- | --- | --- | --- |
| Dada / Backpack (`Torso`) | `DEF-spine.003`, `DEF-spine.002` | `CC_Base_Spine02`, `Spine2`, `UpperChest`, `spine_03` | `Torso` |
| Kepala / Kamera FPP (`Head`) | `DEF-spine.006`, `head` | `CC_Base_Head`, `Head`, `head` | `Head` |
| Tangan Kanan (`RightHand`) | `DEF-hand.R`, `hand.R` | `CC_Base_R_Hand`, `RightHand`, `hand_r` | `Palm.R` |
| Jari Tengah Kanan (`MiddleHandR`) | `DEF-f_middle.01.R` | `CC_Base_R_Mid1`, `RightHandMiddle1`, `middle_01_r` | `MiddleHand.R` |
| Tangan Kiri (`LeftHand`) | `DEF-hand.L`, `hand.L` | `CC_Base_L_Hand`, `LeftHand`, `hand_l` | `Palm.L` |

### Langkah Hot-Swap Menggunakan AccuRIG (Opsional Manual oleh User)
1. Buka **AccuRIG** (`C:\Data\Project\Game\AccuRIG`), muat mesh karakter humanoid statis (`.obj` / `.fbx`), pasangkan titik sendi tubuh & jari, lalu ekspor ke `.fbx` / `.glb` (pilih profil *Blender / Original / Unreal / Unity*).
2. Buka di Blender 5.3, pastikan karakter menghadap `-Y`, kaki di `Z = 0`, dan beri nama klip animasi minimal:
   - `HumanArmature|Man_Idle` (atau `Idle`)
   - `HumanArmature|Man_Walk` (atau `Walk`)
   - `HumanArmature|Man_Run` (atau `Run`)
   - `HumanArmature|Man_Sitting` (atau `Sitting`)
   *(Loader `special_avatar_loader.gd` otomatis memetakan nama klip `Idle` / `Walk` / `Run` / `Sit` ke nama klip standar `HumanArmature|Man_*` bila belum memakai prefix `HumanArmature|`!)*
3. Ekspor ke `avatar/special_avatars/<nama_karakter>.glb` dengan **Deform Bones Only** aktif. Godot otomatis mengimpor ulang tanpa merusak scene atau referensi script.
