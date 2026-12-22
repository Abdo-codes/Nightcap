# Nightcap Awake (macOS v1.1.1 target; +6 new locales) — Stage 1 Keyword Plan (`2026-12-22`)

- **App Store ID:** `6769450957`
- **Locales Validated:** `7` (`validate_metadata.py --strict`)

> **Zero live ASC mutations performed.** Pending user approval before Stage 2 PRs or `asc metadata push`.

> **Code-Truth Guardrail:** Nightcap prevents idle **system sleep only** (`kIOPMAssertionTypePreventUserIdleSystemSleep`), NOT display sleep or lid close, and has NO countdown timers or Codex code. Removed `display`, `codex`, `ghostty`, and `caffeine` TM from `en-US` keywords.

| Locale | Name (c/30) | Subtitle (c/30) | Before KW Bytes | After KW Bytes | After Keywords | Status |
|---|---|---|---:|---:|---|---|
| `en-US` | `Nightcap Awake` (14) | `Per-App Mac Sleep Guard` (23) | 92B | **97B** | `keep,stay,prevent,no,idle,system,computer,menu,bar,utility,developer,terminal,build,pause,running` | PASS |
| `en-GB` | `Nightcap Awake` (14) | `Per-App Mac Sleep Guard` (23) | 0B | **97B** | `keep,stay,prevent,no,idle,system,computer,menu,bar,utility,developer,terminal,build,pause,running` | PASS |
| `de-DE` | `Nightcap Awake` (14) | `Mac System wach halten` (22) | 0B | **98B** | `ruhezustand,verhindern,wachhalter,menueleiste,utility,entwickler,terminal,pause,regel,leerlauf,app` | PASS |
| `nl-NL` | `Nightcap Awake` (14) | `Mac systeem wakker houden` (25) | 0B | **97B** | `slaapstand,voorkomen,menubalk,hulpprogramma,ontwikkelaar,terminal,pauze,regel,inactief,actief,app` | PASS |
| `fr-FR` | `Nightcap Awake` (14) | `Empêcher la veille du Mac` (25) | 0B | **94B** | `systeme,garder,barre,menus,utilitaire,developpeur,terminal,pause,regle,inactif,execution,actif` | PASS |
| `es-MX` | `Nightcap Awake` (14) | `Evita reposo en tu Mac` (22) | 0B | **97B** | `mantener,despierto,sistema,barra,menu,utilidad,desarrollador,terminal,pausa,regla,inactivo,activo` | PASS |
| `ja` | `Nightcap Awake` (14) | `Macのスリープをアプリ別に防止` (16) | 0B | **92B** | `待機,起動,維持,メニューバー,開発,ターミナル,一時停止,ルール,常駐` | PASS |

## Removed / Replaced Tokens vs Before
- **`en-US`**: −`agent, awake, caffeine, codex, display, ghostty, sleep` | +`build, idle, keep, no, pause, running, stay, system, terminal`
- **`en-GB`**: −`—` | +`bar, build, computer, developer, idle, keep, menu, no, pause, prevent, running, stay, system, terminal, utility`
- **`de-DE`**: −`—` | +`app, entwickler, leerlauf, menueleiste, pause, regel, ruhezustand, terminal, utility, verhindern, wachhalter`
- **`nl-NL`**: −`—` | +`actief, app, hulpprogramma, inactief, menubalk, ontwikkelaar, pauze, regel, slaapstand, terminal, voorkomen`
- **`fr-FR`**: −`—` | +`actif, barre, developpeur, execution, garder, inactif, menus, pause, regle, systeme, terminal, utilitaire`
- **`es-MX`**: −`—` | +`activo, barra, desarrollador, despierto, inactivo, mantener, menu, pausa, regla, sistema, terminal, utilidad`
- **`ja`**: −`—` | +`ターミナル, メニューバー, ルール, 一時停止, 常駐, 待機, 維持, 起動, 開発`
