# project-1

Roblox Studio project managed with **Rojo** and **GitHub**.

## Struktur Folder
- `default.project.json` — Pemetaan struktur project Rojo ke Roblox Studio DataModel.
- `src/server/` — Server scripts (`ServerScriptService.Server`).
- `src/client/` — Client LocalScripts (`StarterPlayer.StarterPlayerScripts.Client`).
- `src/shared/` — Shared ModuleScripts (`ReplicatedStorage.Shared`).

## Cara Sinkronisasi dengan Roblox Studio (Rojo)
1. Jalankan Rojo live-sync server di folder project ini:
   ```powershell
   rojo serve
   ```
2. Buka Roblox Studio, buka tab **Plugins** → klik **Rojo** → klik **Connect** (port default `34872`).
3. Setiap perubahan file `.luau` di folder `src/` akan langsung tersinkron ke Roblox Studio secara *real-time*.

## Build File Place (`.rbxl`)
```powershell
rojo build -o project-1.rbxl
```

## Simpan Perubahan ke GitHub
```powershell
git add .
git commit -m "Update gameplay scripts"
git push
```
