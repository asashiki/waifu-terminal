# AGENTS.md - Waifu Terminal Setup Guide for AI Agents

You are setting up a Windows Terminal for the user:

**Indigo Night + Oh My Posh + a random companion image on every new tab/window
+ a quiet fastfetch + zoxide + Terminal-Icons.**

The product rule that must not be lost: **every new tab and every new window
gets a different wallpaper**. Do not "simplify" that back to a single shared
image.

Follow this guide top to bottom. Every script is idempotent.
Do NOT improvise alternative install methods; the scripts encode hard-won
fixes for Windows Terminal quirks.

## Target machine assumptions

- Windows 10/11, non-admin user session (everything installs per-user)
- Windows Terminal installed (if missing: `winget install Microsoft.WindowsTerminal` first)
- Internet reachable (scripts have multi-source fallbacks)

## Execution order

Run each script with **Windows PowerShell 5.1** (`powershell.exe -NoProfile -ExecutionPolicy Bypass -File ...`)
unless noted. Working directory does not matter.

1. `scripts/00-preflight.ps1` - read-only checks. Report findings to the user before continuing.
2. `scripts/10-install.ps1` - PowerShell 7, Oh My Posh, fastfetch, zoxide,
   CaskaydiaCove NF (per-user), Terminal-Icons. **If PATH was modified, spawn a
   fresh shell before step 4.**
3. `scripts/20-apply-wt.ps1` - Indigo Night scheme, font, acrylic, padding, tab theme, bg defaults.
4. `scripts/30-setup-slots.ps1` - 8 wallpaper-slot profiles (2+ hidden) + `wallpaper-slots.json`.
   Copies bundled samples into `%USERPROFILE%\Pictures\terminal-wallpapers\` if that folder is empty.
5. `scripts/40-apply-profile.ps1` - PowerShell 7 profile hook. Copies
   `config/indigo-night.omp.json` and `config/fastfetch-config.jsonc` into `~/.config/`.
6. `scripts/51-prewarm.ps1` - compose every wallpaper into the cache so the first tabs do not hitch.
7. `scripts/55-pi-theme.ps1` - optional; matching theme for the `pi` agent if `~/.pi` exists.
8. Verify.

## Wallpaper seeding

If the user has their own PNGs, put them in `%USERPROFILE%\Pictures\terminal-wallpapers\`
**before** step 6. Transparent cutouts are best; flat dark-void portraits also work.

Then prime every slot so the first tabs already have images:

```powershell
$guids = Get-Content scripts\wallpaper-slots.json -Raw | ConvertFrom-Json
foreach ($g in $guids) {
    $env:WT_PROFILE_ID = $g
    powershell -NoProfile -ExecutionPolicy Bypass -File scripts\50-random-wallpaper.ps1
}
```

The engine (C# compositor in `scripts/WaifuCompose.cs`):

- flood-fills a flat studio void from the edges (or trusts real PNG alpha)
- trims, despills the fringe, places the figure bottom-right at ~80% canvas height
- fades the left ~50–66% of the canvas to transparent (text column)
- caches the result under `%LOCALAPPDATA%\waifu-terminal\cache\`
- samples an accent for cursor + selection on that profile
- uses a shuffle bag and skips images already live on other slots

## Verification checklist

- `pwsh -NoLogo` starts; prompt is two quiet lines (path, optional git, `›`)
- fastfetch prints a short block once per new tab (no logo — the character is the logo)
- `Get-Command z, fastfetch, oh-my-posh` all resolve
- New WT tabs: default profile cycles PowerShell slots; **each tab keeps its own picture**
- A second new tab shows a **different** picture from the first
- Window unfocused: only opacity changes (image must NOT flip to another picture)
- No `wallpaper: filename.png` printed into the shell (the hook is silent)
- `waifu` rerolls the current tab; `waifu status` prints the filename
- No "theme not found" warning on startup (non-atomic settings write — rerun step 3)
- Optional: `scripts/test-compose.ps1` must print ALL PASS (left column transparent, figure on the right)

## Landmines (why the scripts look the way they do)

1. **PS 5.1 reads BOM-less scripts as ANSI** on localized systems. Keep scripts ASCII-only, or add a UTF-8 BOM. Unicode belongs in `config/*.json`.
2. **settings.json must be written atomically** (tmp file + `Move-Item -Force`). WT watches the file and will parse a half-written one.
3. **WT custom themes are an ARRAY of objects with a `name` field**, not a map.
4. **WT reloads background images only when the value changes.** Rewriting the same path with new bytes does nothing. Hence `a.png` / `b.png` alternation per slot.
5. **`unfocusedAppearance` is a full appearance object**: if it omits `backgroundImage`, focus changes fall back to profile-defaults and the picture flips.
6. **PS 5.1 `@(ConvertFrom-Json array)` wraps into array-of-array.** Use direct assignment and `[string[]]` casts when comparing GUID lists.
7. **`backgroundImage` is per-profile**: all tabs of one profile share one image. That is why there are N clone profiles rotated via `defaultProfile`.
8. **CaskaydiaCove family name is `CaskaydiaCove NF`** in nerd-fonts v3.5+ (not "CaskaydiaCove Nerd Font").
9. **stretchMode `uniform` + a transparent canvas** is what makes the character scale with the window. Do not switch to `none`.
10. **Do not edit `profiles.list` from more than one script** — `30-setup-slots.ps1` owns it. `20-apply-wt.ps1` only sets `defaultProfile`.
11. **Do not set `experimental.useBackgroundImageForWindow` to true** — that makes every tab share one image and kills the product.
12. **Do not fade the art with `backgroundImageOpacity: 0.4`.** Bake the left-column fade into the PNG and leave image opacity at 1.0.
13. **`Add-Type` of `WaifuCompose.cs` survives for the process lifetime.** Cache keys include `layout.version`; bump that when the compositor inputs change. The helper compiles a DLL into `%LOCALAPPDATA%\waifu-terminal\` (from a TEMP copy of the .cs, because `csc` breaks on non-ASCII repo paths) so new tabs do not pay a C# compile on every shell start.

## Customization knobs

| Want | Change | Where |
|---|---|---|
| Wallpaper size / fade | `charHeightFrac`, `fadeStartFrac`, canvas | `config/layout.json` then `51-prewarm.ps1` |
| Glass | `windowOpacity` / `unfocusedOpacity` | `config/layout.json` then `20-apply-wt.ps1` |
| Colors | hex values | `config/palette.json` then `20-apply-wt.ps1` |
| Prompt | segments | `config/indigo-night.omp.json` then `40-apply-profile.ps1` |
| Tab count | `slotCount` (max 16) | `config/layout.json` then `30-setup-slots.ps1` |

## Rollback

`scripts/uninstall.ps1` restores both backups (WT settings, PS profile) and removes `%LOCALAPPDATA%\waifu-terminal`.
