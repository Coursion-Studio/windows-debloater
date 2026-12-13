# What Windows Debloater changes

This file is generated from `src/catalog` by `scripts/build-docs.ps1`. Do not edit it by hand.

Windows Debloater only changes what you tick. Items marked **admin** are machine-wide and need the one administrator prompt; everything else applies to the signed-in user only.

Where several changes share one row in the tool, the row is named first and its changes follow, each of which can be ticked on its own.

## Apps

### Safe to remove

- **Clipchamp** (recommended)
  - removes the app package `Clipchamp.Clipchamp`
- **Solitaire Collection** (recommended)
  - removes the app package `Microsoft.MicrosoftSolitaireCollection`
- **Candy Crush games** (recommended)
  - removes the app package `king.com.CandyCrushSaga`
  - removes the app package `king.com.CandyCrushSodaSaga`
  - removes the app package `king.com.CandyCrushFriends`
- **News** (recommended)
  - removes the app package `Microsoft.BingNews`
- **Weather** (recommended)
  - removes the app package `Microsoft.BingWeather`
- **Bing Search** (recommended)
  - removes the app package `Microsoft.BingSearch`
- **Widgets and news feed** (recommended)
  - removes the app package `MicrosoftWindows.Client.WebExperience`
  - removes the app package `Microsoft.WidgetsPlatformRuntime`
  - removes the app package `Microsoft.StartExperiencesApp`
- **Maps** (recommended)
  - removes the app package `Microsoft.WindowsMaps`
- **Movies & TV** (recommended)
  - removes the app package `Microsoft.ZuneVideo`
- **People** (recommended)
  - removes the app package `Microsoft.People`
- **Mail and Calendar (old)** (recommended)
  - removes the app package `microsoft.windowscommunicationsapps`
- **Microsoft To Do** (recommended)
  - removes the app package `Microsoft.Todos`
- **Power Automate** (recommended)
  - removes the app package `Microsoft.PowerAutomateDesktop`
- **Dev Home** (recommended)
  - removes the app package `Microsoft.Windows.DevHome`
- **Get Help** (recommended)
  - removes the app package `Microsoft.GetHelp`
- **Tips** (recommended)
  - removes the app package `Microsoft.Getstarted`
- **Feedback Hub** (recommended)
  - removes the app package `Microsoft.WindowsFeedbackHub`
- **Quick Assist** (recommended)
  - removes the app package `MicrosoftCorporationII.QuickAssist`
- **Edge Game Assist** (recommended)
  - removes the app package `Microsoft.Edge.GameAssist`
- **Cortana** (recommended)
  - removes the app package `Microsoft.549981C3F5F10`
- **Skype** (recommended)
  - removes the app package `Microsoft.SkypeApp`
- **Mixed Reality Portal** (recommended)
  - removes the app package `Microsoft.MixedReality.Portal`
- **3D Viewer** (recommended)
  - removes the app package `Microsoft.Microsoft3DViewer`

### Your call

- **Outlook (new)**
  - removes the app package `Microsoft.OutlookForWindows`
- **Microsoft Teams**
  - removes the app package `MicrosoftTeams`
  - removes the app package `MSTeams`
- **Copilot**
  - removes the app package `Microsoft.Copilot`
- **Microsoft 365 hub**
  - removes the app package `Microsoft.MicrosoftOfficeHub`
- **Phone Link**
  - removes the app package `Microsoft.YourPhone`
  - removes the app package `MicrosoftWindows.CrossDevice`
- **Sticky Notes**
  - removes the app package `Microsoft.MicrosoftStickyNotes`
- **Sound Recorder**
  - removes the app package `Microsoft.WindowsSoundRecorder`
- **Clock**
  - removes the app package `Microsoft.WindowsAlarms`
- **Camera**
  - removes the app package `Microsoft.WindowsCamera`
- **LinkedIn**
  - removes the app package `7EE7776C.LinkedInforWindows`
- **Spotify**
  - removes the app package `SpotifyAB.SpotifyMusic`
- **Disney+**
  - removes the app package `Disney.37853FC22B2CE`
- **Prime Video**
  - removes the app package `AmazonVideo.PrimeVideo`
- **Netflix**
  - removes the app package `4DF9E0F8.Netflix`
- **TikTok**
  - removes the app package `BytedancePte.Ltd.TikTok`
- **Facebook and Instagram**
  - removes the app package `Facebook.Facebook`
  - removes the app package `Facebook.InstagramBeta`

### Xbox and gaming

- **Xbox app**
  - removes the app package `Microsoft.GamingApp`
- **Xbox Game Bar**
  - removes the app package `Microsoft.XboxGamingOverlay`
  - removes the app package `Microsoft.XboxGameOverlay`
- **Xbox sign-in helpers**
  - removes the app package `Microsoft.Xbox.TCUI`
  - removes the app package `Microsoft.XboxIdentityProvider`
  - removes the app package `Microsoft.XboxSpeechToTextOverlay`
- **Stop Game Bar pop-ups**
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR\AppCaptureEnabled` to `0`
  - sets `HKCU\System\GameConfigStore\GameDVR_Enabled` to `0`
  - sets `HKCU\Software\Microsoft\GameBar\UseNexusForGameBarEnabled` to `0`

## Ads and suggestions

### Promoted apps

- **Stop Windows installing promoted apps** (recommended)
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\SilentInstalledAppsEnabled` to `0`
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\PreInstalledAppsEnabled` to `0`
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\OemPreInstalledAppsEnabled` to `0`

### Start menu and search

- **No app suggestions in Start** (recommended)
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\SystemPaneSuggestionsEnabled` to `0`
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\SubscribedContent-338388Enabled` to `0`
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\Start_IrisRecommendations` to `0`
- **No account reminders in Start** (recommended)
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\Start_AccountNotifications` to `0`
- **No web results in Start search** (recommended, **admin**)
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\Search\BingSearchEnabled` to `0`
  - sets `HKCU\Software\Policies\Microsoft\Windows\Explorer\DisableSearchBoxSuggestions` to `1`

### Tips and nags

- **No tips and welcome screens** (recommended)
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\SoftLandingEnabled` to `0`
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\SubscribedContent-338389Enabled` to `0`
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\SubscribedContent-310093Enabled` to `0`
- **No "finish setting up your device" screen** (recommended)
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement\ScoobeSystemSettingEnabled` to `0`
- **No suggested notifications** (recommended)
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.SystemToast.Suggested\Enabled` to `0`
- **No suggestions in Settings** (recommended)
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\SubscribedContent-338393Enabled` to `0`
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\SubscribedContent-353694Enabled` to `0`
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\SubscribedContent-353696Enabled` to `0`
- **No ads in File Explorer** (recommended)
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\ShowSyncProviderNotifications` to `0`

### Personalised ads

- **Turn off the advertising ID** (recommended)
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo\Enabled` to `0`
- **No tailored experiences** (recommended)
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\Privacy\TailoredExperiencesWithDiagnosticDataEnabled` to `0`

## Privacy

### Switched off in Windows

- Send only the required diagnostic data
  - **No optional diagnostic data** (recommended, **admin**)
    - sets `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection\AllowTelemetry` to `1`
    - sets `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection\MaxTelemetryAllowed` to `1`
    - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\Diagnostics\DiagTrack\ShowedToastAtLevel` to `1`
  - **No feedback questions from Windows** (recommended)
    - sets `HKCU\Software\Microsoft\Siuf\Rules\NumberOfSIUFInPeriod` to `0`
- Keep typing, handwriting and speech on this PC
  - **Don't send typing and handwriting samples** (recommended)
    - sets `HKCU\Software\Microsoft\Input\TIPC\Enabled` to `0`
  - **No personal dictionary from what I type** (recommended)
    - sets `HKCU\Software\Microsoft\InputPersonalization\RestrictImplicitInkCollection` to `1`
    - sets `HKCU\Software\Microsoft\InputPersonalization\RestrictImplicitTextCollection` to `1`
    - sets `HKCU\Software\Microsoft\InputPersonalization\TrainedDataStore\HarvestContacts` to `0`
    - sets `HKCU\Software\Microsoft\Personalization\Settings\AcceptedPrivacyPolicy` to `0`
  - **Turn off online speech recognition** (recommended)
    - sets `HKCU\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy\HasAccepted` to `0`
- No activity or search history
  - **No activity history** (recommended, **admin**)
    - sets `HKLM\SOFTWARE\Policies\Microsoft\Windows\System\PublishUserActivities` to `0`
    - sets `HKLM\SOFTWARE\Policies\Microsoft\Windows\System\UploadUserActivities` to `0`
    - sets `HKLM\SOFTWARE\Policies\Microsoft\Windows\System\EnableActivityFeed` to `0`
  - **Don't track which apps I open** (recommended)
    - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\Start_TrackProgs` to `0`
  - **No search history on this PC** (recommended)
    - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings\IsDeviceSearchHistoryEnabled` to `0`
  - **Don't search my Microsoft account from the taskbar** (recommended)
    - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings\IsMSACloudSearchEnabled` to `0`
    - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\SearchSettings\IsAADCloudSearchEnabled` to `0`
- Stop Edge sending browsing data to Microsoft
  - **No diagnostic data from Edge** (recommended, **admin**)
    - sets `HKLM\SOFTWARE\Policies\Microsoft\Edge\DiagnosticData` to `0`
  - **Don't use my browsing for ads and news** (recommended, **admin**)
    - sets `HKLM\SOFTWARE\Policies\Microsoft\Edge\PersonalizationReportingEnabled` to `0`
  - **No feedback prompts in Edge** (recommended, **admin**)
    - sets `HKLM\SOFTWARE\Policies\Microsoft\Edge\UserFeedbackAllowed` to `0`
- **Turn off Recall snapshots** (**admin**)
  - sets `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI\DisableAIDataAnalysis` to `1`
- **Don't send error reports** (**admin**)
  - sets `HKLM\SOFTWARE\Microsoft\Windows\Windows Error Reporting\Disabled` to `1`
- Turn off location
  - **No location for Windows and apps** (**admin**)
    - sets `HKLM\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors\DisableLocation` to `1`
  - **Turn off Find my device** (**admin**)
    - sets `HKLM\SOFTWARE\Policies\Microsoft\FindMyDevice\AllowFindMyDevice` to `0`

### Stop the senders

- **Stop the telemetry service** (**admin**)
  - stops the service `DiagTrack` and sets it to Disabled
- Stop the collector tasks
  - **No app compatibility scan** (**admin**)
    - disables the scheduled task `\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser`
    - disables the scheduled task `\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser Exp`
  - **No app list for Windows Backup** (**admin**)
    - disables the scheduled task `\Microsoft\Windows\Application Experience\MareBackup`
  - **No usage data upload** (**admin**)
    - disables the scheduled task `\Microsoft\Windows\Customer Experience Improvement Program\Consolidator`
  - **No USB usage report** (**admin**)
    - disables the scheduled task `\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip`
  - **No disk health report** (**admin**)
    - disables the scheduled task `\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector`
  - **No downloads for feedback questions** (**admin**)
    - disables the scheduled task `\Microsoft\Windows\Feedback\Siuf\DmClient`
    - disables the scheduled task `\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload`
  - **No upload of queued error reports** (**admin**)
    - disables the scheduled task `\Microsoft\Windows\Windows Error Reporting\QueueReporting`

### Block in the firewall

- Block the senders
  - **Block the telemetry service** (**admin**)
    - adds the outbound block rule `Windows Debloater: DiagTrack` to Windows Firewall, for the service `DiagTrack`
  - **Block error reporting** (**admin**)
    - adds the outbound block rule `Windows Debloater: wermgr.exe` to Windows Firewall, for `%SystemRoot%\System32\wermgr.exe`
    - adds the outbound block rule `Windows Debloater: WerFault.exe` to Windows Firewall, for `%SystemRoot%\System32\WerFault.exe`
    - adds the outbound block rule `Windows Debloater: wermgr.exe (32-bit)` to Windows Firewall, for `%SystemRoot%\SysWOW64\wermgr.exe`
    - adds the outbound block rule `Windows Debloater: WerFault.exe (32-bit)` to Windows Firewall, for `%SystemRoot%\SysWOW64\WerFault.exe`

## Edge and widgets

### Microsoft Edge

- **Stop Edge starting with Windows** (recommended)
  - Removes the `MicrosoftEdgeAutoLaunch_*` values from `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`.
- **Turn off Edge startup boost** (recommended, **admin**)
  - sets `HKLM\SOFTWARE\Policies\Microsoft\Edge\StartupBoostEnabled` to `0`
- **Stop Edge running in the background** (recommended, **admin**)
  - sets `HKLM\SOFTWARE\Policies\Microsoft\Edge\BackgroundModeEnabled` to `0`

### Widgets

- **Block Widgets** (recommended, **admin**)
  - sets `HKLM\SOFTWARE\Policies\Microsoft\Dsh\AllowNewsAndInterests` to `0`
  - sets `HKLM\SOFTWARE\Policies\Microsoft\Dsh\DisableWidgetsBoard` to `1`
- **No widgets on the lock screen** (recommended, **admin**)
  - sets `HKLM\SOFTWARE\Policies\Microsoft\Dsh\DisableWidgetsOnLockScreen` to `1`

## Desktop and lock screen

### Lock screen

- **No tips on the lock screen** (recommended)
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\RotatingLockScreenOverlayEnabled` to `0`
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\SubscribedContent-338387Enabled` to `0`
- **Plain lock screen picture**
  - sets `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\RotatingLockScreenEnabled` to `0`
  - Sets the lock screen picture to `%SystemRoot%\Web\Screen\img100.jpg`.

### Desktop

- **Standard desktop picture**
  - Sets the desktop picture to `%SystemRoot%\Web\Wallpaper\Windows\img0.jpg` (`img19.jpg` in dark mode).

## OneDrive

### OneDrive

- **Remove OneDrive and move folders back**
  - Downloads online-only files, copies Desktop, Documents, Pictures, Music and Videos out of the OneDrive folder, runs the OneDrive uninstaller and points the known folders back at `%USERPROFILE%`.
