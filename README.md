<div align="center">

# waifu-terminal

**Indigo Night. A new companion every tab.**

A Windows Terminal setup whose whole point is this: **every new tab and every
new window draws a different picture**, then gets out of the way so you can
read the text.

</div>

<p align="center">
  <img src="wallpapers/samples/01-white-shirt.jpg" alt="Dark blue sample wallpaper with a character on the right" width="30%">
  <img src="wallpapers/samples/02-sailor-coat.jpg" alt="Indigo sailor-coat sample wallpaper" width="30%">
  <img src="wallpapers/samples/04-silver-knit.jpg" alt="Silver-knit sample wallpaper for waifu-terminal" width="30%">
</p>

<p align="center"><sub>Three of the six wallpapers included in the sample pack.</sub></p>

Install it once; every new Windows Terminal tab gets a different companion while the text area stays quiet and readable.

| | |
|---|---|
| Random picture per tab | Shuffle bag, no immediate repeats, avoids images already sitting on other tabs |
| Cutout that can sit next to text | Studio-void knockout, halo despill, left-column fade baked into the PNG |
| The picture stays vivid | Opacity 1.0 — no more double-fading the art down to 40% |
| Palette from the picture | Cursor and selection pick up a color from the figure |
| Reversible | Backups + one-script uninstall |

## Install with an AI agent

```text
Clone this repo and read AGENTS.md, then set up my terminal by following it
exactly. Verify a new tab gets a different wallpaper from the last one.
```

Windows 10/11 · per-user · no admin.

## Install manually

```powershell
git clone https://github.com/asashiki/waifu-terminal
cd waifu-terminal
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/00-preflight.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/10-install.ps1
# open a NEW terminal here (PATH refresh), then:
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/20-apply-wt.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/30-setup-slots.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/40-apply-profile.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/51-prewarm.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/55-pi-theme.ps1   # optional
```

Open a new tab. Then another. The picture should change.

## Wallpapers

Drop files in `%USERPROFILE%\Pictures\terminal-wallpapers\`.

- Best: transparent-background character PNGs
- Also good: portraits on a flat dark void — the engine flood-fills the void
  away from the edges and feathers the silhouette
- Opaque photos become a right-side panel that fades into the text column

A small sample pack ships in `wallpapers/samples/` and is copied on first
setup if your folder is empty. Replace them with your own.

Every new tab picks from a shuffle bag (full cycle before a repeat) and skips
pictures already live on other tabs when it can. Up to 8 tabs hold independent
images. Type `waifu` in the shell to reroll the current tab; `waifu status`
prints the filename.

## Tune it

All visual knobs live in `config/layout.json` and `config/palette.json`.
Change, then re-run the matching script, then `scripts/51-prewarm.ps1`.

| Knob | Default | File |
|---|---|---|
| Character size / fade / canvas | 80% height, fade 50–66% | `config/layout.json` |
| Window glass | 94 focused, 76 unfocused | `config/layout.json` |
| Colors | Indigo Night | `config/palette.json` |
| Prompt | two quiet lines, `›` | `config/indigo-night.omp.json` |
| Independent tabs | 8 | `config/layout.json` → `slotCount` |

## Uninstall

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/uninstall.ps1
```

## Why the engine looks like this

Windows Terminal stores `backgroundImage` per profile, not per tab, and only
reloads when the **path string** changes. So the setup keeps eight clone
profiles, writes composed PNGs to `%LOCALAPPDATA%\waifu-terminal\slots\`,
alternates `a.png`/`b.png` to force a reload, and rotates `defaultProfile` so
the next tab lands on a different slot.

The compositor does the art job the old script skipped: knock out a flat
studio background, trim, place the figure bottom-right, and fade the left
half to fully transparent so the prompt stays readable **without** washing
the character out. See `AGENTS.md` for the landmines.

## License

MIT — see [LICENSE](LICENSE).
