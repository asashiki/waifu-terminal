# AGENTS.md - Waifu Terminal Setup Guide for AI Agents

You are setting up a fully-themed Windows Terminal for the user:
**Catppuccin Mocha + Oh My Posh + anime wallpapers (random per tab) + fastfetch + zoxide + Terminal-Icons**.

Follow this guide top to bottom. Every script is idempotent - safe to re-run.
Do NOT improvise alternative install methods; the scripts encode hard-won fixes for
Windows Terminal quirks that naive approaches get wrong.

## Target machine assumptions

- Windows 10/11, non-admin user session (everything installs per-user)
- Windows Terminal installed (if missing: `winget install Microsoft.WindowsTerminal` first)
- Internet reachable (scripts have multi-source fallbacks)

## Execution order

Run each script with **Windows PowerShell 5.1** (`powershell.exe -NoProfile -ExecutionPolicy Bypass -File ...`)
unless noted. Working directory does not matter.

1. `scripts/00-preflight.ps1` - read-only checks. Report findings to the user before continuing.
2. `scripts/10-install.ps1` - installs components (PowerShell 7, Oh My Posh, fastfetch, zoxide,
   CaskaydiaCove NF font per-user, Terminal-Icons module). Multi-source fallbacks built in.
   **If PATH was modified, spawn a fresh shell before step 4** so new PATH entries are visible.
3. `scripts/20-apply-wt.ps1` - Windows Terminal appearance (scheme/font/acrylic/padding/tab theme/bg defaults).
4. `scripts/30-setup-slots.ps1` - registers 8 wallpaper-slot profiles + writes `wallpaper-slots.json`.
5. `scripts/40-apply-profile.ps1` - PowerShell 7 profile (prompt/icons/prediction/zoxide/fastfetch/wallpaper hook).
   Copies `config/mocha-plus.omp.json` and `config/fastfetch-config.jsonc` into `~/.config/`.
6. `scripts/55-pi-theme.ps1` - optional; applies the matching theme to the `pi` coding agent if `~/.pi` exists.
7. Seed wallpapers (see below), then verify.

## Wallpaper seeding (REQUIRED - images are user-supplied)

Ask the user for anime PNGs **with transparent backgrounds** (character cutouts work best).
Create `%USERPROFILE%\Pictures\terminal-wallpapers\` and save images there.
Then prime every slot once so first tabs already have images:

```powershell
$guids = Get-Content scripts\wallpaper-slots.json -Raw | ConvertFrom-Json
$i = 0
foreach ($g in $guids) {
    $env:WT_PROFILE_ID = $g
    & scripts\50-random-wallpaper.ps1
    $i++
}
```

The engine trims transparent edges, scales the character to ~70% height of a 1030x643
transparent canvas (bottom-right), and rotates slots so every new tab gets its own picture.

## Verification checklist

- `pwsh -NoLogo` starts; prompt shows two-line mocha-plus theme (OS icon + path + git + clock + arrow)
- fastfetch prints once per new tab (only inside Windows Terminal)
- `Get-Command z, fastfetch, oh-my-posh` all resolve
- New WT tabs: default profile cycles PowerShell 1..8, each tab keeps its own wallpaper
- Window unfocused: only opacity changes (image must NOT flip to another picture)
- No "theme not found" warning on startup (means settings.json was written non-atomically - rerun step 3)

## Landmines (why the scripts look the way they do)

Learn these before touching anything:

1. **PS 5.1 reads BOM-less scripts as ANSI** on localized systems -> syntax errors from non-ASCII
   comments. Keep scripts ASCII-only (they are), or add a UTF-8 BOM.
2. **settings.json must be written atomically** (tmp file + `Move-Item -Force`). Windows Terminal
   watches the file and will happily parse a half-written file -> "theme not found" errors,
   profile loss, random-looking breakage.
3. **WT custom themes are an ARRAY of objects with a `name` field**, not a map:
   `"themes": [ { "name": "waifu-mocha", ... } ]`. A map silently fails -> startup warning.
4. **WT reloads background images only when the value changes.** Rewriting the same path with
   new file content does nothing. Hence the `-a.png` / `-b.png` alternation per slot.
5. **`unfocusedAppearance` is a full appearance object**: if it omits `backgroundImage`, focus
   changes fall back to profile-defaults background and the picture visibly flips.
6. **PS 5.1 `@(ConvertFrom-Json array)` wraps into array-of-array.** Use direct assignment and
   `[string[]]` casts when comparing GUID lists.
7. **`backgroundImage` is per-profile**: all tabs of one profile share one image. That's why
   there are 8 clone profiles with independent slots, rotated via `defaultProfile`.
8. **CaskaydiaCove family name is `CaskaydiaCove NF`** in nerd-fonts v3.5+ (not "CaskaydiaCove
   Nerd Font"). The WT font face must match exactly.
9. **stretchMode `uniform` + transparent canvas** is what makes wallpapers scale with window
   size at a stable ~70% height. Do not switch to `none` (pixel-sized, breaks on DPI scaling).
10. **Do not edit `profiles.list` from more than one script** - 30-setup-slots.ps1 owns it.
    20-apply-wt.ps1 only sets `defaultProfile`.

## Customization knobs (when the user asks)

| Want | Change | Where |
|---|---|---|
| Wallpaper size | `$targetH` (450) and canvas 1030x643 | `scripts/50-random-wallpaper.ps1` |
| Wallpaper visibility | `backgroundImageOpacity` (0.4) | `scripts/20-apply-wt.ps1` |
| Window transparency | `opacity` (90) / unfocused 65 | `scripts/20-apply-wt.ps1` |
| Number of independent tab wallpapers | `-SlotCount` param (max 8) | `scripts/30-setup-slots.ps1` |
| Colors | scheme values | `scripts/20-apply-wt.ps1` |
| Prompt segments | `config/mocha-plus.omp.json` | rerun `40-apply-profile.ps1` after |

After changing a script, re-run it (idempotent), then re-seed wallpapers if the canvas logic changed.

## Rollback

`scripts/uninstall.ps1` restores both backups (WT settings, PS profile) and removes generated files.
Component uninstall commands are printed at the end.
