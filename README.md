<div align="center">

# 🌸 waifu-terminal

**Catppuccin Mocha + anime wallpapers, one prompt away.**

Windows Terminal, but make it cute: pastel Mocha colors, acrylic blur, a two-line
Nerd Font prompt, fastfetch on open, `z` jumps, and a **random anime wallpaper for
every tab** that scales with your window.

*Designed to be installed by your AI agent in one shot.*

</div>

---

## ✨ What you get

| | |
|---|---|
| 🎨 **Catppuccin Mocha everywhere** | Terminal scheme, syntax highlighting, prompt, fastfetch, pi-agent theme |
| 🖼️ **Random wallpaper per tab** | Drop transparent PNGs in a folder; every new tab picks one, tabs keep their own |
| 📐 **Scales with your window** | Character sits bottom-right at ~70% height whether the window is small or maximized |
| 🫧 **Acrylic + dim-on-blur** | 90% opacity focused, soft 65% when you look away, seamless one-color tab bar |
| ⚡ **fastfetch banner** | Once per new tab, with Nerd Font icons |
| 🧠 **Smart prompt** | Two-line Oh My Posh prompt: OS icon, path, git status, execution time, clock |
| 🚀 **zoxide + history prediction** | `z proj` jumps anywhere; ghost-text completions |
| 🔧 **Fully reversible** | Backups + one-script uninstall |

## 🤖 Install with your AI agent (recommended)

Have pi, Claude Code, Cursor, Copilot, or any local coding agent? Send it this message:

```text
Clone https://github.com/asashiki/waifu-terminal and read its AGENTS.md,
then set up my terminal by following it exactly. Ask me for wallpaper images
when it's time, then verify everything works.
```

That's it. The agent runs the scripts, asks you for anime PNGs at the right moment,
and verifies the result. Every script is idempotent and has fallbacks baked in.

> Windows 10/11 · no admin rights needed · everything installs per-user

## 📼 Install manually (no agent)

```powershell
git clone https://github.com/asashiki/waifu-terminal
cd waifu-terminal
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/00-preflight.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/10-install.ps1
# open a NEW terminal here (PATH refresh), then:
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/20-apply-wt.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/30-setup-slots.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/40-apply-profile.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/55-pi-theme.ps1   # optional (pi agent)
```

Then put your images in `%USERPROFILE%\Pictures\terminal-wallpapers\` and open new tabs.

## 🖼️ Wallpapers

- Put **transparent-background character PNGs** in `%USERPROFILE%\Pictures\terminal-wallpapers\`
- Transparent edges are auto-trimmed; the character is pasted bottom-right at ~70% window height
- Every new tab picks a random one (never twice in a row); up to 8 tabs hold independent wallpapers
- Opaque screenshots work too, but look like a framed card instead of a cutout

## 🔧 Tune it

| Knob | Default | File |
|---|---|---|
| Character size | ~70% height | `scripts/50-random-wallpaper.ps1` → `$targetH` |
| Wallpaper opacity | 0.4 | `scripts/20-apply-wt.ps1` |
| Window opacity / blur | 90 / 65 | `scripts/20-apply-wt.ps1` |
| Independent-tab count | 8 | `scripts/30-setup-slots.ps1` → `-SlotCount` |
| Prompt layout | two-line | `config/mocha-plus.omp.json` |

Change → re-run that script → done.

## 🧯 Uninstall

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/uninstall.ps1
```

Restores your original Windows Terminal settings and PowerShell profile, removes generated files.

## ⚠️ Notes

- Windows Terminal's background image is per-profile: the 8-slot rotation is what gives each
  tab its own wallpaper (9th tab onward reuses slots - the oldest tab's picture updates).
- ANSI colors have no alpha: tool blocks in agents (pi theme included) use near-background
  tints to stay subtle. Fully transparent blocks are possible but reduce readability.
- `AGENTS.md` documents ten Windows Terminal landmines the scripts handle - worth a read
  before you modify anything.

## License

MIT - see [LICENSE](LICENSE).
