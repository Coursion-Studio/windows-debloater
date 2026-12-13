# Writes docs\changes.md from the catalog, so the list of what Windows Debloater changes can never
# drift away from what the code actually does.
#
#   powershell -ExecutionPolicy Bypass -File scripts\build-docs.ps1

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Import-Module (Join-Path $root 'src\Debloater.Engine.psm1') -Force -DisableNameChecking
Initialize-DebloaterLanguage 'en'
$catalog = @(Get-DebloaterCatalog)

$pages = @(
    @{ Id = 'apps';     Groups = @('remove', 'optional', 'gaming') },
    @{ Id = 'ads';      Groups = @('promoted', 'start', 'tips', 'privacy') },
    @{ Id = 'privacy';  Groups = @('settings', 'senders', 'firewall') },
    @{ Id = 'edge';     Groups = @('edge', 'widgets') },
    @{ Id = 'look';     Groups = @('lock', 'desktop') },
    @{ Id = 'onedrive'; Groups = @('onedrive') }
)

$actionText = @{
    RemoveEdgeAutostart  = 'Removes the `MicrosoftEdgeAutoLaunch_*` values from `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`.'
    SetDesktopPicture    = 'Sets the desktop picture to `%SystemRoot%\Web\Wallpaper\Windows\img0.jpg` (`img19.jpg` in dark mode).'
    SetLockScreenPicture = 'Sets the lock screen picture to `%SystemRoot%\Web\Screen\img100.jpg`.'
    RemoveOneDrive       = 'Downloads online-only files, copies Desktop, Documents, Pictures, Music and Videos out of the OneDrive folder, runs the OneDrive uninstaller and points the known folders back at `%USERPROFILE%`.'
}

$lines = New-Object System.Collections.ArrayList
[void]$lines.Add('# What Windows Debloater changes')
[void]$lines.Add('')
[void]$lines.Add('This file is generated from `src/catalog` by `scripts/build-docs.ps1`. Do not edit it by hand.')
[void]$lines.Add('')
[void]$lines.Add('Windows Debloater only changes what you tick. Items marked **admin** are machine-wide and need the one administrator prompt; everything else applies to the signed-in user only.')
[void]$lines.Add('')
[void]$lines.Add('Where several changes share one row in the tool, the row is named first and its changes follow, each of which can be ticked on its own.')

# One change: its name and marks, then exactly what it does. $indent sets it under a row.
function Add-ItemLines {
    param($Item, [string]$Indent)
    $tags = @()
    if ($Item.Recommended) { $tags += 'recommended' }
    if (Test-DebloaterItemNeedsAdmin $Item) { $tags += '**admin**' }
    $suffix = ''
    if ($tags.Count -gt 0) { $suffix = ' (' + ($tags -join ', ') + ')' }
    [void]$lines.Add($Indent + '- **' + (Get-DebloaterItemTitle $Item) + '**' + $suffix)
    $inner = $Indent + '  - '
    foreach ($package in @($Item.Packages)) { [void]$lines.Add($inner + 'removes the app package `' + $package + '`') }
    foreach ($entry in @($Item.Registry)) {
        [void]$lines.Add($inner + 'sets `' + $entry.Path + '\' + $entry.Name + '` to `' + $entry.Value + '`')
    }
    foreach ($action in @($Item.Actions)) { [void]$lines.Add($inner + $actionText[$action]) }
    foreach ($name in @($Item.Services)) { [void]$lines.Add($inner + 'stops the service `' + $name + '` and sets it to Disabled') }
    foreach ($path in @($Item.Tasks)) { [void]$lines.Add($inner + 'disables the scheduled task `' + $path + '`') }
    foreach ($rule in @($Item.Firewall)) {
        if ($rule.Service) {
            [void]$lines.Add($inner + 'adds the outbound block rule `' + $rule.Name + '` to Windows Firewall, for the service `' + $rule.Service + '`')
        } else {
            [void]$lines.Add($inner + 'adds the outbound block rule `' + $rule.Name + '` to Windows Firewall, for `' + $rule.Program + '`')
        }
    }
}

foreach ($page in $pages) {
    [void]$lines.Add('')
    [void]$lines.Add('## ' + (Get-DebloaterText ('nav.' + $page.Id)))
    foreach ($group in $page.Groups) {
        $items = @($catalog | Where-Object { $_.Page -eq $page.Id -and $_.Group -eq $group })
        if ($items.Count -eq 0) { continue }
        [void]$lines.Add('')
        [void]$lines.Add('### ' + (Get-DebloaterText ('group.' + $page.Id + '.' + $group)))
        [void]$lines.Add('')
        $rows = @{}
        foreach ($item in $items) {
            if (-not $item.Row) { Add-ItemLines $item ''; continue }
            # A row is written out where its first change stands.
            if ($rows.ContainsKey($item.Row)) { continue }
            $rows[$item.Row] = $true
            [void]$lines.Add('- ' + (Get-DebloaterRowTitle $item.Row))
            foreach ($part in @($items | Where-Object { $_.Row -eq $item.Row })) { Add-ItemLines $part '  ' }
        }
    }
}
[void]$lines.Add('')

$target = Join-Path $root 'docs\changes.md'
[IO.File]::WriteAllText($target, ($lines -join "`n"), (New-Object System.Text.UTF8Encoding($false)))
Write-Host "Wrote $target ($($catalog.Count) items)"
