# project-1 — BLAIR Paranormal Investigation (MVP)

Duplicate MVP bergaya game horror investigasi **Blair** di Roblox, dibangun dengan struktur modular **Rojo + GitHub** dan 100% aset gratis (*ProSoundEffects*, *APM Music*, dan *PBR Silver Firs* oleh Letaij).

## Struktur Folder
```text
project-1/
├── default.project.json
├── src/
│   ├── shared/
│   │   ├── Config/
│   │   │   ├── GameConfig.luau        # Durasi ronde, sanity, hunt, stamina, & audio ID gratis
│   │   │   ├── EvidenceConfig.luau    # 7 tipe bukti otentik Blair
│   │   │   ├── GhostConfig.luau       # 8 profil hantu unik (Demon, Revenant, Spirit, Shade, Mare, Lament, Nook, Faejkur)
│   │   │   └── EquipmentConfig.luau   # 9 alat investigasi
│   │   └── Net/
│   │       └── Remotes.luau           # Registry terpusat RemoteEvent
│   ├── server/
│   │   ├── init.server.luau           # Server bootstrapper
│   │   └── Services/
│   │       ├── WorldBuilderService.luau  # Rumah berhantu 8 ruangan + Van Investigasi + Hutan PBR
│   │       ├── SanityService.luau        # Pelacak Sanity per pemain & layar monitor Van
│   │       ├── EquipmentService.luau     # Rak alat Van, senter/UV, buku tulis hantu, Sanity Soda
│   │       ├── GhostAIService.luau       # Ruang favorit, 7 bukti, interaksi ruangan, & Hunt AI (LOS)
│   │       └── RoundService.luau         # Siklus kontrak, penilaian tebakan, hadiah Cash, & auto-reset
│   └── client/
│       ├── init.client.luau           # Client bootstrapper
│       └── Controllers/
│           ├── AtmosphereController.luau # Vignette Hunt, audio detak jantung, napas beku, & Sprint berstamina
│           ├── EquipmentController.luau  # Readout EMF 5-LED, Thermometer °C, Spirit Box, UV, Night Vision, SLS
│           └── JournalUIController.luau  # Jurnal Investigasi [J] dengan auto-filter hantu & laporan hasil
```

## Kontrol Utama
- **`E`** — Ambil alat di Van / Buka-tutup pintu / Nyalakan saklar lampu / Keypad Keberangkatan
- **`F` / Klik Kiri** — Aktifkan alat yang sedang dipegang (Senter, UV, Spirit Box, Video Cam Night Vision, SLS, Letakkan Buku, Minum Soda)
- **`J`** — Buka/tutup Jurnal Investigasi (centang bukti → otomatis menyaring kandidat hantu → pilih tebakan)
- **`Shift + WASD`** — Sprint (menggunakan bar stamina)

## Menjalankan Rojo & GitHub Sync
```powershell
rojo serve
git add .
git commit -m "Update Blair MVP"
git push
```
