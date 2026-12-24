<p align="center">
  <img src="assets/icono.png" width="128" height="128" alt="AI Usage icon">
</p>

<h1 align="center">AI Usage</h1>

<p align="center">
  A free, open-source menu bar app for the Mac that shows your Claude limits and where they go.<br>
  Can I keep going? Will the week last? What did I spend it on?
</p>

<p align="center">
  <a href="https://github.com/monchilin81/ai-usage/releases/latest"><b>Download</b></a>
</p>

<p align="center">
  <picture><source srcset="assets/ahora-oscuro.png" media="(prefers-color-scheme: dark)"><img src="assets/ahora-claro.png" width="560" alt="The Now tab: a one-line answer, the session and weekly limits, and today's projects"></picture>
  <picture><source srcset="assets/menu-oscuro.png" media="(prefers-color-scheme: dark)"><img src="assets/menu-claro.png" width="240" alt="The menu bar window"></picture>
</p>

<p align="center"><sub>Screenshots use made-up data. In English, Spanish, Catalan, French and German.</sub></p>

## Why

I was already using [Usage for Claude](https://amirhayek.dev/ClaudeUsage/) by Amir Hayek, and I liked it. AI Usage is my own version, inspired by it: the full history, the analysis and the Claude Code stats, which are part of its paid plan, are free here for anyone who wants them.

The live status comes from another app I used every day, [Claude Status Bar](https://github.com/m1ckc3s/claude-status-bar) by Mick Cesanek. If that's all you need, get his: it's small and open source.

It's written from scratch. It doesn't contain code from either app (the animation frames do come from Claude Status Bar, [credited here](Recursos/animaciones/CREDITS.md)), and it doesn't unlock or modify Usage for Claude. If you want several accounts, iCloud sync, ChatGPT or an iPhone app, get Usage for Claude: it does all of that and this one doesn't. For now AI Usage only covers Claude. I'd like to add other AI tools later.

I'm a biomedical engineering student and I built this to use it every day.

## What it does

1. **Now.** One sentence tells you if you can keep going and how much you can spend per day until the week resets. Below it, your session, your week and what you worked on today.
2. **History.** Hours with Claude Code by week, by month or all of it, split by project, next to how your limits went.
3. **Projects.** What share of your usage each project takes. Open one to see its days, conversations and models.

Also:

- Alerts when a limit reaches the percentage you choose
- See when Claude Code is working or needs your permission or answer: an animation next to the icon, an amber sign and the list of open conversations. Off by default
- How long ago your limits were last read, always in view
- Three widgets
- Claude's service status
- Notices about limit changes and new versions. You can turn them off
- Optional news from Amir Hayek's public blog. Off by default
- An optional read-only local API for your own scripts
- Import your history from Usage for Claude, if you have it. macOS asks you first
- Export to CSV

<p align="center">
  <picture><source srcset="assets/barra-oscuro.png" media="(prefers-color-scheme: dark)"><img src="assets/barra-claro.png" width="560" alt="The menu bar icon while Claude Code works and when it needs your permission"></picture>
</p>

<p align="center">
  <picture><source srcset="assets/historial-oscuro.png" media="(prefers-color-scheme: dark)"><img src="assets/historial-claro.png" width="400" alt="History of a month, by project"></picture>
  <picture><source srcset="assets/proyectos-oscuro.png" media="(prefers-color-scheme: dark)"><img src="assets/proyectos-claro.png" width="400" alt="Share of usage by project"></picture>
</p>

## Private by design

- It never signs in to claude.ai and never sees your password, cookies or keys. It asks the Claude Code you already have installed for your limits, which doesn't use any of your quota.
- It reads Claude Code's logs in `~/.claude/projects` and keeps only numbers, dates, the names of projects, models and tools, and the internal IDs it needs to avoid counting anything twice. Never what you write.
- If you ask it to show when Claude is working, it reads the state Claude Code keeps for each open conversation in `~/.claude/sessions`: its name, folder and whether it's working, waiting or done. To show what it's doing, it looks up the name of the last tool in the log. None of this is stored, and it doesn't change Claude Code's settings.
- Everything stays on your Mac: the history in `~/Library/Application Support/MiUso` and the settings and last reading in the app's preferences (`com.damianvidal.miuso`). No account, no analytics, no servers.
- It connects to `status.claude.com` for the service status, to `raw.githubusercontent.com` for this app's notices and, only if you turn the news on, to `amirhayek.dev`. You can turn all three off. It sends nothing about you.
- The local API is off by default, only answers on `127.0.0.1` and rejects web pages.

## Install

Requires macOS 15 or later and [Claude Code](https://code.claude.com/docs), signed in with a paid Claude plan.

1. Download `AI-Usage.zip` from [Releases](https://github.com/monchilin81/ai-usage/releases/latest), unzip it and drag AI Usage to Applications.
2. It's signed and notarized by Apple, so macOS only asks once if you want to open it. Click Open.

## Good to know

- The way it asks Claude Code for your limits isn't a documented interface, so an update could break it.
- Hours are clock time with Claude Code working or you writing. Breaks over 10 minutes don't count, and conversations running at the same time count once.
- The state of each conversation isn't a documented interface either, and it needs a recent version of Claude Code.
- Projects and hours cover Claude Code on this Mac, not claude.ai chats.
- Limits show the same whole-number percentages as Claude Code's own `/usage` screen.
- API cost is an estimate with the [official prices](https://platform.claude.com/docs/en/about-claude/pricing). It isn't what you pay.

## Build from source

Requires Xcode 26 or later. Swift 6, SwiftUI, AppKit and Swift Charts, with no dependencies.

```sh
swift test                 # run the tests
./construir.sh             # build "build/AI Usage.app"
./construir.sh instalar    # build it and move it to Applications
```

The code and its comments are in Spanish. No native speaker has reviewed the Catalan, French and German texts yet, so corrections are welcome.

## License

[MIT](LICENSE) © Damián Vidal, for the source code only.

## Trademarks

This is an unofficial, free side project. It isn't affiliated with, endorsed by or sponsored by Anthropic, Usage for Claude or Claude Status Bar. "Claude", the Claude spark logo and Clawd are trademarks of Anthropic, used here nominatively, and the MIT license gives no rights to them.

If you are the rights holder and want the spark, Clawd or anything else removed, [open an issue](https://github.com/monchilin81/ai-usage/issues) and I'll take it out.
