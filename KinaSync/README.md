# Kina Sync

A small Windows program that carries your Kina progress between your PCs.

WoW doesn't let addons read files, so each PC only sees its own saved data. Kina keeps a small
copy of your progress in `Kina_Sync.lua` (the Kina_Sync folder that comes with Kina). Kina Sync
moves that copy through a cloud folder you already sync (Google Drive, OneDrive or Dropbox), in a "KinaSync" folder there, and
Kina merges the other PC's copy when you log in.

## Install (on both PCs)
1. Download `KinaSync.exe` from this repo's Releases page and put it somewhere it can stay
   (for example `Documents\Kina Sync`).
2. Run it. Windows may say it's an unrecognized app: **More info > Run anyway**.
3. Confirm your WoW folder and your cloud folder. Pick the **same** cloud folder on both PCs.

It starts with Windows and works quietly. Run it again to see when it last synced or to turn it off.

## What it does, and doesn't
- Works only while WoW is closed.
- Touches only `Kina_Sync.lua` in your WoW account's SavedVariables folder. Never `Kina.lua`.
- Each PC writes only its own file in the cloud folder; the last 10 versions are kept in `backup`.
- Skips half-uploaded files. Kina itself checks every copy's checksum and only ever raises
  numbers or adds what's missing; `/kina sync undo` in game takes back the last merge.

## Build
`GOOS=windows GOARCH=amd64 go build -trimpath -ldflags "-H=windowsgui -s -w" -o KinaSync.exe .`
