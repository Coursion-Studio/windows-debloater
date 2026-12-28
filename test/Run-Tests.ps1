# Runs every check that can run without changing the PC.
#
#   powershell -ExecutionPolicy Bypass -File test\Run-Tests.ps1
#
# What it touches: a scratch registry key (HKCU\Software\DebloaterSelfTest) that it creates
# and deletes, a temporary folder, and bin\, where it builds the two programs. The
# installer is tried inside the temporary folder and the scratch key, so the real Start
# menu and the list of installed apps are left alone. The window test runs in demo mode
# off-screen and changes nothing. Use -SkipWindow to leave the window tests out.

param([switch]$SkipWindow)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$src = Join-Path $root 'src'
$script:Passed = 0
$script:Failed = 0

function Check {
    param([string]$Name, [scriptblock]$Test)
    try {
        & $Test
        $script:Passed++
        Write-Host "PASS  $Name"
    } catch {
        $script:Failed++
        Write-Host "FAIL  $Name"
        Write-Host "      $($_.Exception.Message)"
    }
}

function Assert {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw $Message }
}

$scripts = @(Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object {
    $_.Extension -in '.ps1', '.psm1' -and $_.FullName -notlike '*\dist\*' -and $_.FullName -notlike '*\bin\*' })
$jsonFiles = @(Get-ChildItem -LiteralPath $src -Recurse -File -Filter '*.json')

# ---------------------------------------------------------------- Source files

Check 'scripts parse without errors' {
    foreach ($file in $scripts) {
        $tokens = $null; $errors = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors)
        Assert (@($errors).Count -eq 0) ("{0}: {1}" -f $file.Name, (@($errors | ForEach-Object { $_.Message }) -join '; '))
    }
}

Check 'scripts are plain ASCII (Windows PowerShell reads them correctly)' {
    foreach ($file in $scripts) {
        $text = [IO.File]::ReadAllText($file.FullName)
        Assert (-not [regex]::IsMatch($text, '[^\x00-\x7F]')) "$($file.Name) contains non-ASCII characters"
    }
}

Check 'the helper code compiles and is plain ASCII' {
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml
    foreach ($name in 'ViewModels.cs', 'Motion.cs') {
        $file = Join-Path $src ('ui\' + $name)
        $text = [IO.File]::ReadAllText($file)
        Assert (-not [regex]::IsMatch($text, '[^\x00-\x7F]')) "$name contains non-ASCII characters"
    }
    # Built the way the window builds them; a mistake in either stops the window opening.
    Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $src 'ui\ViewModels.cs')))
    Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $src 'ui\Motion.cs'))) `
        -ReferencedAssemblies PresentationFramework, PresentationCore, WindowsBase, System.Xaml
    Assert ($null -ne ('Debloater.Ui.Glide' -as [type])) 'Motion.cs did not produce its types'
}

Check 'JSON files load' {
    foreach ($file in $jsonFiles) {
        try { [void](Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json) }
        catch { throw "$($file.Name): $($_.Exception.Message)" }
    }
}

Import-Module (Join-Path $src 'Debloater.Engine.psm1') -Force -DisableNameChecking
Initialize-DebloaterLanguage 'en'
$catalog = @(Get-DebloaterCatalog)

$pages = @{
    apps     = @('remove', 'optional', 'gaming')
    ads      = @('promoted', 'start', 'tips', 'privacy')
    privacy  = @('settings', 'senders', 'firewall')
    edge     = @('edge', 'widgets')
    look     = @('lock', 'desktop')
    onedrive = @('onedrive')
}
$knownActions = @('RemoveEdgeAutostart', 'SetDesktopPicture', 'SetLockScreenPicture', 'RemoveOneDrive')

# ---------------------------------------------------------------- Catalog

Check 'catalog ids are unique' {
    $duplicates = @($catalog | Group-Object Id | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
    Assert ($duplicates.Count -eq 0) ("duplicate ids: " + ($duplicates -join ', '))
}

Check 'every catalog item is well formed' {
    foreach ($item in $catalog) {
        Assert ($pages.ContainsKey($item.Page)) "$($item.Id): unknown page '$($item.Page)'"
        Assert ($pages[$item.Page] -contains $item.Group) "$($item.Id): unknown group '$($item.Group)'"
        $work = @($item.Packages).Count + @($item.Registry).Count + @($item.Actions).Count +
            @($item.Services).Count + @($item.Tasks).Count + @($item.Firewall).Count
        Assert ($work -gt 0) "$($item.Id): nothing to do"
        if ($item.Kind -eq 'app') { Assert ([bool]$item.Title) "$($item.Id): no title" }
        foreach ($entry in @($item.Registry)) {
            Assert ($entry.Path -match '^(HKCU|HKLM)\\') "$($item.Id): bad registry path $($entry.Path)"
            Assert ([bool]$entry.Name) "$($item.Id): registry entry without a name"
            Assert ($null -ne $entry.Value) "$($item.Id): registry entry without a value"
            Assert ($entry.Type -in 'DWord', 'String') "$($item.Id): registry entry of an unknown type"
            if ($entry.Type -eq 'DWord') { Assert ("$($entry.Value)" -match '^\d+$') "$($item.Id): $($entry.Name) is a number in the registry, but its value is not" }
        }
        foreach ($action in @($item.Actions)) {
            Assert ($knownActions -contains $action) "$($item.Id): unknown action $action"
        }
        foreach ($name in @($item.Services)) { Assert ($name -match '^[A-Za-z0-9_.-]+$') "$($item.Id): bad service name $name" }
        # A task is named with the folders it sits in, and only ones that ship with Windows.
        foreach ($path in @($item.Tasks)) { Assert ($path -like '\Microsoft\Windows\*\*') "$($item.Id): bad task path $path" }
        foreach ($rule in @($item.Firewall)) {
            Assert ($rule.Name -like 'Windows Debloater: *') "$($item.Id): a firewall rule must carry the tool's name"
            Assert ($rule.Program -match '^%SystemRoot%\\(System32|SysWOW64)\\[^\\]+\.exe$') "$($item.Id): a firewall rule must name a program in System32 or SysWOW64"
        }
    }
}

# A firewall rule is found again by its name, and Revert removes it by its name.
Check 'no two firewall rules share a name' {
    $names = @($catalog | ForEach-Object { @($_.Firewall) } | ForEach-Object { $_.Name })
    Assert (@($names | Sort-Object -Unique).Count -eq $names.Count) 'two firewall rules have the same name'
}

# Changes that share a row are shown together and ticked together, so they have to
# stand in the same place and be recommended alike.
Check 'the changes of a row belong together' {
    foreach ($row in @($catalog | Where-Object { $_.Row } | Group-Object Row)) {
        $first = $row.Group[0]
        foreach ($item in $row.Group) {
            Assert ($item.Page -eq $first.Page -and $item.Group -eq $first.Group) "$($item.Id): not in the same group as the rest of row $($row.Name)"
            Assert ($item.Recommended -eq $first.Recommended) "$($item.Id): the changes of row $($row.Name) are not recommended alike"
        }
        Assert (@($catalog | Where-Object { $_.Id -eq $row.Name }).Count -eq 0) "row $($row.Name) has the id of a change"
    }
}

# The Privacy area is shown as tiles, one for each row. So every change there has a
# row, and every row has the picture its tile shows.
Check 'every change of a tiled area has a row, and every row a picture' {
    foreach ($item in @($catalog | Where-Object { $_.Page -eq 'privacy' })) {
        Assert ([bool]$item.Row) "$($item.Id): a change of the Privacy area needs a row"
    }
    foreach ($row in @($catalog | Where-Object { $_.Row } | ForEach-Object { $_.Row } | Sort-Object -Unique)) {
        Assert (Test-Path -LiteralPath (Join-Path $src ('ui\icons\rows\' + $row + '.png'))) "missing ui\icons\rows\$row.png"
    }
    foreach ($file in @(Get-ChildItem -LiteralPath (Join-Path $src 'ui\icons\rows') -Filter '*.png')) {
        Assert (@($catalog | Where-Object { $_.Row -eq $file.BaseName }).Count -gt 0) "ui\icons\rows\$($file.Name) belongs to no row"
    }
}

Check 'machine-wide entries are marked as needing administrator' {
    foreach ($item in $catalog) {
        foreach ($entry in @($item.Registry)) {
            if ($entry.Path -like 'HKLM\*' -or $entry.Path -like 'HKCU\Software\Policies\*') {
                Assert ([bool]$entry.Admin) "$($item.Id): $($entry.Name) should need administrator"
            }
        }
        # Services, scheduled tasks and firewall rules are the elevated worker's.
        if ((@($item.Services).Count + @($item.Tasks).Count + @($item.Firewall).Count) -gt 0) {
            Assert (Test-DebloaterItemNeedsAdmin $item) "$($item.Id) should need administrator"
            Assert (Test-DebloaterItemHasScope $item 'Admin') "$($item.Id) has nothing for the elevated worker"
        }
    }
}

# ---------------------------------------------------------------- Languages

$languages = @{}
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $src 'lang') -Filter '*.json') {
    $table = @{}
    $object = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($p in $object.PSObject.Properties) { $table[$p.Name] = [string]$p.Value }
    $languages[$file.BaseName] = $table
}

Check 'every language has the same keys as English' {
    $english = $languages['en']
    foreach ($code in $languages.Keys) {
        $missing = @($english.Keys | Where-Object { -not $languages[$code].ContainsKey($_) })
        $extra = @($languages[$code].Keys | Where-Object { -not $english.ContainsKey($_) })
        Assert ($missing.Count -eq 0) ("$code is missing: " + ($missing -join ', '))
        Assert ($extra.Count -eq 0) ("$code has unknown keys: " + ($extra -join ', '))
    }
}

Check 'translations keep the same {0} placeholders' {
    $english = $languages['en']
    foreach ($code in $languages.Keys) {
        foreach ($key in $english.Keys) {
            $want = @([regex]::Matches($english[$key], '\{\d\}') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join ''
            $have = @([regex]::Matches($languages[$code][$key], '\{\d\}') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join ''
            Assert ($want -eq $have) ($code + ' / ' + $key + ': placeholders differ')
        }
    }
}

Check 'texts shown with a number have a wording for one and for many' {
    $english = $languages['en']
    $source = Get-Content -LiteralPath (Join-Path $src 'Debloater.UI.ps1') -Raw
    $keys = @([regex]::Matches($source, "TN '([a-z.]+)'") | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
    # The rows of a finished overview build their key from the page.
    $keys += 'card.fin.apps', 'card.fin.ads', 'card.fin.privacy', 'card.fin.edge', 'card.fin.look'
    Assert ($keys.Count -gt 8) 'the numbered texts were not found in the window code'
    foreach ($key in $keys) {
        Assert ($english.ContainsKey($key)) ('missing ' + $key)
        Assert ($english[$key] -match '\{0\}') ($key + ' has no {0} for the number')
        Assert ($english.ContainsKey($key + '.one')) ('missing ' + $key + '.one')
    }
}

Check 'every item, page and group has its texts' {
    $english = $languages['en']
    foreach ($page in $pages.Keys) {
        Assert ($english.ContainsKey("nav.$page")) "missing nav.$page"
        Assert ($english.ContainsKey("page.$page.intro")) "missing page.$page.intro"
        foreach ($group in $pages[$page]) { Assert ($english.ContainsKey("group.$page.$group")) "missing group.$page.$group" }
    }
    foreach ($page in $pages.Keys) {
        # What stands on the overview, in the question before a run, and over its lane.
        if ($page -ne 'onedrive') {
            Assert ($english.ContainsKey("card.fin.$page")) "missing card.fin.$page"
            Assert ($english.ContainsKey("confirm.row.$page")) "missing confirm.row.$page"
        }
        Assert ($english.ContainsKey("progress.area.$page")) "missing progress.area.$page"
    }
    foreach ($item in $catalog) {
        if ($item.Kind -eq 'app') {
            if ($item.NoteKey) { Assert ($english.ContainsKey($item.NoteKey)) "missing $($item.NoteKey)" }
        } else {
            Assert ($english.ContainsKey("item.$($item.Id).title")) "missing item.$($item.Id).title"
            # A change inside a row has a title only. The row carries the rest: its name,
            # a few words for what ticking it comes to, and a sentence about it.
            if ($item.Row) {
                foreach ($part in 'title', 'out', 'desc') {
                    Assert ($english.ContainsKey("row.$($item.Row).$part")) "missing row.$($item.Row).$part"
                }
                Assert (-not $english.ContainsKey("item.$($item.Id).desc")) "item.$($item.Id).desc is never shown"
            } else {
                Assert ($english.ContainsKey("item.$($item.Id).desc")) "missing item.$($item.Id).desc"
            }
        }
    }
    # No text is left behind for a row or an item that is gone.
    $rowIds = @($catalog | Where-Object { $_.Row } | ForEach-Object { $_.Row } | Sort-Object -Unique)
    foreach ($key in @($english.Keys | Where-Object { $_ -match '^row\..+\.(title|out|desc)$' })) {
        $rowId = $key -replace '^row\.', '' -replace '\.(title|out|desc)$', ''
        Assert ($rowIds -contains $rowId) "$key belongs to no row"
    }
    foreach ($key in @($english.Keys | Where-Object { $_ -like 'item.*.title' })) {
        $itemId = $key -replace '^item\.', '' -replace '\.title$', ''
        Assert (@($catalog | Where-Object { $_.Id -eq $itemId }).Count -eq 1) "$key belongs to no item"
    }
}

# ---------------------------------------------------------------- Engine

Check 'scan returns a state for every item' {
    $state = Get-DebloaterState -Catalog $catalog
    foreach ($item in $catalog) {
        Assert ($state.ContainsKey($item.Id)) "no state for $($item.Id)"
        Assert ($state[$item.Id].State -in 'todo', 'done', 'absent') "bad state for $($item.Id)"
    }
}

Check 'an elevated worker reaches the user hive through HKEY_USERS' {
    Assert ((Resolve-DebloaterRegPath 'HKCU\Software\X' 'S-1-5-21-1') -eq 'Registry::HKEY_USERS\S-1-5-21-1\Software\X') 'HKCU with SID'
    Assert ((Resolve-DebloaterRegPath 'HKCU\Software\X' $null) -eq 'Registry::HKEY_CURRENT_USER\Software\X') 'HKCU without SID'
    Assert ((Resolve-DebloaterRegPath 'HKLM\SOFTWARE\X' 'S-1-5-21-1') -eq 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\X') 'HKLM'
}

$scratchKey = 'HKCU:\Software\DebloaterSelfTest'
$scratchItem = [pscustomobject]@{
    Id = 'test.scratch'; Kind = 'tweak'; Page = 'ads'; Group = 'tips'; Recommended = $false
    Title = ''; NoteKey = ''; Packages = @(); Actions = @()
    Registry = @(
        [pscustomobject]@{ Path = 'HKCU\Software\DebloaterSelfTest\Key'; Name = 'Existing'; Value = 0; Type = 'DWord'; Admin = $false },
        [pscustomobject]@{ Path = 'HKCU\Software\DebloaterSelfTest\Key'; Name = 'Fresh'; Value = 1; Type = 'DWord'; Admin = $false },
        [pscustomobject]@{ Path = 'HKCU\Software\DebloaterSelfTest\Other'; Name = 'Elsewhere'; Value = 1; Type = 'DWord'; Admin = $false }
    )
}

function Reset-Scratch {
    if (Test-Path $scratchKey) { Remove-Item -Path $scratchKey -Recurse -Force }
    [void](New-Item -Path "$scratchKey\Key" -Force)
    [void](New-ItemProperty -Path "$scratchKey\Key" -Name 'Existing' -Value 5 -PropertyType DWord -Force)
    [void](New-ItemProperty -Path "$scratchKey\Key" -Name 'Untouched' -Value 'keep me' -PropertyType String -Force)
}

function Get-Scratch {
    param([string]$SubKey, [string]$Name)
    return (Get-DebloaterRegValue ("Registry::HKEY_CURRENT_USER\Software\DebloaterSelfTest\" + $SubKey) $Name)
}

Check 'a dry run changes nothing and records nothing' {
    Reset-Scratch
    $journal = New-Object System.Collections.ArrayList
    $messages = @(Invoke-DebloaterItem $scratchItem 'User' $null $true $journal)
    Assert ($journal.Count -eq 0) 'journal is not empty'
    Assert ((Get-Scratch 'Key' 'Existing').Value -eq 5) 'Existing was changed'
    Assert (-not (Get-Scratch 'Key' 'Fresh').Exists) 'Fresh was created'
    Assert ($messages.Count -eq 3) "expected 3 messages, got $($messages.Count)"
}

Check 'apply sets the values and records the old ones' {
    Reset-Scratch
    $script:scratchJournal = New-Object System.Collections.ArrayList
    [void](Invoke-DebloaterItem $scratchItem 'User' $null $false $script:scratchJournal)
    Assert ((Get-Scratch 'Key' 'Existing').Value -eq 0) 'Existing not set'
    Assert ((Get-Scratch 'Key' 'Fresh').Value -eq 1) 'Fresh not set'
    Assert ((Get-Scratch 'Other' 'Elsewhere').Value -eq 1) 'Elsewhere not set'
    Assert ((Get-Scratch 'Key' 'Untouched').Value -eq 'keep me') 'an unrelated value was lost'
    Assert ($script:scratchJournal.Count -eq 3) 'journal should have 3 entries'
}

Check 'applying again does nothing' {
    $journal = New-Object System.Collections.ArrayList
    [void](Invoke-DebloaterItem $scratchItem 'User' $null $false $journal)
    Assert ($journal.Count -eq 0) 'second apply recorded changes'
}

Check 'undo survives a round trip through the journal file and restores everything' {
    $file = Join-Path $env:TEMP ('debloater-journal-' + [guid]::NewGuid().ToString('N') + '.json')
    try {
        Write-DebloaterJson $script:scratchJournal.ToArray() $file
        $entries = @(Read-DebloaterJson $file)
        for ($i = $entries.Count - 1; $i -ge 0; $i--) { [void](Undo-DebloaterEntry $entries[$i]) }
    } finally {
        if (Test-Path $file) { Remove-Item -LiteralPath $file -Force }
    }
    Assert ((Get-Scratch 'Key' 'Existing').Value -eq 5) 'Existing not restored'
    Assert (-not (Get-Scratch 'Key' 'Fresh').Exists) 'Fresh not removed'
    Assert (-not (Get-Scratch 'Other' 'Elsewhere').Exists) 'Elsewhere not removed'
    Assert ((Get-Scratch 'Key' 'Untouched').Value -eq 'keep me') 'an unrelated value was lost'
}

# A worker can be stopped in the middle of a step, when the step hangs. What it changed
# up to then has to be on file by then, or Revert would not know about it.
Check 'a worker writes every note to its file as it makes it, and one that carries on keeps the notes of the one before' {
    Reset-Scratch
    $file = Join-Path $env:TEMP ('debloater-journal-' + [guid]::NewGuid().ToString('N') + '.json')
    try {
        $journal = Open-DebloaterJournal $file
        Assert (-not (Test-Path $file)) 'a journal with nothing in it was written'
        [void](Invoke-DebloaterItem $scratchItem 'User' $null $false $journal)
        Assert ($journal.Count -eq 3) 'the journal should have 3 entries'
        Assert (@(Read-DebloaterJson $file | ForEach-Object { $_ }).Count -eq 3) 'the file does not hold every note'
        Assert (-not (Test-Path ($file + '.new'))) 'a half-written journal was left behind'
        Close-DebloaterJournal

        # The worker that takes over finds those notes and adds its own.
        $second = Open-DebloaterJournal $file
        Assert ($second.Count -eq 3) 'the notes of the worker before were not taken over'
        Add-DebloaterJournal $second ([pscustomobject]@{ Kind = 'task'; Item = 'x'; Path = '\Test' })
        $onFile = @(Read-DebloaterJson $file | ForEach-Object { $_ })
        Assert ($onFile.Count -eq 4 -and $onFile[0].Kind -eq 'reg' -and $onFile[3].Kind -eq 'task') 'a note was lost or put out of order when a worker carried on'
        Close-DebloaterJournal

        # Outside a worker nothing is written anywhere.
        $loose = New-Object System.Collections.ArrayList
        Add-DebloaterJournal $loose ([pscustomobject]@{ Kind = 'task'; Item = 'y'; Path = '\Test' })
        Assert ($loose.Count -eq 1 -and @(Read-DebloaterJson $file | ForEach-Object { $_ }).Count -eq 4) 'a journal that belongs to no worker was written to a file'
    } finally {
        Close-DebloaterJournal
        foreach ($left in $file, ($file + '.new')) { if (Test-Path $left) { Remove-Item -LiteralPath $left -Force } }
    }
}

if (Test-Path $scratchKey) { Remove-Item -Path $scratchKey -Recurse -Force }

# ---------------------------------------------------------------- Services, tasks and firewall rules
#
# A test must not stop a service, disable a task or add a firewall rule, so for these
# checks the engine is handed a pretended PC: a table of what is "there", and stand-ins
# that change nothing but the table.

function New-PretendedPc {
    $script:Pc = @{
        Services = @{
            Sender = @{ Start = 'Auto'; Running = $true }
            Idle   = @{ Start = 'Manual'; Running = $false }
            Later  = @{ Start = 'DelayedAuto'; Running = $true }
        }
        Tasks    = @{ '\Microsoft\Windows\Test\Collector' = $true; '\Microsoft\Windows\Test\Off' = $false }
        Rules    = @{}
        Files    = @{ '%SystemRoot%\System32\sender.exe' = $true }
        # Services that refuse to stop while Windows is running.
        Stubborn = @{}
    }
    Set-DebloaterSystem @{
        GetService      = { param($Name) $s = $script:Pc.Services[$Name]; if (-not $s) { return $null }; return [pscustomobject]@{ Start = $s.Start; Running = $s.Running } }
        SetServiceStart = { param($Name, $Start) $script:Pc.Services[$Name].Start = $Start }
        StopService     = { param($Name) if ($script:Pc.Stubborn[$Name]) { throw 'it will not stop' }; $script:Pc.Services[$Name].Running = $false }
        StartService    = { param($Name) $script:Pc.Services[$Name].Running = $true }
        GetTask         = { param($Path) if (-not $script:Pc.Tasks.ContainsKey($Path)) { return $null }; return [pscustomobject]@{ Enabled = [bool]$script:Pc.Tasks[$Path] } }
        SetTaskEnabled  = { param($Path, $Enabled) $script:Pc.Tasks[$Path] = [bool]$Enabled }
        GetRule         = { param($Name) $r = $script:Pc.Rules[$Name]; if (-not $r) { return $null }; return [pscustomobject]@{ Active = [bool]$r.Active } }
        AddRule         = { param($Name, $Program, $Service) $script:Pc.Rules[$Name] = @{ Active = $true; Program = $Program; Service = $Service } }
        RemoveRule      = { param($Name) $script:Pc.Rules.Remove($Name) }
        TestFile        = { param($Path) return [bool]$script:Pc.Files[$Path] }
    }
}

function New-PretendedItem {
    param([string[]]$Services = @(), [string[]]$Tasks = @(), [string[]]$Programs = @(), [string[]]$Blocked = @())
    $rules = @()
    foreach ($name in $Blocked) { $rules += [pscustomobject]@{ Name = ('Windows Debloater: ' + $name); Service = $name; Program = '%SystemRoot%\System32\svchost.exe' } }
    foreach ($name in $Programs) { $rules += [pscustomobject]@{ Name = ('Windows Debloater: ' + $name); Service = ''; Program = ('%SystemRoot%\System32\' + $name) } }
    return [pscustomobject]@{
        Id = 'test.senders'; Kind = 'tweak'; Page = 'privacy'; Group = 'senders'; Row = ''; Recommended = $false; Insider = $false
        Title = ''; NoteKey = ''; Packages = @(); Actions = @(); Registry = @()
        Services = $Services; Tasks = $Tasks; Firewall = $rules
    }
}

# Three services, one of them not on this PC; three tasks, one off already and one not
# there; three rules, one for a program this PC does not have.
$pretendedItem = New-PretendedItem -Services 'Sender', 'Idle', 'Later', 'NotOnThisPc' `
    -Tasks '\Microsoft\Windows\Test\Collector', '\Microsoft\Windows\Test\Off', '\Microsoft\Windows\Test\Missing' `
    -Blocked 'Sender' -Programs 'sender.exe', 'gone.exe'

function Get-PretendedState {
    param($Item)
    return [string](Get-DebloaterState -Catalog @($Item))[$Item.Id].State
}

Check 'services, tasks and firewall rules are left to the elevated worker, and a dry run only says what it would do' {
    New-PretendedPc
    try {
        Assert (Test-DebloaterItemNeedsAdmin $pretendedItem) 'the item does not ask for administrator'
        Assert (-not (Test-DebloaterItemHasScope $pretendedItem 'User')) 'the worker without elevation was given work'
        Assert ((Get-PretendedState $pretendedItem) -eq 'todo') 'the item is not seen as to do'
        $journal = New-Object System.Collections.ArrayList
        [void](Invoke-DebloaterItem $pretendedItem 'User' $null $false $journal)
        $messages = @(Invoke-DebloaterItem $pretendedItem 'Admin' $null $true $journal)
        Assert ($journal.Count -eq 0) 'something was recorded'
        Assert ($script:Pc.Services.Sender.Start -eq 'Auto' -and $script:Pc.Services.Sender.Running) 'a service was changed'
        Assert ($script:Pc.Tasks['\Microsoft\Windows\Test\Collector']) 'a task was changed'
        Assert ($script:Pc.Rules.Count -eq 0) 'a rule was added'
        # Three services, one task that is still on, two rules for what this PC has.
        Assert ($messages.Count -eq 6) "expected 6 messages, got $($messages.Count)"
        Assert (@((Get-DebloaterItemDetails $pretendedItem) -split "`n").Count -eq 10) 'the details do not list every change'
        Assert ((Get-DebloaterItemKey $pretendedItem) -eq 'Sender') 'the item is not named after what it touches'
    } finally { Set-DebloaterSystem $null }
}

Check 'a service is stopped and disabled, a task disabled and a rule added, and revert puts each back as it was' {
    New-PretendedPc
    $script:Pc.Stubborn['Later'] = $true
    $collector = '\Microsoft\Windows\Test\Collector'
    try {
        $journal = New-Object System.Collections.ArrayList
        [void](Invoke-DebloaterItem $pretendedItem 'Admin' $null $false $journal)
        Assert ($script:Pc.Services.Sender.Start -eq 'Disabled' -and -not $script:Pc.Services.Sender.Running) 'the running service was not stopped and disabled'
        Assert ($script:Pc.Services.Idle.Start -eq 'Disabled') 'the idle service was not disabled'
        Assert ($script:Pc.Services.Later.Start -eq 'Disabled' -and $script:Pc.Services.Later.Running) 'a service that will not stop should still be disabled'
        Assert (-not $script:Pc.Tasks[$collector]) 'the task was not disabled'
        Assert ($script:Pc.Rules.Count -eq 2) "expected 2 rules, got $($script:Pc.Rules.Count)"
        Assert ($script:Pc.Rules['Windows Debloater: Sender'].Service -eq 'Sender') 'the rule for the service does not name it'
        Assert ($script:Pc.Rules['Windows Debloater: sender.exe'].Program -eq '%SystemRoot%\System32\sender.exe') 'the rule for the program does not name it'
        Assert ($journal.Count -eq 6) "expected 6 journal entries, got $($journal.Count)"
        Assert ((Get-PretendedState $pretendedItem) -eq 'done') 'the item is not seen as done'

        $again = New-Object System.Collections.ArrayList
        [void](Invoke-DebloaterItem $pretendedItem 'Admin' $null $false $again)
        Assert ($again.Count -eq 0) 'applying again recorded changes'

        $file = Join-Path $env:TEMP ('debloater-journal-' + [guid]::NewGuid().ToString('N') + '.json')
        try {
            Write-DebloaterJson $journal.ToArray() $file
            $entries = @(Read-DebloaterJson $file)
            foreach ($entry in $entries) {
                Assert (Test-DebloaterEntryUndoable $entry) "an entry of kind $($entry.Kind) cannot be reverted"
                Assert ((Get-DebloaterEntryGroup $entry) -eq 'settings') "an entry of kind $($entry.Kind) is not counted with the settings"
            }
            for ($i = $entries.Count - 1; $i -ge 0; $i--) { [void](Undo-DebloaterEntry $entries[$i]) }
        } finally {
            if (Test-Path $file) { Remove-Item -LiteralPath $file -Force }
        }
        Assert ($script:Pc.Services.Sender.Start -eq 'Auto' -and $script:Pc.Services.Sender.Running) 'the running service is not back'
        Assert ($script:Pc.Services.Idle.Start -eq 'Manual' -and -not $script:Pc.Services.Idle.Running) 'the idle service is not back as it was'
        Assert ($script:Pc.Services.Later.Start -eq 'DelayedAuto') 'the delayed start was lost'
        Assert ($script:Pc.Tasks[$collector]) 'the task is not enabled again'
        Assert (-not $script:Pc.Tasks['\Microsoft\Windows\Test\Off']) 'a task that was off before was switched on'
        Assert ($script:Pc.Rules.Count -eq 0) 'a rule was left behind'
        Assert ((Get-PretendedState $pretendedItem) -eq 'todo') 'the item is not to do again'
    } finally { Set-DebloaterSystem $null }
}

Check 'what this PC does not have is left out, and a rule that was switched off is put in again' {
    New-PretendedPc
    try {
        $absent = New-PretendedItem -Services 'NotOnThisPc' -Tasks '\Microsoft\Windows\Test\Missing' -Programs 'gone.exe' -Blocked 'NotOnThisPc'
        Assert ((Get-PretendedState $absent) -eq 'absent') 'an item about things this PC does not have should not be listed'
        $journal = New-Object System.Collections.ArrayList
        [void](Invoke-DebloaterItem $absent 'Admin' $null $false $journal)
        Assert ($journal.Count -eq 0 -and $script:Pc.Rules.Count -eq 0) 'something was changed for an item that is not here'

        $rule = New-PretendedItem -Programs 'sender.exe'
        $script:Pc.Rules['Windows Debloater: sender.exe'] = @{ Active = $false }
        Assert ((Get-PretendedState $rule) -eq 'todo') 'a rule that is switched off counts as in place'
        [void](Invoke-DebloaterItem $rule 'Admin' $null $false $journal)
        Assert ($script:Pc.Rules['Windows Debloater: sender.exe'].Active) 'the rule was not put in again'
        Assert ($journal.Count -eq 1) 'the new rule was not recorded'
    } finally { Set-DebloaterSystem $null }
}

Check 'the real services, tasks and firewall are read without changing them' {
    # The stand-ins are gone again: this looks at the PC itself, and only looks.
    foreach ($item in @($catalog | Where-Object { (@($_.Services).Count + @($_.Tasks).Count + @($_.Firewall).Count) -gt 0 })) {
        foreach ($name in @($item.Services)) {
            $info = Get-DebloaterSystemInfo 'GetService' $name
            if ($info) { Assert ($info.Start -in 'Auto', 'DelayedAuto', 'Manual', 'Disabled', 'Other') "$name has an unknown start type" }
        }
        foreach ($path in @($item.Tasks)) {
            $info = Get-DebloaterSystemInfo 'GetTask' $path
            if ($info) { Assert ($info.Enabled -is [bool]) "$path does not say whether it is enabled" }
        }
    }
    Assert ($null -eq (Get-DebloaterSystemInfo 'GetService' 'DebloaterNoSuchService')) 'a service that does not exist was found'
    Assert ($null -eq (Get-DebloaterSystemInfo 'GetTask' '\Microsoft\Windows\DebloaterNoSuchFolder\Task')) 'a task that does not exist was found'
    Assert ($null -eq (Get-DebloaterSystemInfo 'GetRule' 'Windows Debloater: no such rule')) 'a rule that does not exist was found'
    Assert (-not (Get-DebloaterSystemInfo 'TestFile' '%SystemRoot%\System32\debloater-no-such-file.exe')) 'a file that does not exist was found'
    Assert (Get-DebloaterSystemInfo 'TestFile' '%SystemRoot%\System32\svchost.exe') 'svchost.exe was not found'
}

# ---------------------------------------------------------------- Proof

Check 'the proof follows the PC: not in place before a run, in place after it, and not in place again after revert' {
    New-PretendedPc
    try {
        # Three services, two tasks and two rules that this PC has. What it has not says nothing.
        $before = @(Get-DebloaterItemEvidence $pretendedItem)
        Assert ($before.Count -eq 7) "expected 7 lines of proof, got $($before.Count)"
        # Only the task that was off already is the way the tool would set it.
        Assert (@($before | Where-Object { $_.Ok }).Count -eq 1) 'before the run more than the one task counts as in place'
        Assert (-not (Get-DebloaterProof @($pretendedItem))[$pretendedItem.Id].Ok) 'the item counts as in place before the run'

        $journal = New-Object System.Collections.ArrayList
        [void](Invoke-DebloaterItem $pretendedItem 'Admin' $null $false $journal)
        $after = @(Get-DebloaterItemEvidence $pretendedItem)
        Assert ($after.Count -eq 7 -and @($after | Where-Object { -not $_.Ok }).Count -eq 0) 'after the run not every line of proof is in place'
        Assert ((Get-DebloaterProof @($pretendedItem))[$pretendedItem.Id].Ok) 'the item does not count as in place after the run'

        # The proof is read from the PC, not from the run: a rule switched off by hand shows.
        $script:Pc.Rules['Windows Debloater: Sender'].Active = $false
        Assert (@(Get-DebloaterItemEvidence $pretendedItem | Where-Object { -not $_.Ok }).Count -eq 1) 'a rule that was switched off still counts as proof'
        Assert (-not (Get-DebloaterProof @($pretendedItem))[$pretendedItem.Id].Ok) 'an item with a rule switched off counts as in place'
        $script:Pc.Rules['Windows Debloater: Sender'].Active = $true
        # So does a service that someone set back to start by itself.
        $script:Pc.Services.Idle.Start = 'Manual'
        Assert (@(Get-DebloaterItemEvidence $pretendedItem | Where-Object { -not $_.Ok }).Count -eq 1) 'a service that starts again still counts as proof'
        $script:Pc.Services.Idle.Start = 'Disabled'

        $file = Join-Path $env:TEMP ('debloater-journal-' + [guid]::NewGuid().ToString('N') + '.json')
        try {
            Write-DebloaterJson $journal.ToArray() $file
            $entries = @(Read-DebloaterJson $file)
            for ($i = $entries.Count - 1; $i -ge 0; $i--) { [void](Undo-DebloaterEntry $entries[$i]) }
        } finally {
            if (Test-Path $file) { Remove-Item -LiteralPath $file -Force }
        }
        Assert (@(Get-DebloaterItemEvidence $pretendedItem | Where-Object { $_.Ok }).Count -eq 1) 'after revert the proof still says in place'

        $absent = New-PretendedItem -Services 'NotOnThisPc' -Tasks '\Microsoft\Windows\Test\Missing' -Programs 'gone.exe'
        Assert (@(Get-DebloaterItemEvidence $absent).Count -eq 0) 'there is proof about things this PC does not have'
        Assert (-not (Get-DebloaterProof @($absent)).ContainsKey($absent.Id)) 'an item that says nothing about this PC is in the proof'
    } finally { Set-DebloaterSystem $null }
}

Check 'the proof of a setting is the value Windows holds: missing, different, or the one the tool sets' {
    Reset-Scratch
    try {
        # One value is there but different, two are not there at all.
        $lines = @(Get-DebloaterItemEvidence $scratchItem)
        Assert ($lines.Count -eq 3 -and @($lines | Where-Object { $_.Ok }).Count -eq 0) 'a setting counts as in place before it is set'
        Assert ($lines[0].Text -eq 'Existing = 5, not 0') "a different value should be shown with the wanted one, got: $($lines[0].Text)"
        Assert ($lines[1].Text -eq 'Fresh not set') "a missing value should say so, got: $($lines[1].Text)"
        Assert ($lines[0].Detail -eq 'HKCU\Software\DebloaterSelfTest\Key\Existing = 5, not 0') "the full name is not in the detail: $($lines[0].Detail)"

        $journal = New-Object System.Collections.ArrayList
        [void](Invoke-DebloaterItem $scratchItem 'User' $null $false $journal)
        $lines = @(Get-DebloaterItemEvidence $scratchItem)
        Assert (@($lines | Where-Object { -not $_.Ok }).Count -eq 0) 'the settings do not count as in place after they were set'
        Assert ($lines[0].Text -eq 'Existing = 0' -and $lines[1].Text -eq 'Fresh = 1') 'the proof does not show the values that were set'

        # Changed by hand afterwards: the proof follows Windows, not the run.
        [void](New-ItemProperty -Path "$scratchKey\Key" -Name 'Fresh' -Value 0 -PropertyType DWord -Force)
        Assert (-not (Get-DebloaterProof @($scratchItem))[$scratchItem.Id].Ok) 'a value changed by hand still counts as in place'

        # A value Windows treats the same when it is missing counts without being there.
        $same = [pscustomobject]@{
            Id = 'test.same'; Kind = 'tweak'; Page = 'ads'; Group = 'tips'; Recommended = $false
            Title = ''; NoteKey = ''; Packages = @(); Actions = @()
            Registry = @([pscustomobject]@{ Path = 'HKCU\Software\DebloaterSelfTest\Key'; Name = 'NeverThere'; Value = 0; Type = 'DWord'; Admin = $false; AbsentOk = $true })
        }
        $line = @(Get-DebloaterItemEvidence $same)[0]
        Assert ($line.Ok -and $line.Text -eq 'NeverThere not set, the same as 0') "a missing value that counts should say so, got: $($line.Text)"
    } finally {
        if (Test-Path $scratchKey) { Remove-Item -Path $scratchKey -Recurse -Force }
    }
}

Check 'the proof and the scan agree about every change, on this PC' {
    # Both only look. The scan decides what the pages show, the proof what the list shows.
    $state = Get-DebloaterState -Catalog $catalog
    $proof = Get-DebloaterProof $catalog
    $withProof = 0
    foreach ($item in $catalog) {
        $scanned = [string]$state[$item.Id].State
        if (-not $proof.ContainsKey($item.Id)) {
            Assert ($scanned -eq 'absent') "$($item.Id) is listed as $scanned but there is no proof for it"
            continue
        }
        $withProof++
        Assert ($proof[$item.Id].Ok -eq ($scanned -ne 'todo')) "$($item.Id): the scan says $scanned, the proof says in place: $($proof[$item.Id].Ok)"
        foreach ($line in $proof[$item.Id].Lines) {
            Assert ([string]$line.Text -and [string]$line.Detail) "$($item.Id) has an empty line of proof"
        }
    }
    Assert ($withProof -gt 40) "only $withProof changes have any proof"
}

Check 'the proof has its words in every language, for a change that is in place and for one that is not' {
    try {
        foreach ($code in $languages.Keys) {
            Initialize-DebloaterLanguage $code
            foreach ($item in $catalog) {
                foreach ($pretend in 'done', 'todo') {
                    foreach ($line in @(Get-DebloaterItemEvidence $item $null $pretend)) {
                        # A text that is missing comes back as its own key.
                        Assert ($line.Text -notmatch 'proof\.') "$code / $($item.Id): no words for $($line.Text)"
                        Assert ($line.Detail -notmatch 'proof\.') "$code / $($item.Id): no words for $($line.Detail)"
                        Assert ($line.Ok -eq ($pretend -eq 'done')) "$($item.Id): the made-up proof for '$pretend' says the opposite"
                    }
                }
            }
        }
    } finally { Initialize-DebloaterLanguage 'en' }
    # Every way a service can be set to start has its words too.
    foreach ($start in 'auto', 'delayedauto', 'manual', 'disabled') {
        Assert ($languages['en'].ContainsKey('proof.start.' + $start)) "no words for a service that starts as $start"
    }
}

# ---------------------------------------------------------------- Workers and window (dry run)

$temp = Join-Path $env:TEMP ('debloater-test-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Force -Path $temp)
# TEMP can hold a short 8.3 name (C:\Users\RUNNER~1\... on GitHub's runners, or for any
# long user name), while folder listings give the long one. The checks compare paths
# from both, so the long form is used throughout.
$temp = (Get-Item -LiteralPath $temp).FullName
$env:DEBLOATER_DATA = Join-Path $temp 'data'
$entryScript = Join-Path $src 'Debloater.ps1'

Check 'both workers get through every item in a dry run' {
    $runDir = Join-Path $temp 'run'
    [void](New-Item -ItemType Directory -Force -Path $runDir)
    $plan = [pscustomobject]@{
        runId = 'test'; created = (Get-Date).ToString('s'); version = (Get-DebloaterVersion)
        userSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        dryRun = $true; lang = 'en'; steps = @($catalog | ForEach-Object { $_.Id })
    }
    $planPath = Join-Path $runDir 'plan.json'
    Write-DebloaterJson $plan $planPath
    foreach ($scope in 'Admin', 'User') {
        $arguments = '-NoProfile -ExecutionPolicy Bypass -File "' + $entryScript + '" -Worker -PlanPath "' + $planPath + '" -Scope ' + $scope
        $process = Start-Process -FilePath 'powershell.exe' -ArgumentList $arguments -WindowStyle Hidden -PassThru
        Assert ($process.WaitForExit(180000)) "$scope worker did not finish"
        $events = @(Read-DebloaterLines (Join-Path $runDir ('progress-' + $scope.ToLower() + '.jsonl')) | Where-Object { $_.Trim() } | ForEach-Object { $_ | ConvertFrom-Json })
        Assert (@($events | Where-Object { $_.status -eq 'done' }).Count -eq 1) "$scope worker did not report done"
        $bad = @($events | Where-Object { $_.status -in 'failed', 'fatal' })
        Assert ($bad.Count -eq 0) ("$scope worker failures: " + (@($bad | ForEach-Object { $_.id + ' ' + $_.message }) -join ' | '))
        $expected = @($catalog | Where-Object { Test-DebloaterItemHasScope $_ $scope }).Count
        Assert (@($events | Where-Object { $_.status -eq 'ok' }).Count -eq $expected) "$scope worker handled a different number of items than expected"
        Assert (-not (Test-Path (Join-Path $runDir ('journal-' + $scope.ToLower() + '.json')))) "$scope worker wrote a journal in a dry run"
    }
}

# A step that hangs is the one thing a dry run does not produce. For these checks the
# worker is told which steps never come back, or at which one the process doing the
# steps dies, and is given three seconds of patience with those steps, not two minutes.
function Start-TestWorker {
    # -Entry: the entry script of another copy of the tool. -Real: not a dry run.
    # -Undo: revert the run that -Name was, in the same folder.
    param([string]$Name, [string]$Scope, [string[]]$Steps, [string]$Stall, [string]$Entry = $entryScript, [switch]$Real, [switch]$Undo)
    $runDir = Join-Path $temp $Name
    [void](New-Item -ItemType Directory -Force -Path $runDir)
    $planPath = Join-Path $runDir 'plan.json'
    if (-not $Undo) {
        $plan = [pscustomobject]@{
            runId = $Name; created = (Get-Date).ToString('s'); version = (Get-DebloaterVersion)
            userSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
            dryRun = (-not $Real); lang = 'en'; steps = $Steps
        }
        Write-DebloaterJson $plan $planPath
    }
    $arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $Entry + '" -Worker -PlanPath "' + $planPath + '" -Scope ' + $Scope
    $suffix = ''
    if ($Undo) { $arguments += ' -Undo'; $suffix = '-undo' }
    $env:DEBLOATER_TEST_STALL = $Stall
    $env:DEBLOATER_TEST_PATIENCE = '3'
    try {
        $process = Start-Process -FilePath 'powershell.exe' -ArgumentList $arguments -WindowStyle Hidden -PassThru
    } finally {
        $env:DEBLOATER_TEST_STALL = ''
        $env:DEBLOATER_TEST_PATIENCE = ''
    }
    return @{
        Name = $Name; Scope = $Scope; Dir = $runDir; PlanPath = $planPath; Process = $process; Steps = $Steps
        Progress = (Join-Path $runDir ('progress-' + $Scope.ToLower() + $suffix + '.jsonl'))
    }
}

# Waits for a worker started above and returns, for each step, how it ended and what
# was said about it.
function Complete-TestWorker {
    param($Run)
    Assert ($Run.Process.WaitForExit(240000)) ($Run.Name + ': the worker did not finish, so a step that hangs still holds it up')
    $events = @(Read-DebloaterLines $Run.Progress | Where-Object { $_.Trim() } | ForEach-Object { $_ | ConvertFrom-Json })
    Assert (@($events | Where-Object { $_.status -eq 'done' }).Count -eq 1) ($Run.Name + ': the worker did not report done')
    Assert ([string]$events[-1].status -eq 'done') ($Run.Name + ': something was written after the worker said it was done')
    Assert (@($events | Where-Object { $_.status -eq 'fatal' }).Count -eq 0) ($Run.Name + ': the worker gave up: ' + (@($events | Where-Object { $_.status -eq 'fatal' } | ForEach-Object { $_.message }) -join ' | '))
    $ends = @{}
    foreach ($event in $events) { if ($event.status -in 'ok', 'failed') { $ends[[string]$event.id] = @{ Status = [string]$event.status; Message = [string]$event.message } } }
    Assert ($ends.Count -eq @($Run.Steps).Count) ($Run.Name + ': ' + $ends.Count + ' of ' + @($Run.Steps).Count + ' steps were answered for')
    # Nothing is left running: not the worker, and not a process still stuck in a step.
    Start-Sleep -Milliseconds 500
    $left = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -and $_.CommandLine.Contains($Run.PlanPath) })
    Assert ($left.Count -eq 0) ($Run.Name + ': ' + $left.Count + ' worker processes were left running')
    return $ends
}

Check 'a step that hangs is cut off, the process that dies in a step is replaced, and the run goes on to the end either way' {
    $timeout = Get-DebloaterText 'msg.timeout'
    $lost = Get-DebloaterText 'progress.worker.failed'
    $busy = Get-DebloaterText 'msg.apps.busy'
    # Three workers side by side: an app that hangs; a setting where the process dies
    # and a service that hangs; and four apps in a row that hang.
    $one = Start-TestWorker 'stall-app' 'User' @('app.3d-viewer', 'app.outlook', 'app.teams', 'ads.tips') 'app.outlook'
    $two = Start-TestWorker 'stall-admin' 'Admin' @('privacy.recall', 'privacy.error-reports', 'privacy.service.diagtrack', 'privacy.task.appraiser') 'privacy.recall:die,privacy.service.diagtrack'
    $three = Start-TestWorker 'stall-apps' 'User' @('app.outlook', 'app.teams', 'app.copilot', 'app.m365', 'app.phone-link', 'app.sticky-notes', 'ads.tips') 'app.outlook,app.teams,app.copilot,app.m365'

    $ends = Complete-TestWorker $one
    Assert ($ends['app.outlook'].Status -eq 'failed' -and $ends['app.outlook'].Message -eq $timeout) ('the app that hung was not reported as cut off: ' + $ends['app.outlook'].Message)
    foreach ($id in 'app.3d-viewer', 'app.teams', 'ads.tips') { Assert ($ends[$id].Status -eq 'ok') ($id + ' did not go through next to a step that hung') }

    $ends = Complete-TestWorker $two
    Assert ($ends['privacy.recall'].Status -eq 'failed' -and $ends['privacy.recall'].Message -eq $lost) ('the step the process died in was not reported: ' + $ends['privacy.recall'].Message)
    Assert ($ends['privacy.service.diagtrack'].Status -eq 'failed' -and $ends['privacy.service.diagtrack'].Message -eq $timeout) 'the service that hung was not reported as cut off'
    foreach ($id in 'privacy.error-reports', 'privacy.task.appraiser') { Assert ($ends[$id].Status -eq 'ok') ($id + ' did not go through after the process had been replaced') }

    # After four removals in a row that did not finish, the apps that are left are not
    # tried, and the settings still are.
    $ends = Complete-TestWorker $three
    foreach ($id in 'app.outlook', 'app.teams', 'app.copilot', 'app.m365') { Assert ($ends[$id].Message -eq $timeout) ($id + ' was not cut off') }
    foreach ($id in 'app.phone-link', 'app.sticky-notes') { Assert ($ends[$id].Status -eq 'failed' -and $ends[$id].Message -eq $busy) ($id + ' was tried although Windows was busy with its apps') }
    Assert ($ends['ads.tips'].Status -eq 'ok') 'the settings did not go through after the apps had been given up on'
}

# The same with a run that really changes something. A copy of the tool gets a catalog
# of three made-up settings, all under the tests' own registry key. The second one
# hangs: one process does the first and is stopped, another does the third. What both
# changed has to be in the one journal, and reverting has to put all of it back.
Check 'a real run with a step that hangs changes what it should, notes all of it, and is reverted in full' {
    $copy = Join-Path $temp 'tool-copy'
    [void](New-Item -ItemType Directory -Force -Path (Join-Path $copy 'catalog'))
    [void](New-Item -ItemType Directory -Force -Path (Join-Path $copy 'lang'))
    foreach ($name in 'Debloater.ps1', 'Debloater.Engine.psm1', 'version.txt') { Copy-Item -LiteralPath (Join-Path $src $name) -Destination $copy }
    Copy-Item -Path (Join-Path $src 'lang\*.json') -Destination (Join-Path $copy 'lang')
    $path = 'HKCU\Software\DebloaterSelfTest\Run'
    function New-Made { param([string]$Id, [string[]]$Names)
        return [pscustomobject]@{ id = $Id; page = 'ads'; group = 'tips'; recommended = $true
            registry = @($Names | ForEach-Object { [pscustomobject]@{ path = $path; name = $_; value = 1 } }) }
    }
    Write-DebloaterJson ([pscustomobject]@{ items = @((New-Made 'made.one' 'One', 'OneNew'), (New-Made 'made.two' 'Two'), (New-Made 'made.three' 'Three')) }) (Join-Path $copy 'catalog\tweaks.json')
    Write-DebloaterJson ([pscustomobject]@{ items = @() }) (Join-Path $copy 'catalog\apps.json')

    $key = 'HKCU:\Software\DebloaterSelfTest\Run'
    function Get-Made { param([string]$Name) return (Get-DebloaterRegValue 'Registry::HKEY_CURRENT_USER\Software\DebloaterSelfTest\Run' $Name) }
    try {
        if (Test-Path $key) { Remove-Item -Path $key -Recurse -Force }
        [void](New-Item -Path $key -Force)
        [void](New-ItemProperty -Path $key -Name 'One' -Value 5 -PropertyType DWord -Force)
        [void](New-ItemProperty -Path $key -Name 'Two' -Value 7 -PropertyType DWord -Force)
        [void](New-ItemProperty -Path $key -Name 'Untouched' -Value 'keep me' -PropertyType String -Force)

        $run = Start-TestWorker 'real-run' 'User' @('made.one', 'made.two', 'made.three') 'made.two' -Entry (Join-Path $copy 'Debloater.ps1') -Real
        $ends = Complete-TestWorker $run
        Assert ($ends['made.one'].Status -eq 'ok' -and $ends['made.three'].Status -eq 'ok') 'the steps around the one that hung did not go through'
        Assert ($ends['made.two'].Status -eq 'failed' -and $ends['made.two'].Message -eq (Get-DebloaterText 'msg.timeout')) 'the step that hung was not cut off'
        Assert ((Get-Made 'One').Value -eq 1 -and (Get-Made 'OneNew').Value -eq 1 -and (Get-Made 'Three').Value -eq 1) 'a setting of a step that went through was not set'
        Assert ((Get-Made 'Two').Value -eq 7) 'the setting of the step that hung was changed'

        # Two processes wrote this journal, one after the other.
        $notes = @(Read-DebloaterJournal $run.Dir 'User')
        Assert ((@($notes | ForEach-Object { $_.Name }) -join ',') -eq 'One,OneNew,Three') ('the journal holds: ' + (@($notes | ForEach-Object { $_.Name }) -join ','))
        Assert ([bool]$notes[0].Existed -and [int]$notes[0].OldValue -eq 5 -and -not [bool]$notes[1].Existed) 'the journal does not say how things were before'
        Assert (-not (Test-Path (Join-Path $run.Dir 'journal-user.json.new'))) 'a half-written journal was left behind'

        $undo = Start-TestWorker 'real-run' 'User' @() '' -Entry (Join-Path $copy 'Debloater.ps1') -Undo
        Assert ($undo.Process.WaitForExit(120000)) 'the worker that reverts did not finish'
        $events = @(Read-DebloaterLines $undo.Progress | Where-Object { $_.Trim() } | ForEach-Object { $_ | ConvertFrom-Json })
        Assert (@($events | Where-Object { $_.status -eq 'ok' }).Count -eq 3 -and @($events | Where-Object { $_.status -in 'failed', 'fatal' }).Count -eq 0) 'reverting did not put back all three changes'
        Assert ((Get-Made 'One').Value -eq 5 -and (Get-Made 'Two').Value -eq 7) 'a value that was there before was not put back'
        Assert (-not (Get-Made 'OneNew').Exists -and -not (Get-Made 'Three').Exists) 'a value the run created was not removed again'
        Assert ((Get-Made 'Untouched').Value -eq 'keep me') 'an unrelated value was lost'
    } finally {
        if (Test-Path $key) { Remove-Item -Path $key -Recurse -Force }
    }
}

Check 'history reports what each run got done' {
    $runDir = Join-Path $env:DEBLOATER_DATA 'runs\2000-01-01_00-00-00'
    [void](New-Item -ItemType Directory -Force -Path $runDir)
    $plan = [pscustomobject]@{ runId = 'test'; created = '2000-01-01 00:00:00'; dryRun = $false; lang = 'en'; steps = @('a', 'b', 'c') }
    Write-DebloaterJson $plan (Join-Path $runDir 'plan.json')
    Write-DebloaterProgress (Join-Path $runDir 'progress-user.jsonl') 'a' 'ok' ''
    Write-DebloaterProgress (Join-Path $runDir 'progress-user.jsonl') 'b' 'ok' ''
    Write-DebloaterProgress (Join-Path $runDir 'progress-admin.jsonl') 'b' 'failed' 'no'
    $run = @(Get-DebloaterRuns | Where-Object { $_.Dir -eq $runDir }) | Select-Object -First 1
    Assert ($null -ne $run) 'the run was not listed'
    # b failed in one worker and c was never reached, so only a counts as done.
    Assert ((@($run.Done) -join ',') -eq 'a') ('expected only a, got: ' + (@($run.Done) -join ','))
    Remove-Item -LiteralPath $runDir -Recurse -Force
}

# ---------------------------------------------------------------- Selections

$recommendedIds = @($catalog | Where-Object { $_.Recommended } | ForEach-Object { $_.Id })
$optionalIds = @($catalog | Where-Object { -not $_.Recommended } | ForEach-Object { $_.Id })

Check 'a selection is kept under a name and read back as it was saved' {
    $saved = $env:DEBLOATER_DATA
    $env:DEBLOATER_DATA = Join-Path $temp 'selection-data'
    try {
        Assert (@(Get-DebloaterSelections).Count -eq 0) 'there were saved selections before any was saved'
        $first = [pscustomobject]@{ Name = 'Gaming PC'; Saved = '2026-11-21'; Ids = @($recommendedIds[0], $optionalIds[0], 'not an id!', $recommendedIds[0]) }
        $second = [pscustomobject]@{ Name = 'One thing'; Saved = '2026-11-22'; Ids = @($optionalIds[1]) }
        Save-DebloaterSelections @($first, $second)
        $back = @(Get-DebloaterSelections)
        Assert ($back.Count -eq 2 -and $back[0].Name -eq 'Gaming PC' -and $back[1].Name -eq 'One thing') 'the two selections did not come back in the order they were saved'
        Assert ((@($back[0].Ids) -join ',') -eq ($recommendedIds[0] + ',' + $optionalIds[0])) ('something that is no id, or an id twice, was kept: ' + (@($back[0].Ids) -join ','))
        Assert (@($back[1].Ids).Count -eq 1 -and $back[1].Saved -eq '2026-11-22') 'a selection of one item did not come back as one item'
        Save-DebloaterSelections @($second)
        Assert (@(Get-DebloaterSelections).Count -eq 1) 'a selection of one was not read back as one'
        Save-DebloaterSelections @()
        Assert (@(Get-DebloaterSelections).Count -eq 0) 'the last selection could not be taken away'

        Assert ((ConvertTo-DebloaterSelectionName ("  Gaming`tPC`r`n ")) -eq 'Gaming PC') 'a name was not tidied'
        Assert ((ConvertTo-DebloaterSelectionName ('x' * 90)).Length -eq 40) 'a name could be longer than 40 characters'
        [IO.File]::WriteAllText((Get-DebloaterSelectionsPath), 'this is not json')
        Assert (@(Get-DebloaterSelections).Count -eq 0) 'a damaged file of selections was not read as none'
    } finally { $env:DEBLOATER_DATA = $saved }
}

Check 'a selection file is written and read back, names nobody, and anything else is refused' {
    $folder = Join-Path $temp 'selection-files'
    [void](New-Item -ItemType Directory -Force -Path $folder)
    $file = Join-Path $folder 'Gaming PC.debloat.json'
    Export-DebloaterSelection -Name ' Gaming  PC ' -Ids @($recommendedIds[0], $optionalIds[0]) -Path $file
    $text = [IO.File]::ReadAllText($file)
    foreach ($private in @($env:COMPUTERNAME, $env:USERNAME) | Where-Object { $_ -and $_.Length -gt 2 }) {
        Assert ($text.IndexOf($private, [StringComparison]::OrdinalIgnoreCase) -lt 0) 'the file names this PC or its user'
    }
    $read = Import-DebloaterSelection $file
    Assert ($read.Name -eq 'Gaming PC' -and (@($read.Ids) -join ',') -eq ($recommendedIds[0] + ',' + $optionalIds[0])) 'the file did not come back as it was written'
    Assert ($read.Version -eq (Get-DebloaterVersion) -and $read.Saved -eq (Get-Date).ToString('yyyy-MM-dd')) 'the file does not say when and with which version it was saved'

    $refused = @{
        'select.fail.empty'  = @('{"app":"Windows Debloater","kind":"selection","ids":[]}', '{"app":"Windows Debloater","kind":"selection","ids":["no id at all!"]}')
        'select.fail.format' = @('{"app":"Windows Debloater","kind":"settings","ids":["a.b"]}', '{"app":"Something else","kind":"selection","ids":["a.b"]}',
            'not json', '[1, 2]', ('{"app":"Windows Debloater","kind":"selection","ids":["a.b"],"pad":"' + ('x' * 300000) + '"}'))
    }
    foreach ($reason in $refused.Keys) {
        foreach ($content in $refused[$reason]) {
            $bad = Join-Path $folder 'bad.json'
            [IO.File]::WriteAllText($bad, $content)
            $said = ''
            try { [void](Import-DebloaterSelection $bad) } catch { $said = $_.Exception.Message }
            Assert ($said -eq $reason) ('expected ' + $reason + ', got "' + $said + '" for: ' + $content.Substring(0, [Math]::Min(60, $content.Length)))
        }
    }
    $said = ''
    try { [void](Import-DebloaterSelection (Join-Path $folder 'not-there.json')) } catch { $said = $_.Exception.Message }
    Assert ($said -eq 'select.fail.missing') 'a file that is not there was not refused as such'
    # A file with no name in it takes the name of the file.
    [IO.File]::WriteAllText((Join-Path $folder 'Laptop.json'), '{"app":"Windows Debloater","kind":"selection","ids":["a.b"]}')
    Assert ((Import-DebloaterSelection (Join-Path $folder 'Laptop.json')).Name -eq 'Laptop') 'a file without a name did not take its file name'
}

Check 'what was ticked is remembered, and what is new and recommended is ticked for someone who chose by hand' {
    $all = @($catalog | ForEach-Object { $_.Id })
    $default = Resolve-DebloaterSelection $null $catalog @()
    Assert ($default.Kind -eq 'recommended' -and @($default.Ids).Count -eq $recommendedIds.Count) 'with nothing remembered, the recommended list is not the choice'
    $every = Resolve-DebloaterSelection ([pscustomobject]@{ kind = 'everything' }) $catalog @()
    Assert ($every.Kind -eq 'everything' -and @($every.Ids).Count -eq $all.Count) 'everything is not everything'

    $mine = [pscustomobject]@{ Name = 'Mine'; Saved = ''; Ids = @($optionalIds[0]) }
    $named = Resolve-DebloaterSelection ([pscustomobject]@{ kind = 'saved'; name = 'Mine'; ids = @($all); known = @($all) }) $catalog @($mine)
    Assert ($named.Kind -eq 'saved' -and $named.Name -eq 'Mine' -and (@($named.Ids) -join ',') -eq $optionalIds[0]) 'a saved selection is not exactly its own list'
    $gone = Resolve-DebloaterSelection ([pscustomobject]@{ kind = 'saved'; name = 'Deleted'; ids = @($optionalIds[1]); known = @($all) }) $catalog @($mine)
    Assert ($gone.Kind -eq 'custom' -and (@($gone.Ids) -join ',') -eq $optionalIds[1]) 'a saved selection that is gone did not leave its ticks behind'

    # Chosen by hand in a version that did not have the first recommended item yet:
    # that one is ticked, and the recommended one that was unticked stays unticked.
    $knownThen = @($all | Where-Object { $_ -ne $recommendedIds[0] })
    $hand = Resolve-DebloaterSelection ([pscustomobject]@{ kind = 'custom'; ids = @($recommendedIds[2], $optionalIds[0]); known = $knownThen }) $catalog @()
    Assert ($hand.Kind -eq 'custom') 'ticks made by hand lost their kind'
    Assert (@($hand.Ids) -contains $recommendedIds[0]) 'a recommended item that is new was not ticked'
    Assert (@($hand.Ids) -notcontains $recommendedIds[1]) 'a recommended item that had been unticked came back ticked'
    Assert (@($hand.Ids) -contains $optionalIds[0] -and @($hand.Ids).Count -eq 3) ('the ticks made by hand were not kept as they were: ' + (@($hand.Ids) -join ','))

    # It survives the settings file, and a settings file from before this is read as "nothing remembered".
    $saved = $env:DEBLOATER_DATA
    $env:DEBLOATER_DATA = Join-Path $temp 'selection-settings'
    try {
        Save-DebloaterSettings ([pscustomobject]@{ lang = 'en'; theme = 'dark'; selection = [pscustomobject]@{ kind = 'custom'; name = ''; ids = @($optionalIds[0]); known = @($all) } })
        $settings = Get-DebloaterSettings
        Assert ($settings.selection.kind -eq 'custom' -and (@($settings.selection.ids) -join ',') -eq $optionalIds[0] -and @($settings.selection.known).Count -eq $all.Count) 'the choice did not survive the settings file'
        Save-DebloaterSettings ([pscustomobject]@{ lang = 'en'; theme = 'dark' })
        Assert ($null -eq (Get-DebloaterSettings).selection) 'a settings file without a choice was read as having one'
        Save-DebloaterSettings ([pscustomobject]@{ lang = 'en'; selection = [pscustomobject]@{ kind = 'nonsense'; ids = @('a.b') } })
        Assert ($null -eq (Get-DebloaterSettings).selection) 'a choice of a kind that does not exist was taken over'
    } finally { $env:DEBLOATER_DATA = $saved }
}

Check 'a selection from another PC is fitted to this one' {
    $states = @{}
    $states[$recommendedIds[0]] = [pscustomobject]@{ State = 'todo' }
    $states[$recommendedIds[1]] = [pscustomobject]@{ State = 'todo' }
    $states[$recommendedIds[2]] = [pscustomobject]@{ State = 'done' }
    $states[$optionalIds[0]] = [pscustomobject]@{ State = 'absent' }
    $fit = Get-DebloaterSelectionFit @($recommendedIds[0], $recommendedIds[1], $recommendedIds[2], $optionalIds[0], $optionalIds[1], 'from.a-later-version') $catalog $states
    Assert ((@($fit.Ticked) -join ',') -eq ($recommendedIds[0] + ',' + $recommendedIds[1])) 'what can be done here was not what gets ticked'
    Assert ((@($fit.Done) -join ',') -eq $recommendedIds[2]) 'what is already done was not set aside'
    Assert (@($fit.Missing).Count -eq 2) 'what is not on this PC was not set aside'
    Assert ((@($fit.Unknown) -join ',') -eq 'from.a-later-version') 'an item this version does not know was not set aside'
}

# The window's own walk never writes settings, so what it remembers from one sitting to
# the next is played through by a script of its own, without a window.
Check 'the window opens with the ticks it was closed with' {
    $saved = $env:DEBLOATER_DATA
    $env:DEBLOATER_DATA = Join-Path $temp 'remembered-data'
    try {
        $output = @(& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'Test-RememberedTicks.ps1') 2>&1 | ForEach-Object { [string]$_ })
    } finally { $env:DEBLOATER_DATA = $saved }
    Assert ($LASTEXITCODE -eq 0 -and $output.Count -gt 0 -and $output[-1] -eq 'OK') ('it said: ' + ($output -join ' '))
}

Check 'every page has an icon' {
    foreach ($name in 'overview', 'apps', 'ads', 'privacy', 'edge', 'look', 'onedrive', 'history', 'settings') {
        Assert (Test-Path -LiteralPath (Join-Path $src ('ui\icons\' + $name + '.png'))) "missing ui\icons\$name.png (put it in design\icons and run scripts\import-icons.ps1)"
    }
}

# The README says how many changes are recommended and how many are optional. Those
# numbers come from the catalog, so they must move when the catalog does.
Check 'the README quotes the number of changes the catalog holds' {
    $readme = [IO.File]::ReadAllText((Join-Path $root 'README.md'))
    $recommended = @($catalog | Where-Object { $_.Recommended }).Count
    $optional = $catalog.Count - $recommended
    Assert ($readme.Contains("the recommended selection: $recommended changes")) "the README should say the recommended selection is $recommended changes"
    Assert ($readme.Contains("Another $optional are there")) "the README should say another $optional are optional"
    Assert ($readme.Contains("The $optional optional changes")) "the README should head its list of optional changes with their number, $optional"
}

Check 'every picture the README shows exists' {
    $readme = [IO.File]::ReadAllText((Join-Path $root 'README.md'))
    $shown = @([regex]::Matches($readme, '(?:src="|\]\()(docs/[^")]+)') | ForEach-Object { $_.Groups[1].Value })
    Assert ($shown.Count -ge 10) 'the README shows fewer pictures than it should'
    foreach ($picture in $shown) {
        Assert (Test-Path -LiteralPath (Join-Path $root $picture.Replace('/', '\'))) ('the README shows a file that does not exist: ' + $picture)
    }
}
# ---------------------------------------------------------------- Revert

# Bringing an app back means asking Windows to register a package again, which a test
# must not do. For this one check the two commands involved are stand-ins that keep
# their own list of what is "installed" and what Windows "still has a copy of".
Check 'revert brings a removed app back from the copy Windows keeps, and says so when there is none' {
    $global:DebloaterTestApps = @{ Present = @{}; Kept = @{ 'Contoso.Kept' = $true } }
    function global:Get-AppxPackage {
        [CmdletBinding()] param([string]$Name)
        if ($global:DebloaterTestApps.Present[$Name]) { [pscustomobject]@{ Name = $Name } }
    }
    function global:Add-AppxPackage {
        [CmdletBinding()] param([switch]$RegisterByFamilyName, [string]$MainPackage)
        $name = $MainPackage.Split('_')[0]
        if (-not $global:DebloaterTestApps.Kept[$name]) { throw 'Deployment failed: the package could not be found.' }
        $global:DebloaterTestApps.Present[$name] = $true
    }
    try {
        $kept = [pscustomobject]@{ Kind = 'app'; Item = 'x'; Name = 'Contoso.Kept'; Family = 'Contoso.Kept_8wekyb3d8bbwe' }
        $gone = [pscustomobject]@{ Kind = 'app'; Item = 'x'; Name = 'Contoso.Gone'; Family = 'Contoso.Gone_8wekyb3d8bbwe' }
        Assert (Test-DebloaterEntryUndoable $kept) 'a removed app does not count as something Revert can put back'
        Assert ((Get-DebloaterEntryGroup $kept) -eq 'apps') 'a removed app is not counted with the apps'
        Assert ((Get-DebloaterEntryGroup ([pscustomobject]@{ Kind = 'reg' })) -eq 'settings') 'a registry value is not counted with the settings'
        Assert ((Get-DebloaterEntryGroup ([pscustomobject]@{ Kind = 'onedrive-app' })) -eq 'onedrive') 'OneDrive is not counted on its own'
        Assert (-not (Test-DebloaterEntryUndoable ([pscustomobject]@{ Kind = 'onedrive' }))) 'the record of where folders pointed is treated as something to undo'

        Assert ((Undo-DebloaterEntry $kept) -eq (Get-DebloaterText 'msg.undo.app' 'Contoso.Kept')) 'bringing an app back did not report it'
        Assert ([bool]$global:DebloaterTestApps.Present['Contoso.Kept']) 'the app was not registered again'
        Assert ((Undo-DebloaterEntry $kept) -eq (Get-DebloaterText 'msg.undo.app.present' 'Contoso.Kept')) 'an app that is already there was registered a second time'

        $said = ''
        try { [void](Undo-DebloaterEntry $gone) } catch { $said = $_.Exception.Message }
        Assert ($said -eq (Get-DebloaterText 'msg.undo.app.store' 'Contoso.Gone')) ('an app Windows no longer has should point at the Store, not say: ' + $said)
    } finally {
        Remove-Item -Path Function:\Get-AppxPackage, Function:\Add-AppxPackage -ErrorAction SilentlyContinue
        Remove-Variable -Name DebloaterTestApps -Scope Global -ErrorAction SilentlyContinue
    }
    Assert ((Get-Command Get-AppxPackage).CommandType -eq 'Cmdlet') 'the stand-in for Get-AppxPackage was left behind'
}

# Windows can sit on the removal of an app for a long time, and the worker waiting for
# it is then stopped. Whether the app went in the end is found out later, so the
# attempt has to be on file before Windows is asked. Stand-ins again: one app that goes,
# one that Windows refuses to remove.
Check 'the removal of an app is noted as an attempt before Windows is asked, and counts as a removal only once the app is gone' {
    $runDir = Join-Path $env:TEMP ('debloater-apps-' + [guid]::NewGuid().ToString('N'))
    [void](New-Item -ItemType Directory -Force -Path $runDir)
    $file = Join-Path $runDir 'journal-user.json'
    $global:DebloaterTestApps = @{ Present = @{ 'Contoso.Goes' = $true; 'Contoso.Locked' = $true }; OnFile = @(); File = $file }
    function global:Get-AppxPackage {
        [CmdletBinding()] param([string]$Name)
        if ($global:DebloaterTestApps.Present[$Name]) {
            [pscustomobject]@{ Name = $Name; PackageFullName = ($Name + '_1.0.0.0_x64__8wekyb3d8bbwe'); PackageFamilyName = ($Name + '_8wekyb3d8bbwe') }
        }
    }
    function global:Remove-AppxPackage {
        [CmdletBinding()] param([string]$Package)
        # What the journal file holds at the moment Windows is asked.
        $global:DebloaterTestApps.OnFile = @(Get-Content -LiteralPath $global:DebloaterTestApps.File -Raw | ConvertFrom-Json | ForEach-Object { $_ })
        $name = $Package.Split('_')[0]
        if ($name -eq 'Contoso.Locked') { throw 'Deployment failed: the package is in use.' }
        $global:DebloaterTestApps.Present.Remove($name)
    }
    function New-TestApp {
        param([string]$Id, [string]$Package)
        return [pscustomobject]@{
            Id = $Id; Kind = 'app'; Page = 'apps'; Group = 'remove'; Row = ''; Recommended = $true; Insider = $false
            Title = $Id; NoteKey = ''; Packages = @($Package); Actions = @(); Registry = @(); Services = @(); Tasks = @(); Firewall = @()
        }
    }
    try {
        $journal = Open-DebloaterJournal $file
        [void](Invoke-DebloaterItem (New-TestApp 'app.goes' 'Contoso.Goes') 'User' $null $false $journal)
        $onFile = @($global:DebloaterTestApps.OnFile)
        Assert ($onFile.Count -eq 1 -and $onFile[0].Name -eq 'Contoso.Goes' -and [bool]$onFile[0].Pending) 'the attempt was not on file when Windows was asked to remove the app'
        $notes = @(Read-DebloaterJournal $runDir 'User')
        Assert ($notes.Count -eq 1 -and $null -eq (Get-OptionalProperty $notes[0] 'Pending')) 'a removal that went through is still noted as an attempt'
        Assert ($notes[0].Kind -eq 'app' -and $notes[0].Family -eq 'Contoso.Goes_8wekyb3d8bbwe') 'the note of a removed app does not say how to bring it back'

        # One that Windows refuses leaves no note.
        $said = ''
        try { [void](Invoke-DebloaterItem (New-TestApp 'app.locked' 'Contoso.Locked') 'User' $null $false $journal) } catch { $said = $_.Exception.Message }
        Assert ($said -like '*in use*') ('the refusal was not passed on: ' + $said)
        Assert (@(Read-DebloaterJournal $runDir 'User').Count -eq 1) 'a removal that Windows refused was noted'

        # A worker that was stopped while Windows was still at it leaves the attempt on
        # file. While the app is there it was never removed; once it is gone, it was.
        Add-DebloaterJournal $journal ([pscustomobject]@{ Kind = 'app'; Item = 'app.cut'; Title = 'Cut'; Name = 'Contoso.Cut'; Family = 'Contoso.Cut_8wekyb3d8bbwe'; Pending = $true })
        $global:DebloaterTestApps.Present['Contoso.Cut'] = $true
        Assert (@(Get-DebloaterJournal $runDir 'User' | Where-Object { $_.Name -eq 'Contoso.Cut' }).Count -eq 0) 'an app that is still installed counts as removed'
        $global:DebloaterTestApps.Present.Remove('Contoso.Cut')
        $cut = @(Get-DebloaterJournal $runDir 'User' | Where-Object { $_.Name -eq 'Contoso.Cut' })
        Assert ($cut.Count -eq 1 -and (Test-DebloaterEntryUndoable $cut[0])) 'an app that went after its worker was stopped is not something Revert can bring back'
        Assert (@(Read-DebloaterJournal $runDir 'User').Count -eq 2) 'reading the journal changed it'
    } finally {
        Close-DebloaterJournal
        Remove-Item -Path Function:\Get-AppxPackage, Function:\Remove-AppxPackage -ErrorAction SilentlyContinue
        Remove-Variable -Name DebloaterTestApps -Scope Global -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $runDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    Assert ((Get-Command Remove-AppxPackage).CommandType -eq 'Cmdlet') 'the stand-in for Remove-AppxPackage was left behind'
}

# ---------------------------------------------------------------- Updates

Check 'version numbers are compared as numbers' {
    Assert ((Compare-DebloaterVersion '0.10.0' '0.9.0') -gt 0) '0.10.0 should be newer than 0.9.0'
    Assert ((Compare-DebloaterVersion '0.4.0' '0.4.0') -eq 0) 'a version should equal itself'
    Assert ((Compare-DebloaterVersion '0.3.9' '0.4.0') -lt 0) '0.3.9 should be older than 0.4.0'
    Assert ((Compare-DebloaterVersion 'nonsense' '0.4.0') -eq 0) 'something that is no version should never count as newer'
}

Check 'an update may only come from this project on GitHub' {
    $official = 'https://github.com/Coursion-Studio/windows-debloater/releases/download/v9.9.9/WindowsDebloaterSetup-9.9.9.exe'
    Assert (Test-DebloaterUpdateSource $official '') 'the project''s own release was refused'
    foreach ($other in 'https://github.com/someone-else/windows-debloater/releases/download/v9.9.9/x.exe',
                       'https://example.com/WindowsDebloaterSetup-9.9.9.exe',
                       'http://github.com/Coursion-Studio/windows-debloater/releases/download/v9.9.9/x.exe',
                       'file:///C:/somewhere/WindowsDebloaterSetup-9.9.9.exe') {
        Assert (-not (Test-DebloaterUpdateSource $other '')) "$other was accepted as a source"
    }
}

# A made-up release kept in a folder and read through file:// addresses, signed with a
# key made for this test, so that finding, downloading and checking can be tried without
# the internet and without the real signing key.
Check 'an update is found and downloaded, and only a signed, untouched installer is accepted' {
    $feedDir = Join-Path $temp 'feed'
    [void](New-Item -ItemType Directory -Force -Path $feedDir)
    $name = 'WindowsDebloaterSetup-9.9.9.exe'
    $installer = Join-Path $feedDir $name
    $bytes = New-Object byte[] 150000
    (New-Object Random 7).NextBytes($bytes)
    [IO.File]::WriteAllBytes($installer, $bytes)
    $base = ([Uri]($feedDir + '\')).AbsoluteUri
    $feed = $base + 'update.json'

    $key = New-Object System.Security.Cryptography.RSACryptoServiceProvider -ArgumentList 2048, (New-Object System.Security.Cryptography.CspParameters 24)
    $key.PersistKeyInCsp = $false
    $publicKey = $key.ToXmlString($false)
    $other = New-Object System.Security.Cryptography.RSACryptoServiceProvider -ArgumentList 2048, (New-Object System.Security.Cryptography.CspParameters 24)
    $other.PersistKeyInCsp = $false

    function Get-TestHash { param([byte[]]$Data)
        $sha = [Security.Cryptography.SHA256]::Create()
        try { return ([BitConverter]::ToString($sha.ComputeHash($Data))).Replace('-', '').ToLowerInvariant() } finally { $sha.Dispose() }
    }
    # Writes the feed the way scripts\build-release.ps1 does.
    function Set-TestFeed { param([string]$Version, [string]$Sha256, [string]$Signature)
        $entry = [ordered]@{
            version = $Version; published = '2026-01-01'; url = $base + $name; sha256 = $Sha256; signature = $Signature
            size = $bytes.Length; notes = @('One thing is new.', 'Another thing is fixed.')
        }
        [IO.File]::WriteAllText((Join-Path $feedDir 'update.json'), ($entry | ConvertTo-Json -Depth 3))
    }
    function Get-Refusal { param($Update)
        try { [void](Save-DebloaterUpdate -Update $Update -Feed $feed -KeyXml $publicKey); return '' } catch { return $_.Exception.Message }
    }

    $saved = $env:DEBLOATER_DATA
    $env:DEBLOATER_DATA = Join-Path $temp 'update-data'
    try {
        $genuine = [Convert]::ToBase64String($key.SignData($bytes, 'SHA256'))
        Set-TestFeed '9.9.9' (Get-TestHash $bytes) $genuine

        $update = Get-DebloaterUpdate -Feed $feed -Current '0.4.0'
        Assert ($null -ne $update -and $update.Version -eq '9.9.9') 'the newer version was not found'
        Assert ($update.Setup -eq $name -and $update.SetupSize -eq $bytes.Length) 'the installer of the release was not picked out'
        Assert ($update.Notes -eq "One thing is new.`nAnother thing is fixed.") 'the notes of the release were not read'
        Assert ($update.Page -eq 'https://github.com/Coursion-Studio/windows-debloater/releases/tag/v9.9.9') 'the page of the release is wrong'
        Assert ($null -eq (Get-DebloaterUpdate -Feed $feed -Current '9.9.9')) 'the version already in use was offered as an update'
        Assert ($null -eq (Get-DebloaterUpdate -Feed $feed -Current '10.0.0')) 'an older version was offered as an update'

        # Genuine: accepted, and where it was said to be.
        $progress = [hashtable]::Synchronized(@{ Done = [int64]0; Total = [int64]0; Stage = 'download' })
        $file = Save-DebloaterUpdate -Update $update -Progress $progress -Feed $feed -KeyXml $publicKey
        Assert (Test-Path -LiteralPath $file) 'the download is not where it was said to be'
        Assert ((Get-TestHash ([IO.File]::ReadAllBytes($file))) -eq (Get-TestHash $bytes)) 'the download differs from the original'
        Assert ($progress.Done -eq $bytes.Length -and $progress.Stage -eq 'check') 'the download did not report how far it was'

        # Without a feed of its own the installer has to come from GitHub, so this one is refused unread.
        $said = ''
        try { [void](Save-DebloaterUpdate -Update $update -KeyXml $publicKey) } catch { $said = $_.Exception.Message }
        Assert ($said -eq (Get-DebloaterText 'update.fail.source')) ('a download from outside GitHub was not refused: ' + $said)

        # The key that ships with the tool did not sign this, so without the test's key it is refused.
        $said = ''
        try { [void](Save-DebloaterUpdate -Update $update -Feed $feed) } catch { $said = $_.Exception.Message }
        Assert ($said -eq (Get-DebloaterText 'update.fail.signature')) ('an installer signed with some other key was accepted: ' + $said)

        # 1. One byte of the installer changed: the checksum no longer matches.
        $changed = [byte[]]$bytes.Clone()
        $changed[1000] = $changed[1000] -bxor 1
        [IO.File]::WriteAllBytes($installer, $changed)
        Assert ((Get-Refusal $update) -eq (Get-DebloaterText 'update.fail.hash')) 'a changed installer was not refused for its checksum'
        Assert (-not (Test-Path -LiteralPath (Join-Path $env:DEBLOATER_DATA 'updates'))) 'a refused download was kept'

        # 2. The installer changed and the feed's checksum changed with it: the signature no longer fits.
        Set-TestFeed '9.9.9' (Get-TestHash $changed) $genuine
        $forged = Get-DebloaterUpdate -Feed $feed -Current '0.4.0'
        Assert ((Get-Refusal $forged) -eq (Get-DebloaterText 'update.fail.signature')) 'a changed installer with a matching checksum was accepted'

        # 3. Signed, but by someone else's key.
        Set-TestFeed '9.9.9' (Get-TestHash $changed) ([Convert]::ToBase64String($other.SignData($changed, 'SHA256')))
        $foreign = Get-DebloaterUpdate -Feed $feed -Current '0.4.0'
        Assert ((Get-Refusal $foreign) -eq (Get-DebloaterText 'update.fail.signature')) 'an installer signed with another key was accepted'

        # 4. A signature that is not one at all.
        Set-TestFeed '9.9.9' (Get-TestHash $changed) 'not a signature'
        $junk = Get-DebloaterUpdate -Feed $feed -Current '0.4.0'
        Assert ((Get-Refusal $junk) -eq (Get-DebloaterText 'update.fail.signature')) 'an installer with a junk signature was accepted'
        Assert (-not (Test-Path -LiteralPath (Join-Path $env:DEBLOATER_DATA 'updates'))) 'a refused download was kept'

        # A feed that leaves out the signature is not a feed.
        [IO.File]::WriteAllText((Join-Path $feedDir 'update.json'), '{ "version": "9.9.9", "url": "x", "sha256": "y" }')
        $said = ''
        try { [void](Get-DebloaterUpdate -Feed $feed -Current '0.4.0') } catch { $said = $_.Exception.Message }
        Assert ($said -like '*incomplete*') 'a feed without a signature was taken as complete'

        # What was found is remembered until this copy has caught up with it.
        Set-DebloaterKnownUpdate $update
        Assert ((Get-DebloaterKnownUpdate).Version -eq '9.9.9') 'a found update was not remembered'
        Set-DebloaterKnownUpdate ([pscustomobject]@{ Version = '0.0.1' })
        Assert ($null -eq (Get-DebloaterKnownUpdate)) 'an update older than this copy was still offered'
        Assert (-not (Test-Path -LiteralPath (Join-Path $env:DEBLOATER_DATA 'update.json'))) 'an outdated note of an update was kept'
    } finally {
        $env:DEBLOATER_DATA = $saved
        $key.Dispose()
        $other.Dispose()
    }
}

Check 'the tool carries the public half of the update key, and only that' {
    $file = Join-Path $src 'update-key.xml'
    Assert (Test-Path -LiteralPath $file) 'src\update-key.xml is missing; run scripts\new-update-key.ps1 once'
    $xml = [IO.File]::ReadAllText($file)
    Assert ($xml -match '<Modulus>' -and $xml -match '<Exponent>') 'src\update-key.xml is not an RSA key'
    Assert ($xml -notmatch '<D>|<P>|<Q>|<DP>|<DQ>|<InverseQ>') 'src\update-key.xml holds the PRIVATE key; it must never be in this folder'
    Assert ((Get-DebloaterUpdateKey) -eq $xml.Trim()) 'the tool does not read the key that ships with it'
    # No private key anywhere in the project.
    foreach ($found in @(Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object {
            $_.Extension -in '.xml', '.json', '.txt', '.ps1', '.psm1', '.cs', '.md' -and $_.Length -lt 400000 -and
            $_.FullName -notlike '*\dist\*' -and $_.FullName -notlike '*\bin\*' -and $_.FullName -ne $PSCommandPath })) {
        Assert ([IO.File]::ReadAllText($found.FullName) -notmatch '<InverseQ>') "$($found.Name) holds a private key"
    }
    # Where the maintainer's private half is on this PC, it has to be the one the public half belongs to.
    $private = Join-Path $env:APPDATA 'Coursion\keys\windows-debloater-update.xml'
    if (Test-Path -LiteralPath $private) {
        $signer = New-Object System.Security.Cryptography.RSACryptoServiceProvider -ArgumentList (New-Object System.Security.Cryptography.CspParameters 24)
        $checker = New-Object System.Security.Cryptography.RSACryptoServiceProvider -ArgumentList (New-Object System.Security.Cryptography.CspParameters 24)
        try {
            $signer.PersistKeyInCsp = $false
            $checker.PersistKeyInCsp = $false
            $signer.FromXmlString([IO.File]::ReadAllText($private))
            $checker.FromXmlString($xml)
            $sample = [Text.Encoding]::ASCII.GetBytes('windows-debloater')
            Assert ($checker.VerifyData($sample, 'SHA256', $signer.SignData($sample, 'SHA256'))) 'the private key on this PC and src\update-key.xml are not a pair'
        } finally { $signer.Dispose(); $checker.Dispose() }
    }
}

# ---------------------------------------------------------------- The programs

$binDir = Join-Path $root 'bin'
$appExe = Join-Path $binDir 'WindowsDebloater.exe'
$setupExe = Join-Path $binDir 'WindowsDebloaterSetup.exe'

Check 'the program and the installer build, and carry the version' {
    foreach ($file in @(Get-ChildItem -LiteralPath (Join-Path $root 'exe'), (Join-Path $root 'setup') -Filter '*.cs')) {
        Assert (-not [regex]::IsMatch([IO.File]::ReadAllText($file.FullName), '[^\x00-\x7F]')) "$($file.Name) contains non-ASCII characters"
    }
    $output = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'scripts\build-exe.ps1') 2>&1
    Assert ($LASTEXITCODE -eq 0) ("the build failed: " + ($output -join ' '))
    $version = Get-DebloaterVersion
    foreach ($file in $appExe, $setupExe) {
        Assert (Test-Path -LiteralPath $file) "$(Split-Path -Leaf $file) was not built"
        $info = (Get-Item -LiteralPath $file).VersionInfo
        Assert ($info.ProductVersion -eq $version) "$(Split-Path -Leaf $file) says version $($info.ProductVersion), src\version.txt says $version"
        Assert ($info.CompanyName -eq 'Coursion Studio') "$(Split-Path -Leaf $file) has no publisher name"
    }
}

# Code signing needs a certificate, and the real one sits on a token or in a cloud. So
# this makes one that exists only in memory for the length of the check: nothing is
# added to the certificate store. No PC trusts it, which is allowed for here and
# refused everywhere else.
function New-TestSigningCertificate {
    $key = [Security.Cryptography.RSA]::Create(2048)
    $request = New-Object Security.Cryptography.X509Certificates.CertificateRequest('CN=Windows Debloater Test Signing', $key,
        [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1)
    $uses = New-Object Security.Cryptography.OidCollection
    [void]$uses.Add((New-Object Security.Cryptography.Oid('1.3.6.1.5.5.7.3.3')))
    $request.CertificateExtensions.Add((New-Object Security.Cryptography.X509Certificates.X509EnhancedKeyUsageExtension($uses, $true)))
    $certificate = $request.CreateSelfSigned([DateTimeOffset]::Now.AddDays(-1), [DateTimeOffset]::Now.AddDays(2))
    return [pscustomobject]@{ Key = $key; Certificate = $certificate }
}

Check 'a signed program is recognised, and a changed, unsigned or wrongly signed one is not' {
    . (Join-Path $root 'scripts\CodeSigning.ps1')
    Assert (Test-Path -LiteralPath $appExe) 'the program was not built'
    $signed = Join-Path $temp 'signed.exe'
    Copy-Item -LiteralPath $appExe -Destination $signed
    $inStore = @(Get-ChildItem -Path Cert:\CurrentUser\My).Count

    $made = New-TestSigningCertificate
    $key = $made.Key
    $certificate = $made.Certificate
    try {
        Add-CodeSignature -Path $signed -Certificate $certificate -AllowUntrusted
        $mark = $certificate.Thumbprint
        Assert ((Get-CodeSignatureProblem -Path $signed -Thumbprint $mark -AllowUntrusted) -eq '') 'a freshly signed program was not recognised'
        Assert ((Get-CodeSignatureProblem -Path $signed -Thumbprint $mark) -like 'Windows does not accept*') 'a certificate no PC trusts was accepted for a release'
        Assert ((Get-CodeSignatureProblem -Path $signed -Thumbprint ('0' * 40) -AllowUntrusted) -like 'it is signed by another certificate*') 'a program signed by someone else was accepted'
        Assert ((Get-CodeSignatureProblem -Path $signed -Thumbprint $mark -RequireTimestamp -AllowUntrusted) -like '*no time on it*') 'a signature without a time was accepted for a release'
        Assert ((Get-CodeSignatureProblem -Path $appExe -Thumbprint $mark -AllowUntrusted) -eq 'it is not signed') 'an unsigned program was taken as signed'

        $changed = Join-Path $temp 'changed.exe'
        $bytes = [IO.File]::ReadAllBytes($signed)
        $bytes[2000] = $bytes[2000] -bxor 1
        [IO.File]::WriteAllBytes($changed, $bytes)
        Assert ((Get-CodeSignatureProblem -Path $changed -Thumbprint $mark -AllowUntrusted) -eq 'it was changed after it was signed') 'a program changed after signing was accepted'
    } finally {
        $certificate.Dispose()
        $key.Dispose()
    }
    Assert (@(Get-ChildItem -Path Cert:\CurrentUser\My).Count -eq $inStore) 'the check left a certificate in the store'
}

# The scripts do the work, so a signed release signs them too. Signing adds a block of
# text to a file, which is why it is done to the copies that ship and never to src.
Check 'the scripts a release ships are signed as copies, and a changed one is noticed' {
    . (Join-Path $root 'scripts\CodeSigning.ps1')
    $ours = @(Get-ChildItem -LiteralPath $src -Recurse -File | Where-Object { $_.Extension -in '.ps1', '.psm1' })
    $before = @{}
    foreach ($file in $ours) { $before[$file.FullName] = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash }
    $shipped = Join-Path $temp 'signed-src'
    Copy-Item -LiteralPath $src -Destination $shipped -Recurse
    $other = Join-Path $shipped 'lang\en.json'
    $otherBefore = (Get-FileHash -LiteralPath $other -Algorithm SHA256).Hash

    $made = New-TestSigningCertificate
    try {
        $mark = $made.Certificate.Thumbprint
        $count = Add-ScriptSignatures -Folder $shipped -Certificate $made.Certificate -AllowUntrusted
        Assert ($count -gt 0 -and $count -eq $ours.Count) "signed $count scripts, src has $($ours.Count)"
        $copies = @(Get-ChildItem -LiteralPath $shipped -Recurse -File | Where-Object { $_.Extension -in '.ps1', '.psm1' })
        foreach ($file in $copies) {
            $problem = Get-CodeSignatureProblem -Path $file.FullName -Thumbprint $mark -AllowUntrusted
            Assert ($problem -eq '') "$($file.Name): $problem"
            $tokens = $null; $errors = $null
            [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors)
            Assert (@($errors).Count -eq 0) "$($file.Name) no longer parses once it is signed"
        }
        Assert ((Get-FileHash -LiteralPath $other -Algorithm SHA256).Hash -eq $otherBefore) 'a file that is not a script was changed'
        foreach ($file in $ours) {
            Assert ((Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash -eq $before[$file.FullName]) "$($file.Name) in src was changed; only the copies may be signed"
        }

        $changed = $copies[0].FullName
        [IO.File]::WriteAllText($changed, ("# One line more.`r`n" + [IO.File]::ReadAllText($changed)))
        Assert ((Get-CodeSignatureProblem -Path $changed -Thumbprint $mark -AllowUntrusted) -eq 'it was changed after it was signed') 'a script changed after signing was accepted'
    } finally {
        $made.Certificate.Dispose()
        $made.Key.Dispose()
    }
}

# For one run the certificate can be named in the environment instead of in the file.
Check 'the certificate can be named for one run, and a wrong name is refused' {
    . (Join-Path $root 'scripts\CodeSigning.ps1')
    $keptFile = $script:CodeSigningFile
    $keptMark = $env:CODESIGN_THUMBPRINT
    $keptServer = $env:CODESIGN_TIMESTAMP
    try {
        $script:CodeSigningFile = Join-Path $temp 'no-code-signing.json'
        $env:CODESIGN_THUMBPRINT = $null
        $env:CODESIGN_TIMESTAMP = $null
        Assert ($null -eq (Get-CodeSigningSetup)) 'a certificate was found where none has been chosen'

        $env:CODESIGN_THUMBPRINT = 'ab cd ' + ('01' * 18)
        $setup = Get-CodeSigningSetup
        Assert ($setup.Thumbprint -eq ('ABCD' + ('01' * 18))) "the thumbprint was read as $($setup.Thumbprint)"
        Assert ([bool]$setup.Timestamp) 'no time server was chosen'
        $env:CODESIGN_TIMESTAMP = 'http://time.example'
        Assert ((Get-CodeSigningSetup).Timestamp -eq 'http://time.example') 'the given time server was not used'

        $env:CODESIGN_THUMBPRINT = 'not a thumbprint'
        $refused = $false
        try { [void](Get-CodeSigningSetup) } catch { $refused = $true }
        Assert $refused 'a thumbprint that is none was accepted'
    } finally {
        $script:CodeSigningFile = $keptFile
        $env:CODESIGN_THUMBPRINT = $keptMark
        $env:CODESIGN_TIMESTAMP = $keptServer
    }
}

# The certificate itself can never be in the repository, and neither can which one it is.
Check 'nothing about the signing certificate is kept in the project' {
    Assert (-not (Test-Path -LiteralPath (Join-Path $root 'code-signing.json'))) 'the choice of certificate belongs in %APPDATA%\Coursion\keys, not here'
    foreach ($found in @(Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object { $_.Extension -in '.pfx', '.p12', '.pvk', '.snk' -and $_.FullName -notlike '*\design\*' })) {
        Assert $false "$($found.Name) looks like a certificate with its key; it must not be in the project"
    }
}
Check 'the installer has its texts in every language' {
    $english = $languages['en']
    $wanted = @()
    foreach ($file in @(Get-ChildItem -LiteralPath (Join-Path $root 'setup') -Filter '*.cs')) {
        $wanted += @([regex]::Matches([IO.File]::ReadAllText($file.FullName), '"(setup\.[a-z.]+[a-z])"') | ForEach-Object { $_.Groups[1].Value })
    }
    # Keys put together from a word while the installer runs.
    foreach ($word in 'install', 'update', 'reinstall') { $wanted += "setup.$word.heading", "setup.btn.$word" }
    foreach ($word in 'install', 'update', 'uninstall') { $wanted += "setup.work.$word" }
    foreach ($step in 'start', 'close', 'copy', 'shortcut', 'unlink', 'register', 'files', 'done') { $wanted += "setup.step.$step" }
    $wanted = @($wanted | Sort-Object -Unique)
    Assert ($wanted.Count -gt 30) 'the installer''s texts were not found in its code'
    foreach ($key in $wanted) { Assert ($english.ContainsKey($key)) "the installer asks for a text that does not exist: $key" }
    $unused = @($english.Keys | Where-Object { $_ -like 'setup.*' -and $wanted -notcontains $_ })
    Assert ($unused.Count -eq 0) ('texts for the installer that it never shows: ' + ($unused -join ', '))
}

Check 'the setup window draws every one of its pages, in every language' {
    Assert (Test-Path -LiteralPath $setupExe) 'the installer was not built'
    foreach ($code in $languages.Keys) {
        $shots = Join-Path $temp ('setup-pages-' + $code)
        $process = Start-Process -FilePath $setupExe -ArgumentList ('"/shots=' + $shots + '" /lang=' + $code + ' "/sandbox=' + (Join-Path $temp 'shot-box') + '"') -PassThru
        Assert ($process.WaitForExit(90000)) 'drawing the setup window did not finish'
        Assert ($process.ExitCode -eq 0) "drawing the setup window in $code failed; see %TEMP%\WindowsDebloaterSetup.log"
        $pages = @(Get-ChildItem -LiteralPath $shots -Filter 'setup-*.png' | Where-Object { $_.Length -gt 20000 })
        Assert ($pages.Count -eq 11) "expected 11 pages of the setup window in $code, got $($pages.Count)"
    }
}

# Runs the installer with everything pointed at a folder in TEMP and at the scratch
# registry key, so the real Start menu and the real list of installed apps never see it.
function Invoke-TestSetup {
    param([string]$Program, [string]$Box, [string]$Arguments)
    $process = Start-Process -FilePath $Program -ArgumentList ($Arguments + ' "/sandbox=' + $Box + '"') -PassThru
    Assert ($process.WaitForExit(60000)) 'the installer did not finish'
    return $process.ExitCode
}

Check 'the installer puts the program in place, updates it and takes it away again' {
    Assert (Test-Path -LiteralPath $setupExe) 'the installer was not built'
    # A space in the path, because a user name can have one.
    $box = Join-Path $temp 'setup box'
    $dir = Join-Path $box 'program files'
    $entry = "$scratchKey\Uninstall"
    try {
        Assert ((Invoke-TestSetup $setupExe $box '/S /desktop') -eq 0) 'installing failed'
        foreach ($name in 'WindowsDebloater.exe', 'Uninstall.exe', 'installed.txt', 'LICENSE.md', 'docs\changes.md', 'src\Debloater.ps1') {
            Assert (Test-Path -LiteralPath (Join-Path $dir $name)) "$name was not installed"
        }
        $wanted = @(Get-ChildItem -LiteralPath $src -Recurse -File | ForEach-Object { $_.FullName.Substring($src.Length) } | Sort-Object)
        $found = @(Get-ChildItem -LiteralPath (Join-Path $dir 'src') -Recurse -File | ForEach-Object { $_.FullName.Substring((Join-Path $dir 'src').Length) } | Sort-Object)
        Assert (($wanted -join '|') -eq ($found -join '|')) 'the installed src folder differs from the one here'

        $shell = New-Object -ComObject Shell.Application
        foreach ($place in 'start menu', 'desktop') {
            $link = $shell.Namespace((Join-Path $box $place)).ParseName('Windows Debloater.lnk')
            Assert ($null -ne $link) "no shortcut in the $place"
            Assert ($link.GetLink.Path -eq (Join-Path $dir 'WindowsDebloater.exe')) "the $place shortcut points at $($link.GetLink.Path)"
            # The id the window gives itself; with it the taskbar treats them as one program.
            Assert ($link.ExtendedProperty('System.AppUserModel.ID') -eq 'Coursion.WindowsDebloater') "the $place shortcut has no application id"
        }

        $listed = Get-ItemProperty -LiteralPath $entry
        Assert ($listed.DisplayName -eq 'Windows Debloater') 'the entry for Installed apps has the wrong name'
        Assert ($listed.DisplayVersion -eq (Get-DebloaterVersion)) 'the entry for Installed apps has the wrong version'
        Assert ($listed.InstallLocation -eq $dir) 'the entry for Installed apps has the wrong folder'
        Assert ($listed.UninstallString -eq ('"' + (Join-Path $dir 'Uninstall.exe') + '" /uninstall')) 'the entry for Installed apps cannot uninstall'

        # An update takes a file the older version listed and leaves a stranger alone.
        [IO.File]::WriteAllText((Join-Path $dir 'src\gone-in-this-version.ps1'), '# old')
        [IO.File]::AppendAllText((Join-Path $dir 'installed.txt'), "src\gone-in-this-version.ps1`r`n")
        [IO.File]::WriteAllText((Join-Path $dir 'my notes.txt'), 'not the installer''s')
        Assert ((Invoke-TestSetup $setupExe $box '/S') -eq 0) 'updating failed'
        Assert (-not (Test-Path -LiteralPath (Join-Path $dir 'src\gone-in-this-version.ps1'))) 'an update left a file of the older version behind'
        Assert (Test-Path -LiteralPath (Join-Path $dir 'my notes.txt')) 'an update deleted a file that was not its own'
        Assert (Test-Path -LiteralPath (Join-Path $dir 'src\Debloater.ps1')) 'an update lost the scripts'

        if (-not $SkipWindow) {
            # The way the tool updates itself: the installer shows only its bar, puts
            # the files in place and opens the program again. In a sandbox "opening"
            # is the program's off-screen walk in demo mode, the same one the scripts
            # do further down, so this also proves the installed program works.
            $out = Join-Path $box 'launched'
            $saved = $env:DEBLOATER_DATA
            $env:DEBLOATER_DATA = Join-Path $box 'data'
            try {
                Assert ((Invoke-TestSetup $setupExe $box '/update') -eq 0) 'updating the way the tool updates itself failed'
                $reportFile = Join-Path $out 'selftest.json'
                $problem = Join-Path $out 'exe-error.txt'
                for ($wait = 0; $wait -lt 600 -and -not (Test-Path -LiteralPath $reportFile) -and -not (Test-Path -LiteralPath $problem); $wait++) { Start-Sleep -Milliseconds 500 }
            } finally { $env:DEBLOATER_DATA = $saved }
            Assert (-not (Test-Path -LiteralPath $problem)) ('the program opened after the update reported: ' + $(if (Test-Path -LiteralPath $problem) { Get-Content -LiteralPath $problem -Raw }))
            Assert (Test-Path -LiteralPath $reportFile) 'the program was not opened after the update, or never finished its walk'
            $report = Get-Content -LiteralPath $reportFile -Raw | ConvertFrom-Json
            Assert ([bool]$report.ok) ("the walk of the program opened after the update: " + $report.error)
            Assert ($report.done -eq $catalog.Count -and $report.failed -eq 0) 'the installed program did not get through every item'
            Assert ([bool]$report.updateShown) 'the installed program did not show its update sheet'
            # The program has just written its report; give it a moment to close.
            for ($wait = 0; $wait -lt 40 -and @(Get-Process -Name WindowsDebloater -ErrorAction SilentlyContinue | Where-Object { $_.Path -like ($dir + '\*') }).Count -gt 0; $wait++) { Start-Sleep -Milliseconds 250 }
        }

        # Uninstalling keeps the history unless asked, and never takes the stranger.
        [void](New-Item -ItemType Directory -Force -Path (Join-Path $box 'data\runs\20260101-000000'))
        [IO.File]::WriteAllText((Join-Path $box 'data\settings.json'), '{}')
        Assert ((Invoke-TestSetup (Join-Path $dir 'Uninstall.exe') $box '/uninstall /S') -eq 0) 'uninstalling failed'
        # The uninstaller deletes itself a moment after it ends.
        for ($wait = 0; $wait -lt 40 -and (Test-Path -LiteralPath (Join-Path $dir 'Uninstall.exe')); $wait++) { Start-Sleep -Milliseconds 250 }
        $left = @(Get-ChildItem -LiteralPath $dir -Recurse -File | ForEach-Object { $_.Name })
        Assert (($left -join ',') -eq 'my notes.txt') ('uninstalling left: ' + ($left -join ', '))
        foreach ($place in 'start menu', 'desktop') {
            Assert (-not (Test-Path -LiteralPath (Join-Path $box "$place\Windows Debloater.lnk"))) "uninstalling left the $place shortcut"
        }
        Assert (-not (Test-Path -LiteralPath $entry)) 'uninstalling left the entry for Installed apps'
        Assert (Test-Path -LiteralPath (Join-Path $box 'data\runs\20260101-000000')) 'uninstalling deleted the history without being asked'

        # With /purge the history goes too.
        Assert ((Invoke-TestSetup $setupExe $box '/S') -eq 0) 'installing again failed'
        Assert ((Invoke-TestSetup $setupExe $box '/uninstall /S /purge') -eq 0) 'uninstalling with /purge failed'
        Assert (-not (Test-Path -LiteralPath (Join-Path $box 'data'))) 'uninstalling with /purge left the history'
        Assert (-not (Test-Path -LiteralPath (Join-Path $dir 'WindowsDebloater.exe'))) 'uninstalling from the installer itself left the program'
    } finally {
        if (Test-Path $scratchKey) { Remove-Item -Path $scratchKey -Recurse -Force }
    }
}

if (-not $SkipWindow) {
    Check 'the window walks through every page, both runs, the finished overview and undo in demo mode' {
        $out = Join-Path $temp 'window'
        $arguments = '-NoProfile -ExecutionPolicy Bypass -File "' + $entryScript + '" -Demo -Lang en -SelfTest "' + $out + '"'
        $process = Start-Process -FilePath 'powershell.exe' -ArgumentList $arguments -WindowStyle Hidden -PassThru
        Assert ($process.WaitForExit(300000)) 'the window self-test did not finish'
        $reportFile = Join-Path $out 'selftest.json'
        Assert (Test-Path $reportFile) 'no self-test report was written'
        $report = Get-Content -LiteralPath $reportFile -Raw | ConvertFrom-Json
        Assert ([bool]$report.ok) ("self-test error: " + $report.error)
        Assert ($report.failed -eq 0) ("failed items: " + (@($report.failures) -join ' | '))
        Assert ($report.done -eq $catalog.Count) "expected $($catalog.Count) items, the window reported $($report.done)"
        Assert ([bool]$report.finishedHome) 'the overview never showed the finished board'
        Assert ($report.undone -gt 0) 'reverting a run was not exercised'
        Assert ([bool]$report.updateShown) 'the update pill and its sheet were not exercised'
        Assert ([bool]$report.selectionsShown) 'choosing, saving and opening selections was not exercised'
        Assert (@(Get-ChildItem -LiteralPath $out -Filter '*.png').Count -ge 20) 'screenshots are missing'
        $cut = @($report.cut | Where-Object { $_ })
        Assert ($cut.Count -eq 0) ('texts that do not fit their place: ' + ($cut -join ' | '))
    }

    # A translation runs longer than the English it was made from. Each of the other
    # languages walks the window too, side by side and at its smallest size, where there
    # is the least room, and says which texts did not fit.
    Check 'in every other language the window walks through too, and no text is cut short' {
        $walks = @()
        $savedData = $env:DEBLOATER_DATA
        $savedSize = $env:DEBLOATER_TEST_SIZE
        try {
            $env:DEBLOATER_TEST_SIZE = '980x680'
            foreach ($code in @($languages.Keys | Where-Object { $_ -ne 'en' } | Sort-Object)) {
                $out = Join-Path $temp ('window-' + $code)
                # A folder of its own each, or they would write over one another's settings.
                $env:DEBLOATER_DATA = Join-Path $out 'data'
                $arguments = '-NoProfile -ExecutionPolicy Bypass -File "' + $entryScript + '" -Demo -Lang ' + $code + ' -SelfTest "' + $out + '"'
                $walks += [pscustomobject]@{ Code = $code; Out = $out; Process = (Start-Process -FilePath 'powershell.exe' -ArgumentList $arguments -WindowStyle Hidden -PassThru) }
            }
        } finally {
            $env:DEBLOATER_DATA = $savedData
            $env:DEBLOATER_TEST_SIZE = $savedSize
        }
        Assert ($walks.Count -gt 0) 'there is no language besides English'
        foreach ($walk in $walks) {
            Assert ($walk.Process.WaitForExit(900000)) ($walk.Code + ': the window self-test did not finish')
            $reportFile = Join-Path $walk.Out 'selftest.json'
            Assert (Test-Path $reportFile) ($walk.Code + ': no self-test report was written')
            $report = Get-Content -LiteralPath $reportFile -Raw -Encoding UTF8 | ConvertFrom-Json
            Assert ([bool]$report.ok) ($walk.Code + ': self-test error: ' + $report.error)
            $cut = @($report.cut | Where-Object { $_ })
            Assert ($cut.Count -eq 0) ($walk.Code + ': texts that do not fit their place: ' + ($cut -join ' | '))
        }
    }
}

Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue

Write-Host ''
Write-Host ("{0} passed, {1} failed" -f $script:Passed, $script:Failed)
if ($script:Failed -gt 0) { exit 1 }
exit 0
