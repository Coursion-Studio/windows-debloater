<p align="center">
  <img src="docs/banner.png" alt="Windows Debloater: a clean start for Windows 11" width="100%">
</p>

<p align="center">
  <a href="https://github.com/Coursion-Studio/windows-debloater/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/Coursion-Studio/windows-debloater?style=flat-square&color=ff7a59"></a>
  <a href="https://github.com/Coursion-Studio/windows-debloater/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/Coursion-Studio/windows-debloater/total?style=flat-square&color=e04a8b"></a>
  <img alt="Windows 11" src="https://img.shields.io/badge/Windows-11-0078d4?style=flat-square&logo=windows">
  <img alt="No admin needed to install" src="https://img.shields.io/badge/install-no%20admin%20needed-2ecc71?style=flat-square">
  <a href="LICENSE.md"><img alt="MIT licence" src="https://img.shields.io/badge/licence-MIT-22c55e?style=flat-square"></a>
</p>

<p align="center">
  <b>A clean start for Windows 11.</b><br>
  Remove the apps nobody asked for, switch off ads and suggestions, and rein in what Windows sends to Microsoft, with one button.<br>
  You confirm before anything changes, and <b>Revert</b> puts it back.
</p>

<p align="center">
  <a href="https://github.com/Coursion-Studio/windows-debloater/releases/latest"><b>⬇ Download Windows Debloater</b></a>
  &nbsp;·&nbsp; <a href="#-install">Install</a>
  &nbsp;·&nbsp; <a href="#-windows-11-before-and-after">Before and after</a>
  &nbsp;·&nbsp; <a href="#-features">Features</a>
  &nbsp;·&nbsp; <a href="#-screenshots">Screenshots</a>
  &nbsp;·&nbsp; <a href="#-faq">FAQ</a>
</p>

---

<p align="center">
  <img src="docs/demo.gif" alt="Windows 11 as it comes, Windows Debloater at work, and the same PC afterwards" width="100%">
  <br><sub><b>See it in action:</b> Windows 11 as it comes, one press of Debloat, and what is left. The window is the real one; the desktop around it is a sketch.</sub>
</p>

## 🚀 Install

1. Download **`WindowsDebloaterSetup-x.y.z.exe`** from the [latest release](https://github.com/Coursion-Studio/windows-debloater/releases/latest).
2. Open it and click **Install**. It installs just for you, so **no admin rights** are needed.
3. Windows Debloater opens. Press **Debloat**, read the summary, and press **Debloat now**.

<p align="center">
  <img src="docs/img/setup.png" width="49%" alt="Windows Debloater Setup">
  <img src="docs/img/setup-done.png" width="49%" alt="Windows Debloater is installed">
</p>

Setup adds Windows Debloater to the **Start menu** and registers it under **Settings → Apps → Installed apps**.
It **updates itself**: it checks once a day and installs a new version with one click. Every update is signed by Coursion Studio.

> **"Windows protected your PC"?** This SmartScreen warning appears because the installer isn't code-signed yet.
> Click **More info → Run anyway**. Each release includes a `.sha256` file so you can verify the download.

**Without installing:** download `WindowsDebloater-x.y.z.zip` instead, unpack it anywhere and open `WindowsDebloater.exe`. It is the same program.

**Uninstall:** **Settings → Apps → Installed apps → Windows Debloater → Uninstall**. You can choose whether to keep your history. Uninstalling does not undo what the tool changed; use **Revert** for that first.

**Requirements:** Windows 11. Nothing else needs installing.

## 🪟 Windows 11 before and after

What Windows 11 does as it comes, and what is left after one press of **Debloat**. Which apps a PC ships with depends on its edition, region and maker; the tool only lists what it actually finds.

| | Windows 11 as installed | After Windows Debloater |
|---|---|---|
| **Start menu** | Promoted apps pinned for you, more installed quietly, plus suggestions and sign-in reminders. | Only what you put there. |
| **Start search** | Web results from Bing mixed into what you type. | Searches this PC. |
| **Preinstalled apps** | Clipchamp, Solitaire, Candy Crush, News, Weather, Maps, To Do, Feedback Hub, Get Help and more. | Removed. Revert brings any of them back. |
| **Widgets** | A taskbar button with a news feed behind it, and news cards on the lock screen. | Blocked, in both places. |
| **Lock screen** | Fun facts, tips and promotions over the picture. | Just the picture. |
| **Microsoft Edge** | Starts with Windows, preloads at sign-in, keeps running after you close it. | Starts when you open it, stops when you close it. Edge stays installed. |
| **File Explorer** | Promotions for OneDrive and Microsoft 365. | None. |
| **Settings app** | Suggested content between the settings. | None. |
| **Tips and nags** | Tips, welcome screens after updates, "finish setting up your device". | Off. |
| **Advertising** | An advertising ID apps can read, and ads tailored from diagnostic data. | Both off. |
| **Diagnostic data** | Optional diagnostic data if it was left on during setup, and feedback questions. | Only the data Windows requires, the lowest level Home and Pro allow. No questions. |
| **Typing and speech** | Samples of what you type and write go to Microsoft, and a personal dictionary is built from them. | They stay on the PC. |
| **Activity and search** | A history of the apps and files you use and of what you search for, and searches that reach into your Microsoft account. | Not recorded. |
| **Edge and your browsing** | Diagnostic data from Edge, your browsing used for ads and news, feedback prompts. | Off. |

That is the recommended selection: 52 changes, ticked the first time the tool opens. Another 37 are there if you want them and are never applied unless you tick them.

<details>
<summary><b>The 37 optional changes</b></summary>

| Optional | What ticking it does |
|---|---|
| Apps that are a matter of taste | Removes Outlook (new), Teams, Copilot, the Microsoft 365 hub, Phone Link, Sticky Notes, Camera, Clock and Sound Recorder, and promoted apps such as Spotify, Netflix, Disney+, Prime Video, TikTok, LinkedIn, Facebook and Instagram. |
| Xbox and gaming | Removes the Xbox app, Xbox Game Bar and the Xbox sign-in helpers, and stops the pop-ups that follow when Game Bar is gone. |
| Lock screen and desktop pictures | Replaces Windows Spotlight and the desktop picture with the standard Windows pictures. |
| OneDrive | Downloads files that exist only online, moves Desktop, Documents and Pictures back to their normal folders and removes OneDrive. |
| Privacy: more settings | Turns off Recall snapshots, error reports, location and Find my device. Each has a catch, and the tool says what it is. |
| Privacy: stop the senders | Stops the telemetry service and disables the scheduled tasks that collect data about your apps, devices and crashes. A big Windows update can switch them back on; the tool then lists them again, marked **Back on**. |
| Privacy: block in the firewall | Adds outbound block rules to Windows' own firewall for the telemetry service and for error reporting, so they cannot reach the internet even when something starts them again. |
</details>

The Privacy area does not promise silence. Windows 11 Home and Pro have no supported way to send no diagnostic data at all, and Windows Update, the Store, Defender and sign-in keep talking to Microsoft, as they must. The tool never blocks by address list or hosts file: Microsoft uses the same addresses for telemetry and for updates, and Defender treats a hosts file that blocks them as a threat.

No promises about speed, memory or disk space: none of that has been measured. What changes is what you see, what asks for your attention, and what starts without being asked.

## ✨ Features

|   |   |
|---|---|
| 🧹 **One button** | **Debloat** applies everything that is ticked, in every area, after one confirmation. The recommended changes are ticked the first time; after that it opens with what you left ticked. |
| ✅ **You confirm first** | A short summary says what will happen. Nothing changes until you press **Debloat now**. |
| 📋 **Saved selections** | Save what you ticked under a name, switch between selections on the overview, and take one to another PC as a small file. |
| ↩️ **Revert** | Undo a whole run: settings go back to the values they had, services and scheduled tasks are switched back on, firewall rules are removed, the apps it removed come back, and OneDrive is installed again. |
| 🕵️ **Privacy in three levels** | Settings first, then the service and the tasks that send, then Windows' own firewall. The two deeper levels are never ticked for you. Each category is a tile that says what ticking it does; its arrow opens the single changes, each with a tick of its own. |
| 🧾 **Proof** | Every area has a **Proof** list: each change with what Windows itself says about it right now, such as the value of a setting, whether a service runs, whether a task is enabled or a firewall rule is there. After a run the tool reads Windows back and says whether every change is in place. |
| 🔍 **Nothing hidden** | Every item says what it changes: the exact app package, registry value, service, scheduled task or firewall rule. The complete list is in [docs/changes.md](docs/changes.md), and the code is all here. |
| 📦 **Only what is there** | It looks at your PC first and lists only the apps and settings it actually finds. |
| 🛡️ **Careful with OneDrive** | Online-only files are downloaded first, your folders are copied back, and nothing is deleted. Work and school accounts are left alone. |
| 🔄 **Automatic updates** | Checks once a day, shows what's new, and installs with one click. Every update is signed by Coursion Studio. |
| 🔒 **Private** | It does its work on your PC. No account, no analytics, no telemetry. The only network call is the daily update check, and Settings can switch it off. |
| 🌍 **Four languages** | English, Spanish, Russian and Turkish. It starts in your Windows language, with a dark and a light look. |

## 📸 Screenshots

<p align="center">
  <img src="docs/img/home.png" width="100%" alt="The overview: six areas, how much is ticked, and the Debloat button">
</p>

A row opens its area, where you choose exactly what is ticked. Before anything happens, the summary asks you to confirm.

<p align="center">
  <img src="docs/img/apps.png" width="49%" alt="An area page: the preinstalled apps found on this PC">
  <img src="docs/img/confirm.png" width="49%" alt="The summary to confirm before anything changes">
</p>

The Privacy area is a page of tiles, one for each kind of thing Windows sends. A tile's tick stands for every change behind it; its arrow opens them, to tick one by one.

<p align="center">
  <img src="docs/img/privacy.png" width="49%" alt="The Privacy page: ten tiles in three levels, four of them ticked">
  <img src="docs/img/privacy-detail.png" width="49%" alt="One tile opened: its four changes, each with a tick of its own">
</p>

The **Selection** box on the overview names what is ticked and lists every selection: the recommended changes, everything, and the ones you saved. A selection saved on another PC is shown before it is used, with what fits this one.

<p align="center">
  <img src="docs/img/selections.png" width="49%" alt="The list of selections: Recommended, Everything and two saved ones">
  <img src="docs/img/selection-file.png" width="49%" alt="A selection file from another PC, shown before it is used">
</p>

While it works, each area is a lane that fills up. Afterwards the overview shows what is in place, with **Revert** to undo the run.

<p align="center">
  <img src="docs/img/progress.png" width="49%" alt="Debloating: one lane per area">
  <img src="docs/img/home-done.png" width="49%" alt="The overview after debloating">
</p>

When a run ends, Windows is read back and the screen says whether every change is in place. **Proof**, there and on every area, lists each change with what Windows says about it now.

<p align="center">
  <img src="docs/img/checked.png" width="49%" alt="A finished run: Windows was read back, all 52 changes are in place">
  <img src="docs/img/proof.png" width="49%" alt="The proof list of Privacy: each change with the value read from Windows, 12 of 26 in place">
</p>

Revert says what comes back before it starts, and a newer version announces itself in the top bar.

<p align="center">
  <img src="docs/img/revert.png" width="49%" alt="Revert asks first and says what comes back">
  <img src="docs/img/update.png" width="49%" alt="The update sheet">
</p>

## ⌨️ Shortcuts

| Action | Keys |
|---|---|
| The main action of the screen you are on: Debloat, Debloat now, Done | <kbd>Ctrl</kbd>+<kbd>Enter</kbd> |
| Go back to the recommended selection | <kbd>Ctrl</kbd>+<kbd>R</kbd> |
| Tick everything in the current area | <kbd>Ctrl</kbd>+<kbd>A</kbd> |
| Search the current area | <kbd>Ctrl</kbd>+<kbd>F</kbd> |
| Close the confirmation, the proof list or the list of selections, clear the search box, or return to the overview | <kbd>Esc</kbd> |

## ❓ FAQ

<details>
<summary><b>Can I undo it?</b></summary>

Yes. Press **Revert** on the overview after a run, or open **History** and press **Revert** on any earlier run. Settings always go back to the values they had. A service starts the way it did before, a scheduled task is enabled again, and a firewall rule the tool added is removed. Apps come back from the copy Windows itself keeps; if Windows no longer has one, History has a link to that app in the Microsoft Store. OneDrive is installed again, but your folders are not moved back into it: that is yours to choose in OneDrive after signing in.

One thing does not come back: when you turn off Recall, Windows deletes the snapshots it had saved. The tool says so before you confirm.
</details>

<details>
<summary><b>How do I know the changes are really in place?</b></summary>

Open an area and press **Proof**. The list shows every change of that area with what Windows itself says at that moment: the value of each setting, whether an app is installed, whether a service runs and how it starts, whether a scheduled task is enabled, whether a firewall rule is there and blocking. It is read from Windows when you open it, not taken from what the tool did. **Check again** reads it once more, and **Copy as text** puts the list on the clipboard with the full names, so you can keep it or compare it with what `regedit`, `services.msc` or `Get-NetFirewallRule` show.

After a run that changed something, the tool reads Windows back by itself and says how many of the changes are in place.

A dry run and the demo change nothing, so they prove nothing: the top bar says **Dry run** or **Demo** while one is on. And the proof shows that the switches are set. It does not watch the network, so it cannot show what Windows sends.
</details>

<details>
<summary><b>Does it stop all telemetry?</b></summary>

No, and it does not claim to. Ticked as recommended, it sets diagnostic data to the required level, which is the lowest that Windows 11 Home and Pro offer, and switches off the other things Windows collects about how you use the PC. If you want more, stop the telemetry service and block it in the firewall: both are on the Privacy page, unticked. Even then Windows Update, the Store, Defender and sign-in talk to Microsoft, and the tool leaves them alone.

On a PC in the Windows Insider Program the diagnostic data change is not ticked for you: preview builds stop arriving without the optional data.
</details>

<details>
<summary><b>Can I use the same picks on another PC?</b></summary>

Yes. On the overview, open the **Selection** box and choose **Save this selection...**, give it a name and switch on **Also save it as a file**. Copy that file to the other PC, and there choose **Selection → Open a selection file...**. The tool shows what will be ticked and what is left out, because an app is not installed there or a change is already done. Nothing changes until you press **Debloat**. The file lists the changes and the name you gave it, nothing about you or your PC.
</details>

<details>
<summary><b>Why does Windows ask for administrator permission?</b></summary>

Installing never needs it. A run asks once, and only if you ticked a machine-wide setting; those are marked **Needs administrator**. Everything else runs as you.
</details>

<details>
<summary><b>Settings now says "Some of these settings are managed by your organisation".</b></summary>

A few changes are set the way a company would set them, as a policy, because that is the only switch Windows offers: blocking Widgets, web results in Start search, the Edge settings, activity history, Recall, location and Find my device. Windows shows that line wherever a policy is in place, and Edge says it is managed. **Revert** removes them again.
</details>

<details>
<summary><b>Does it remove Edge, Defender or the Microsoft Store?</b></summary>

No. Edge stays installed because parts of Windows need it; the tool only stops it starting and running by itself. It does not touch Microsoft Defender Antivirus, Windows Update or the Store. The only thing it ever adds to Windows' firewall is the block rules of the Privacy page, and only if you tick them.
</details>

<details>
<summary><b>Will a Windows update bring things back?</b></summary>

It can. A big Windows update sometimes reinstalls an app, resets a setting, or switches a service or a scheduled task back on. Open Windows Debloater again: it lists only what is there now, and a setting it had switched off that is on again is marked **Back on**. One more press of **Debloat** deals with it.
</details>

<details>
<summary><b>What if a step never finishes?</b></summary>

Then that step is cut off and the run goes on. Windows can sit on the removal of an app for a long time while it is updating that app, which is common on a PC that was set up a few minutes ago. A step that takes long is named under the bar while it runs. One that does not finish in time is listed as failed, and after several app removals in a row that did not finish, the apps that are left are kept for later and the settings still go through. Press **Debloat** again in a few minutes: the tool only lists what is still to do.
</details>

<details>
<summary><b>Can I try it without changing anything?</b></summary>

Yes. Press <kbd>Win</kbd>+<kbd>R</kbd> and run `"%LocalAppData%\Programs\WindowsDebloater\WindowsDebloater.exe" -Demo`. Demo mode pretends everything still needs doing and changes nothing, so you can go through the whole window, Revert included. `-DryRun` does the same against the real state of your PC.
</details>

<details>
<summary><b>How do I turn off the update check?</b></summary>

**Settings → Check for updates when the tool opens**. With it off, nothing is asked of the internet until you press **Check for updates now** yourself. What the check sends is in [PRIVACY.md](PRIVACY.md).
</details>

<details>
<summary><b>Where does it keep its files?</b></summary>

The program is in `%LocalAppData%\Programs\WindowsDebloater`. Its history, with the old value of every setting it changed, is in `%LocalAppData%\WindowsDebloater`; that is what Revert reads. Your saved selections and what you last ticked are there too.
</details>

<details>
<summary><b>Has it been tested?</b></summary>

It is built and checked on Windows 11 Pro. The test suite runs the whole window in a dry run and installs, updates and uninstalls the program in a scratch folder. A second test applies everything for real inside Windows Sandbox and reverts it: on Windows 11 24H2 every setting, the telemetry service, the scheduled tasks and the firewall rules were changed and then put back exactly as they were. Two things have not been proven on a real PC yet: Revert bringing apps and OneDrive back, and the tool as a whole on Windows 11 Home, where some of the privacy settings are policies that Microsoft documents for Pro and up. Windows Sandbox or a virtual machine is the safe place to try it first.
</details>

## 🛠️ Build from source

There's nothing to install, because the C# compiler that ships with Windows is enough.

```powershell
git clone https://github.com/Coursion-Studio/windows-debloater.git
cd windows-debloater
.\WindowsDebloater.cmd -Demo                                      # run from source, changing nothing
powershell -ExecutionPolicy Bypass -File test\Run-Tests.ps1       # the tests
powershell -ExecutionPolicy Bypass -File scripts\build-exe.ps1    # -> bin\WindowsDebloater.exe and bin\WindowsDebloaterSetup.exe
```

The tests change nothing on the PC apart from a scratch registry key they create and delete. The installer is tried inside a temporary folder, away from the real Start menu and the list of installed apps.

| Path | What's inside |
|---|---|
| `src/Debloater.Engine.psm1` | Catalog, scan, apply, revert and the update check. No window code. |
| `src/Debloater.UI.ps1`, `src/ui/MainWindow.xaml` | The window: its behaviour, and its layout with every visual style. |
| `src/catalog/` | Everything the tool can change, as JSON. Adding an app or a setting is usually a change here plus its texts. |
| `src/lang/` | Texts, one file per language. To add a language, copy `en.json` and translate the values. The tests then walk the window in it and name every text that does not fit its place. |
| `exe/` | `WindowsDebloater.exe`: runs the scripts in `src` inside its own process. |
| `setup/` | `WindowsDebloaterSetup.exe`: install, update and uninstall. |
| `scripts/` | Building the programs, the release, the README pictures and the film at the top of this page. |
| `test/` | The tests, and one that applies every setting for real inside Windows Sandbox. |
| `.github/workflows/` | CI: the tests and a build of both programs on every push and pull request. |

How it works: the window never changes the PC itself. It writes a plan and starts hidden PowerShell workers, one without elevation for per-user changes and one elevated for machine-wide settings. Each worker reports progress as lines of JSON and records every change before making it, which is what Revert reads. A worker does not do the steps itself: it starts one more process for them and watches it, so a step that hangs can be cut off and the next one started.

Releases carry two signatures, and you need neither to build. The update signature is made with the private half of the update key, which only the maintainer has; a copy you build yourself will only accept updates signed with that key. The code signature, the one Windows reads, is added by the release script once a certificate has been chosen with `scripts\set-code-signing.ps1`: it signs both programs and the scripts they ship with. Until then releases are not code-signed, which is why SmartScreen warns.

## 🐛 Issues & feedback

Open an issue on this repo, or email [support@coursion.studio](mailto:support@coursion.studio).

## 📄 Licence

MIT. See [LICENSE.md](LICENSE.md). © 2026 Coursion Studio.
Questions: [support@coursion.studio](mailto:support@coursion.studio) · [coursion.studio](https://coursion.studio)
