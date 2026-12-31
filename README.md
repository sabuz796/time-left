# Time Left: see how much of your year is gone ⏳

<p align="center">
  <img src="images/time-left-icon.svg" width="128" alt="Time Left icon">
</p>

> “Don’t waste your time in anger, regrets, worries, and grudges. Life is too short to be unhappy.”
> — Roy T. Bennett

![Swift](https://img.shields.io/badge/Swift-6.3-orange) ![macOS](https://img.shields.io/badge/macOS-13+-blue) ![License](https://img.shields.io/badge/license-MIT-lightgrey)

Time Left is a small, free app for your Mac. It shows how much of today, this week, this month and this year has already passed. It also has a simple countdown timer.

It doesn't track you, and it doesn't collect anything about you. 🔒

## 🤔 What does it do?

At the top of your Mac's screen there is a thin strip with the clock, Wi‑Fi and battery icons. That strip is called the **menu bar**. Time Left puts a tiny label there, like this:

```
⏳ Y: 71%
```

That means **71% of this year has already passed**. The letter tells you which period you're looking at:

| Label | Meaning |
|---|---|
| `D: 64%` | 64% of **today** has passed |
| `W: 57%` | 57% of **this week** has passed |
| `M: 55%` | 55% of **this month** has passed |
| `Y: 71%` | 71% of **this year** has passed |

Click the label and a small panel opens. It shows:

- 🕐 **Day**: how much of today is left, for example "20h 35m left"
- 📅 **Week**: for example "3 days left"
- 📅 **Month**: for example "12 days left"
- 🗓️ **Year**: for example "104 days left"
- ⏱️ **Timer**: a countdown of 5, 10, 15, 30 or 60 minutes

It's a quiet reminder that time is the one thing you can't get back.

## 📸 What it looks like

<p align="center">
  <img src="images/time-left-menubar.png" width="720" alt="Time Left menu bar panel showing the progress ring, scope rows and timer">
</p>
<p align="center"><i>Pick Day, Week, Month, Year or Timer with the buttons along the top. The ring, the rows and the menu bar label always show the same thing. Each period has its own colour.</i></p>

## 💻 What you need

- A Mac running **macOS 13 (Ventura) or newer**
- Any Mac works: newer ones with Apple chips (M1, M2 and later) and older ones with Intel chips

Not sure which macOS you have? Click the Apple logo at the top left of your screen, then choose **About This Mac**.

## 📥 How to install

There are two ways. **Pick one.** If you've never heard of Homebrew, use option A.

### Option A: download it (easiest)

1. Go to the [Releases page](https://github.com/sabuz796/time-left/releases).
2. Under the newest version, click **`TimeLeft.dmg`** to download it (about 2 MB).
3. Open your **Downloads** folder and double-click **`TimeLeft.dmg`**. A small window opens.
4. Drag **`TimeLeft.app`** onto the **Applications** folder next to it.
5. Open your **Applications** folder and double-click **TimeLeft**.
6. Look at the top right of your screen. You should see **`⏳ Y: 71%`** (your number will differ). 🎉

**Did macOS refuse to open it?** That's normal for this app. See [macOS blocked the app](#blocked) below. It takes one minute to fix.

### Option B: install with Homebrew

[Homebrew](https://brew.sh) is a free tool that installs apps by typing a command. Use this option only if you already have Homebrew.

1. Open the **Terminal** app. (Press `⌘ Command` + `Space`, type `Terminal`, then press `Return`.)
2. Copy this line, paste it into Terminal, and press `Return`:

   ```bash
   brew install --cask sabuz796/tap/time-left
   ```

   Or, if you'd like to type the shorter name `time-left` in future commands, run these two lines instead:

   ```bash
   brew tap sabuz796/tap                 # once, ever
   brew install --cask time-left
   ```

3. Do the one-minute fix in [macOS blocked the app](#blocked) below, then open **TimeLeft** from your Applications folder.

To update later with Homebrew, run:

```bash
brew upgrade --cask time-left
```

Homebrew picks up every new release automatically.

<a id="blocked"></a>

## ⚠️ macOS blocked the app?

You may see one of these messages the first time you open it:

- *"TimeLeft can't be opened because it is from an unidentified developer"*
- *"TimeLeft is damaged and can't be opened"*

**Your Mac is fine and the app isn't broken.** macOS shows this for apps that aren't registered with Apple's paid developer programme. To let it open:

1. Open the **Terminal** app. (Press `⌘ Command` + `Space`, type `Terminal`, then press `Return`.)
2. Copy this line, paste it into Terminal, and press `Return`:

   ```bash
   xattr -d com.apple.quarantine /Applications/TimeLeft.app
   ```

3. Open **TimeLeft** from your Applications folder again. It should start now.

Still blocked? Run this line instead. It clears all of these "downloaded from the internet" markers from the app:

```bash
xattr -cr /Applications/TimeLeft.app
```

These commands only remove the "downloaded from the internet" marker that macOS adds to the app (this check is called Gatekeeper). They don't change anything else on your Mac.

## 🧭 How to use it

1. **Click the label** in the menu bar to open the panel.
2. **Pick a period** with the buttons along the top: Day, Week, Month, Year or Timer. The menu bar label switches to match, and the app remembers your choice.
3. **Click outside the panel** to close it.

### ⏱️ Using the timer

1. Click **Timer** at the top of the panel.
2. Pick a length: **5m, 10m, 15m, 30m or 1h**.
3. Click **Start**.

The menu bar now counts down, for example `9:41`, or `1:04:09` for an hour or more. You can close the panel and keep working. When time is up, you'll see a "Time's up" notification and hear a chime (if you allowed notifications the first time the app asked). It reaches you even if you quit the app, and if your Mac was asleep you'll see it when it wakes.

To stop early, open the panel and click **Stop**.

### ⚙️ Settings

Click the **gear** at the bottom right of the panel. The panel flips to Settings:

| Setting | What it does |
|---|---|
| **Launch at Login** | Starts Time Left by itself whenever you turn on your Mac. Recommended. |
| **Auto-update** | Checks for new versions and installs them when you quit the app. On by default. When one is waiting, the panel shows **Update ready**; click it to install right away. |
| **Check for updates** | How often to check: **Daily**, **Weekly** (default) or **Monthly**. |
| **Check for updates now** | Checks right away instead of waiting. |
| **Last checked** | When it last looked for a new version. |
| **Version and GitHub logo** | Shows which version you have. Click the logo to open this project's page. |

Click the **‹ arrow** or the gear again to go back.

At the bottom of the panel there are also two buttons: **Report Bug** opens a page where you can tell us about a problem, and **Quit** closes the app (or press `⌘ Command` + `Q` while the panel is open).

## 🔒 Privacy

- Everything is worked out **on your own Mac**, using your Mac's clock and calendar settings.
- There are **no analytics**, no accounts and no tracking.
- The **only** time the app uses the internet is the update check. It downloads one small file (`appcast.xml`) from this project's newest GitHub release to see if a new version exists. It sends no personal data. GitHub sees an ordinary download request, as it would for any web page.
- Don't want any internet use at all? Open **Settings** and untick **Auto-update**.

Updates are handled by [Sparkle](https://sparkle-project.org), a widely used update tool for Mac apps. Every update is digitally signed with this project's own key, and the app refuses any update without that signature.

## ❓ Common questions

**Is it free?**
Yes. It's open source under the MIT licence.

**Will it slow down my Mac or drain my battery?**
No. While no timer is running, it only refreshes once a minute.

**My week starts on Monday, not Sunday. Does it know?**
Yes. It uses the first day of the week from your Mac's language and region settings.

**I don't see it in the Dock or in a window. Is it running?**
Yes. Time Left lives only in the menu bar, at the top right of your screen. If your menu bar is full, it may be hidden behind other icons; try closing a few apps that also have icons there.

**How do I remove it?**
Click the label, click **Quit**, then drag **TimeLeft** from your Applications folder to the Trash. If you used Homebrew, run `brew uninstall --cask time-left` instead.

---

## 🛠️ For developers

This part is for people who want to change the code or build the app themselves. You don't need it to use the app.

### How it's built

* **SwiftUI only.** `MenuBarExtra` + `ProgressView` + `Calendar`. No JavaScript or Python. There is one dependency, [Sparkle](https://sparkle-project.org), which `build.sh` downloads at a fixed version and checks against a known checksum.
* **Selectable scope.** The Day/Week/Month/Year/Timer pills pick the scope; the rows show every calendar scope at once, each with its own colour (blue/purple/green/coral). The choice is saved with `@AppStorage`, and the menu bar label follows it.
* **Countdown timer.** Presets of 5/10/15/30/60 min. The menu bar shows `m:ss` (or `h:mm:ss` for 1h+) only while a timer runs. The end time is saved, so the countdown survives quit and relaunch.
* **Launch at Login.** A checkbox in Settings, backed by `SMAppService`.
* **Auto-update.** Sparkle 2 with EdDSA-signed updates; check every day, week or month from Settings.
* **Week follows your locale.** The week starts on `Calendar.current.firstWeekday`, not a hardcoded Sunday.

### Everyday commands

You need Xcode (or its command line tools) installed. Run these from the project folder:

```bash
# run the self-checks: calendar/timer math and the private-info scanner
./scripts/test.sh

# build + run instantly without installing (your edit-and-test loop)
./scripts/dev.sh

# build the app bundle (build/.apps/TimeLeft.app, hidden so Launchpad shows only /Applications)
./scripts/build.sh

# rebuild the DMG (dist/TimeLeft.dmg)
./scripts/build-dmg.sh
```

To have every push checked for private information first, run this once per clone:

```bash
git config core.hooksPath .githooks
```

### Releasing a new version

1. In `YearPassing/Info.plist`, raise **both** `CFBundleShortVersionString` (for example `1.4.0`) **and** `CFBundleVersion` (the build number, for example `5`). The release fails on purpose if the tag doesn't match the version, or if the build number didn't go up.
2. Tag and push. GitHub Actions then builds the DMG and publishes the release for you:

   ```bash
   git tag v1.4.0
   git push origin v1.4.0
   ```

To release by hand instead: run `./scripts/build-dmg.sh && ./scripts/make-appcast.sh`, then on GitHub go to **Releases › New release** and attach both `dist/TimeLeft.dmg` **and** `dist/appcast.xml`.

**One-time setup for automatic releases:** the key that signs updates lives in your login Keychain (account `time-left`). Copy it into the GitHub secret that the release workflow reads:

```bash
d=$(mktemp -d); build/sparkle-2.11.0/bin/generate_keys --account time-left -x "$d/k" && gh secret set SPARKLE_ED_PRIVATE_KEY < "$d/k"; rm -rf "$d"
```

### Project layout

```
scripts/build.sh            // swiftc → build/.apps/TimeLeft.app (universal, re-signed)
scripts/test.sh             // run both self-checks in tests/
scripts/check_private_info.sh // stops secrets and private info from being pushed
scripts/dev.sh              // build + run without installing
scripts/build-dmg.sh        // hdiutil → dist/TimeLeft.dmg
scripts/make-appcast.sh     // signs the DMG, writes dist/appcast.xml (Sparkle feed)
scripts/gen_icon.swift      // app icon generator (run by build.sh)
YearPassing/YearPassingApp.swift   // MenuBarExtra: ring, scope rows, countdown timer, settings view
YearPassing/TimeCalculations.swift // pure Calendar math + Scope enum + TimerLogic
YearPassing/Info.plist             // LSUIElement, AppIcon, Sparkle feed + public key
YearPassing/github-mark.pdf        // GitHub logo for the Settings link (Octicons, MIT)
tests/TimeCalculationsTests.swift  // checks over the calendar + timer math
tests/check_private_info_test.sh   // checks that the scanner catches made-up secrets
```

## 📄 Licence

MIT. You're free to use it, change it, build it yourself and share it.
