# Debloater.UI.ps1
# The window. Dot-sourced by Debloater.ps1 after the engine module is loaded.
#
# The layout and every visual style live in ui\MainWindow.xaml, the things the screen
# shows are the small classes in ui\ViewModels.cs, and this file holds the behaviour.
# The window never changes the PC itself: it writes a plan and starts hidden worker
# processes (Invoke-DebloaterWorker in the engine), then shows their progress.
#
# How it is used: there is no sidebar. The overview lists the areas next to a panel
# with the one Debloat button, and History and Settings are two buttons in the top bar.
# The recommended changes are ticked when the window opens. Areas are for changing what
# is ticked. Debloat always applies everything ticked in every area, after one
# confirmation. While it runs, each area is a lane that fills up; afterwards the overview
# says what was done, until there is something to do again.
#
# How it looks follows the Coursion house style: warm ink, hairlines, and one accent
# that is kept for what can be pressed and what is selected. An area is told apart by
# its icon and its name, so nothing here gives an area a colour of its own.

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml
if (-not ('Debloater.Ui.ItemVm' -as [type])) {
    Add-Type -TypeDefinition (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'ui\ViewModels.cs') -Raw)
}
if (-not ('Debloater.Ui.Glide' -as [type])) {
    Add-Type -TypeDefinition (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'ui\Motion.cs') -Raw) `
        -ReferencedAssemblies PresentationFramework, PresentationCore, WindowsBase, System.Xaml
}

# The overview, the areas in the order they are listed, then History and Settings.
# File names the page's picture in ui\icons; the glyph stands in when it is missing.
# An area with Tiles shows its rows as tiles, one for each row of the catalog, with the
# changes of a row behind its tile; the others list their changes one under the other.
$script:Pages = @(
    @{ Id = 'home';     Glyph = 0xEA99; Groups = @(); File = 'overview' },
    @{ Id = 'apps';     Glyph = 0xE71D; Groups = @('remove', 'optional', 'gaming'); File = 'apps' },
    @{ Id = 'ads';      Glyph = 0xE789; Groups = @('promoted', 'start', 'tips', 'privacy'); File = 'ads' },
    @{ Id = 'privacy';  Glyph = 0xEA18; Groups = @('settings', 'senders', 'firewall'); File = 'privacy'; Tiles = $true },
    @{ Id = 'edge';     Glyph = 0xE774; Groups = @('edge', 'widgets'); File = 'edge' },
    @{ Id = 'look';     Glyph = 0xE771; Groups = @('lock', 'desktop'); File = 'look' },
    @{ Id = 'onedrive'; Glyph = 0xE753; Groups = @('onedrive'); File = 'onedrive' },
    @{ Id = 'history';  Glyph = 0xE81C; Groups = @(); File = 'history' },
    @{ Id = 'settings'; Glyph = 0xE713; Groups = @(); File = 'settings' }
)
$script:CategoryIds = @('apps', 'ads', 'privacy', 'edge', 'look', 'onedrive')
$script:ViewNames = @('ViewLoading', 'ViewHome', 'ViewList', 'ViewProgress', 'ViewResult', 'ViewHistory', 'ViewSettings')
$script:RepoUrl = 'https://github.com/Coursion-Studio/windows-debloater'

# The two themes. The values are Coursion's tokens: warm ink with a coral accent, and
# the same on warm paper. Text, lines and fills are all taken from the theme, so
# nothing is left white on white when it changes.
#   Window, BaseTop   the base of the window, a shade lighter at the top
#   CornerLight       the faint wash of the accent in the top left corner
#   RimHead           the bright end of the light that travels round the Debloat button
#   Brushes           every plain colour the layout asks for, by resource name
$script:Palettes = @{
    dark  = @{
        Window = '#0E0C10'; BaseTop = '#161418'; CornerLight = '#21FF7A59'; RimHead = '#FFFFFF'
        Brushes = @{
            Text = '#F5F3F2'; Text2 = '#B8B3B0'; Text3 = '#94FFFFFF'; Text4 = '#6BFFFFFF'
            Accent = '#FF7A59'; OnAccent = '#FFFFFF'; AccentText = '#FFB199'; Wash = '#21FF7A59'; Line = '#61FF7A59'
            Edge = '#24FFFFFF'; RuleFill = '#14FFFFFF'; CardFill = '#08FFFFFF'; ChipFill = '#12FFFFFF'; Chip2 = '#1FFFFFFF'
            Well = '#47000000'; Sheet = '#1B181D'; Dim = '#B8060507'
            SuccessFg = '#2ECC71'; SuccessBg = '#292ECC71'; SuccessLine = '#732ECC71'
            CautionFg = '#F5B041'; CautionBg = '#26F39C12'; CautionLine = '#66F39C12'
            DangerFg = '#F26B5C'; DangerBg = '#26E74C3C'; DangerLine = '#66E74C3C'
            BoxBorder = '#66FFFFFF'; ScrollThumb = '#2EFFFFFF'
        }
    }
    light = @{
        Window = '#F3EFEB'; BaseTop = '#FBF9F7'; CornerLight = '#2EFF7A59'; RimHead = '#FF4F1F'
        Brushes = @{
            Text = '#1B1719'; Text2 = '#5C5557'; Text3 = '#941B1719'; Text4 = '#701B1719'
            Accent = '#EB5A33'; OnAccent = '#FFFFFF'; AccentText = '#B93C17'; Wash = '#1FEB5A33'; Line = '#70EB5A33'
            Edge = '#291B1719'; RuleFill = '#171B1719'; CardFill = '#B3FFFFFF'; ChipFill = '#0F1B1719'; Chip2 = '#1C1B1719'
            Well = '#0D1B1719'; Sheet = '#FBF9F7'; Dim = '#851B1719'
            SuccessFg = '#1B8748'; SuccessBg = '#242ECC71'; SuccessLine = '#802ECC71'
            CautionFg = '#96590A'; CautionBg = '#2EF39C12'; CautionLine = '#80F39C12'
            DangerFg = '#B93226'; DangerBg = '#21E74C3C'; DangerLine = '#73E74C3C'
            BoxBorder = '#731B1719'; ScrollThumb = '#3D1B1719'
        }
    }
}
# The accent as a fill, lit from above, and Coursion's signature gradient for the app's mark.
$script:AccentFill = @('#FF8A66', '#F2643F')
$script:BrandFill = @('#FF8A66', '#E04A8B')

$script:Ui = @{}
$script:BrushConverter = New-Object Windows.Media.BrushConverter
$script:IconCache = @{}

# ================================================================ Small helpers

function Brush {
    param([string]$Color)
    $brush = $script:BrushConverter.ConvertFromString($Color)
    $brush.Freeze()
    return $brush
}

function ConvertTo-Color { param([string]$Hex) return [Windows.Media.ColorConverter]::ConvertFromString($Hex) }

# The same colour with an alpha value from 0 to 255, as "#AARRGGBB".
function Get-AlphaColor {
    param([string]$Hex, [int]$Alpha)
    $c = ConvertTo-Color $Hex
    return ('#{0:X2}{1:X2}{2:X2}{3:X2}' -f $Alpha, $c.R, $c.G, $c.B)
}

# Fills a brush with colour stops: spread evenly, or at the offsets given.
function Add-GradientStops {
    param($Brush, [string[]]$Colors, [double[]]$Offsets)
    for ($i = 0; $i -lt $Colors.Count; $i++) {
        $offset = [double]0
        if ($Offsets) { $offset = $Offsets[$i] }
        elseif ($Colors.Count -gt 1) { $offset = $i / ($Colors.Count - 1) }
        $Brush.GradientStops.Add((New-Object Windows.Media.GradientStop((ConvertTo-Color $Colors[$i]), $offset)))
    }
}

# A gradient along a line; the points are fractions of whatever it fills.
function New-Gradient {
    param([string[]]$Colors, [double]$X1 = 0, [double]$Y1 = 0, [double]$X2 = 1, [double]$Y2 = 1, [double[]]$Offsets)
    $brush = New-Object Windows.Media.LinearGradientBrush
    $brush.StartPoint = New-Object Windows.Point($X1, $Y1)
    $brush.EndPoint = New-Object Windows.Point($X2, $Y2)
    Add-GradientStops $brush $Colors $Offsets
    $brush.Freeze()
    return $brush
}

# A gradient that spreads out from the middle of whatever it fills.
function New-Radial {
    param([string[]]$Colors, [double[]]$Offsets)
    $brush = New-Object Windows.Media.RadialGradientBrush
    Add-GradientStops $brush $Colors $Offsets
    $brush.Freeze()
    return $brush
}

# The one light in the window: a faint wash of the accent that falls in from above the
# top left corner of the content. It is measured in the layout's own units, so it keeps
# its size however wide the window is; $Left is where the content starts, which is
# well inside a very wide window.
function New-CornerLight {
    param([string]$Color, [double]$Left = 0)
    $brush = New-Object Windows.Media.RadialGradientBrush
    $brush.MappingMode = [Windows.Media.BrushMappingMode]::Absolute
    $brush.Center = New-Object Windows.Point(($Left + 46), -47)
    $brush.GradientOrigin = $brush.Center
    $brush.RadiusX = 520
    $brush.RadiusY = 520
    Add-GradientStops $brush @($Color, (Get-AlphaColor $Color 0))
    $brush.Freeze()
    return $brush
}

# Values that come back from a PowerShell function carry a wrapper. A resource
# dictionary would store the wrapper itself, so hand it the bare object.
function Set-Resource {
    param([string]$Key, $Value)
    $script:Window.Resources[$Key] = $Value.PSObject.BaseObject
}

function Glyph { param([int]$Code) return [string][char]$Code }

function New-Collection { return ,(New-Object 'System.Collections.ObjectModel.ObservableCollection[object]') }

# Section labels are set in capitals, in the monospaced face. The language decides how
# a letter is capitalised: Turkish has a dotted capital I.
function Format-Caps {
    param([string]$Text)
    if (-not $Text) { return '' }
    $culture = [Globalization.CultureInfo]::InvariantCulture
    try { $culture = [Globalization.CultureInfo]::GetCultureInfo((Get-DebloaterLanguage)) } catch {}
    return $Text.ToUpper($culture)
}

function Get-Page { param([string]$Id) return ($script:Pages | Where-Object { $_.Id -eq $Id } | Select-Object -First 1) }

# A picture for an area, if one has been supplied in ui\icons. Without one the area
# shows a plain box with a glyph.
function Get-AreaIcon {
    param([string]$PageId)
    if ($script:IconCache.ContainsKey($PageId)) { return $script:IconCache[$PageId] }
    $image = $null
    $file = Join-Path $PSScriptRoot ('ui\icons\' + (Get-Page $PageId).File + '.png')
    if (Test-Path -LiteralPath $file) {
        try {
            $bitmap = New-Object Windows.Media.Imaging.BitmapImage
            $bitmap.BeginInit()
            $bitmap.CacheOption = [Windows.Media.Imaging.BitmapCacheOption]::OnLoad
            $bitmap.DecodePixelWidth = 256
            $bitmap.UriSource = New-Object Uri($file)
            $bitmap.EndInit()
            $bitmap.Freeze()
            $image = $bitmap
        } catch {}
    }
    $script:IconCache[$PageId] = $image
    return $image
}

# The picture of a tile: ui\icons\rows\<row>.png. A tile without one shows none.
function Get-RowIcon {
    param([string]$Row)
    $key = 'row:' + $Row
    if ($script:IconCache.ContainsKey($key)) { return $script:IconCache[$key] }
    $image = $null
    $file = Join-Path $PSScriptRoot ('ui\icons\rows\' + $Row + '.png')
    if (Test-Path -LiteralPath $file) {
        try {
            $bitmap = New-Object Windows.Media.Imaging.BitmapImage
            $bitmap.BeginInit()
            $bitmap.CacheOption = [Windows.Media.Imaging.BitmapCacheOption]::OnLoad
            $bitmap.DecodePixelWidth = 160
            $bitmap.UriSource = New-Object Uri($file)
            $bitmap.EndInit()
            $bitmap.Freeze()
            $image = $bitmap
        } catch {}
    }
    $script:IconCache[$key] = $image
    return $image
}

function Set-Button {
    param($Button, [string]$Text, [bool]$Enabled, [bool]$Visible)
    $Button.Content = $Text
    $Button.IsEnabled = $Enabled
    if ($Visible) { $Button.Visibility = 'Visible' } else { $Button.Visibility = 'Collapsed' }
}

function Invoke-Guarded {
    param([scriptblock]$Action)
    try { & $Action } catch { Show-DebloaterError $_ }
}

function Show-DebloaterError {
    param($ErrorRecord)
    $text = $ErrorRecord.Exception.Message + "`n`n" + $ErrorRecord.ScriptStackTrace
    try {
        $root = Get-DebloaterDataRoot
        [void](New-Item -ItemType Directory -Force -Path $root)
        Add-Content -LiteralPath (Join-Path $root 'error.log') -Value ((Get-Date).ToString('s') + ' ' + $text) -Encoding UTF8
    } catch {}
    if ($script:SelfTestDir) { $script:SelfTestError = $text; return }
    [void][Windows.MessageBox]::Show($script:Window, $text, (T 'error.title'), 'OK', 'Error')
}

# Something went wrong inside the window's own machinery rather than in a handler of
# ours: a storyboard that cannot find its target, for example. It is written to the
# log and shown once; without this the window could stop drawing with no word of why.
function Register-DebloaterFault {
    param($Exception)
    $text = [string]$Exception
    try {
        $root = Get-DebloaterDataRoot
        [void](New-Item -ItemType Directory -Force -Path $root)
        Add-Content -LiteralPath (Join-Path $root 'error.log') -Value ((Get-Date).ToString('s') + ' ' + $text) -Encoding UTF8
    } catch {}
    if ($script:SelfTestDir) {
        if (-not $script:SelfTestError) { $script:SelfTestError = $text }
        return
    }
    if ($script:FaultShown) { return }
    $script:FaultShown = $true
    [void][Windows.MessageBox]::Show($script:Window, $Exception.Message, (T 'error.title'), 'OK', 'Error')
}

function Invoke-UiIdle {
    $script:Window.Dispatcher.Invoke([Action] {}, [Windows.Threading.DispatcherPriority]::ContextIdle)
}

# Brings one view to the front. A view that was not showing arrives with a short rise.
function Show-View {
    param([string]$Name)
    $arriving = ($script:CurrentView -ne $Name)
    foreach ($view in $script:ViewNames) {
        if ($view -eq $Name) { $script:Ui[$view].Visibility = 'Visible' } else { $script:Ui[$view].Visibility = 'Collapsed' }
    }
    $script:CurrentView = $Name
    if ($arriving -and $Name -ne 'ViewLoading') { Start-Entrance $script:Ui[$Name] 0 280 10 }
    # Room for what the layout starts by itself when a page appears, such as ticks drawing in.
    Register-Motion 500
}

function Open-Path {
    param([string]$Path)
    if ($Path -and (Test-Path -LiteralPath $Path)) { Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $Path + '"') }
}

# The licence that came with the tool, in Notepad; the copy on the project page when
# this one is missing.
function Open-Licence {
    $file = Get-DebloaterLicencePath
    if (Test-Path -LiteralPath $file) { Start-Process -FilePath 'notepad.exe' -ArgumentList ('"' + $file + '"') }
    else { Start-Process ($script:RepoUrl + '/blob/main/LICENSE.md') }
}
function Open-ChangesList {
    $file = Join-Path (Split-Path -Parent $PSScriptRoot) 'docs\changes.md'
    if (Test-Path -LiteralPath $file) { Start-Process -FilePath 'notepad.exe' -ArgumentList ('"' + $file + '"') }
    else { Start-Process ($script:RepoUrl + '/blob/main/docs/changes.md') }
}

# ================================================================ Motion
#
# Movement that is started from code goes through these helpers, so it can be switched
# off in one place ($script:Motion): Windows has a setting for people who do not want
# animations, and a PC that draws without a graphics card is too slow for them.
# Hover and press effects live in the layout file as visual states.

function New-Ease {
    param([string]$Kind)
    if ($Kind -eq 'back') { $ease = New-Object Windows.Media.Animation.BackEase; $ease.Amplitude = 0.45 }
    elseif ($Kind -eq 'quint') { $ease = New-Object Windows.Media.Animation.QuinticEase }
    else { $ease = New-Object Windows.Media.Animation.CubicEase }
    $ease.EasingMode = 'EaseOut'
    return $ease
}

# Remembers until when something is moving, so a screenshot can wait for it to settle.
function Register-Motion {
    param([double]$Milliseconds)
    $until = [DateTime]::UtcNow.AddMilliseconds($Milliseconds)
    if ($until -gt $script:MotionUntil) { $script:MotionUntil = $until }
}

# Moves one number of an element (opacity, an offset, a bar's value) to $To.
#   -From    start there instead of where it is now
#   -Delay   wait first, holding the start value
#   -Keep    $To is a new resting value: the property is set to it as well, so nothing
#            depends on the animation once it has finished
#   -Then    something to do when it has arrived
# Without -Keep the property returns to its own value at the end, which is what an
# entrance wants: it ends where the element belongs anyway.
function Start-Motion {
    param($Target, $Property, [double]$To, [double]$Milliseconds, $From = $null, [double]$Delay = 0, [string]$Ease = 'cubic', [switch]$Keep, [scriptblock]$Then)
    if (-not $Target) { return }
    if ($Keep -and $null -eq $From) { $From = [double]$Target.GetValue($Property) }
    if ($Keep) { $Target.SetValue($Property, $To) }
    if (-not $script:Motion) {
        $Target.BeginAnimation($Property, $null)
        if ($Then) { & $Then }
        return
    }

    $animation = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames
    $animation.FillBehavior = [Windows.Media.Animation.FillBehavior]::Stop
    if ($Then) { $animation.add_Completed($Then) }
    if ($null -ne $From) {
        $first = New-Object Windows.Media.Animation.DiscreteDoubleKeyFrame
        $first.Value = [double]$From
        $first.KeyTime = [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::Zero)
        [void]$animation.KeyFrames.Add($first)
        if ($Delay -gt 0) {
            $hold = New-Object Windows.Media.Animation.DiscreteDoubleKeyFrame
            $hold.Value = [double]$From
            $hold.KeyTime = [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromMilliseconds($Delay))
            [void]$animation.KeyFrames.Add($hold)
        }
    }
    $last = New-Object Windows.Media.Animation.EasingDoubleKeyFrame
    $last.Value = $To
    $last.KeyTime = [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromMilliseconds($Delay + $Milliseconds))
    $last.EasingFunction = New-Ease $Ease
    [void]$animation.KeyFrames.Add($last)
    $Target.BeginAnimation($Property, $animation)
    Register-Motion ($Delay + $Milliseconds)
}

# An element's own offset, created the first time it is needed.
function Get-Offset {
    param($Element)
    $transform = $Element.RenderTransform
    if ($transform -isnot [Windows.Media.TranslateTransform] -or $transform.IsFrozen) {
        $transform = New-Object Windows.Media.TranslateTransform
        $Element.RenderTransform = $transform
    }
    return $transform
}

# An element's own scale, likewise. One that came out of a template is shared and
# cannot be animated directly, so it is replaced by a private one.
function Get-Scale {
    param($Element)
    $transform = $Element.RenderTransform
    if ($transform -isnot [Windows.Media.ScaleTransform] -or $transform.IsFrozen) {
        $transform = New-Object Windows.Media.ScaleTransform
        $Element.RenderTransform = $transform
    }
    return $transform
}

# A quick swell and back, to show that a number has just changed.
function Start-Bump {
    param($Element, [double]$From = 1.16)
    if (-not $Element -or -not $script:Motion) { return }
    $scale = Get-Scale $Element
    Start-Motion $scale ([Windows.Media.ScaleTransform]::ScaleXProperty) 1 300 -From $From -Ease 'back'
    Start-Motion $scale ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 300 -From $From -Ease 'back'
}

# Something arrives: it fades in while rising a few pixels into its place.
function Start-Entrance {
    param($Element, [double]$Delay = 0, [double]$Milliseconds = 300, [double]$Rise = 14)
    if (-not $Element) { return }
    Start-Motion $Element ([Windows.UIElement]::OpacityProperty) 1 ($Milliseconds * 0.75) -From 0 -Delay $Delay
    if ($Rise -ne 0) {
        Start-Motion (Get-Offset $Element) ([Windows.Media.TranslateTransform]::YProperty) 0 $Milliseconds -From $Rise -Delay $Delay -Ease 'quint'
    }
}

# The items of a list arrive one after the other.
function Start-Cascade {
    param($ItemsControl, [double]$Delay = 0, [double]$Step = 45, [int]$Limit = 12, [double]$Rise = 16)
    if (-not $script:Motion -or -not $ItemsControl) { return }
    $ItemsControl.UpdateLayout()
    $count = [Math]::Min($Limit, $ItemsControl.Items.Count)
    for ($i = 0; $i -lt $count; $i++) {
        $container = $ItemsControl.ItemContainerGenerator.ContainerFromIndex($i)
        if ($container) { Start-Entrance $container ($Delay + $i * $Step) 340 $Rise }
    }
}

# Waits, with the window alive, until everything started above has come to rest.
function Wait-MotionSettled {
    while ([DateTime]::UtcNow -lt $script:MotionUntil.AddMilliseconds(60)) {
        Invoke-UiIdle
        Start-Sleep -Milliseconds 20
    }
    Invoke-UiIdle
}

# ================================================================ Theme

function Get-SystemTheme {
    $light = 1
    try { $light = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -ErrorAction Stop).AppsUseLightTheme } catch {}
    if ($light -eq 0) { return 'dark' }
    return 'light'
}

function Set-UiTheme {
    param([string]$Theme)
    $script:Theme = $Theme
    $effective = $Theme
    if ($Theme -eq 'system') { $effective = Get-SystemTheme }
    $script:EffectiveTheme = $effective

    $palette = $script:Palettes[$effective]
    foreach ($key in $palette.Brushes.Keys) { Set-Resource $key (Brush $palette.Brushes[$key]) }
    $accent = $palette.Brushes.Accent
    Set-Resource 'BaseFill' (New-Gradient @($palette.BaseTop, $palette.Window) 0 0 0 1)
    Set-Resource 'CornerLight' (New-CornerLight $palette.CornerLight $script:LightLeft)
    Set-Resource 'AccentFill' (New-Gradient $script:AccentFill 0 0 0 1)
    Set-Resource 'Brand' (New-Gradient $script:BrandFill 0 0 1 1)
    # Around the Debloat button: the light that breathes behind it, and the band that
    # travels along its rim, faint at its tail and brightest just behind its head.
    Set-Resource 'AuraBrush' (New-Radial @((Get-AlphaColor $accent 205), (Get-AlphaColor $accent 82), (Get-AlphaColor $accent 0)) @(0, 0.58, 1))
    Set-Resource 'RimBrush' (New-Gradient @((Get-AlphaColor $accent 0), $accent, $palette.RimHead, $accent) 0 0 0 1 @(0, 0.5, 0.86, 1))
    $script:Window.Background = Brush $palette.Window
    Set-WindowLook
}

# A bigger window shows the same layout larger instead of stretching it thin: the
# design is for 1140 by 780, and everything grows with the window up to 1.6 times.
function Update-Zoom {
    $window = $script:Window
    $zoom = [Math]::Min([double]$window.ActualWidth / 1140, [double]$window.ActualHeight / 780)
    $zoom = [Math]::Max([double]1, [Math]::Min([double]1.6, $zoom))
    # In steps, so dragging the edge does not lay everything out anew for every pixel.
    $zoom = [Math]::Round($zoom * 40) / 40
    if ($zoom -ne $script:Zoom) {
        $script:Zoom = $zoom
        if ($zoom -eq 1) { $script:Ui.Root.LayoutTransform = $null }
        else { $script:Ui.Root.LayoutTransform = New-Object Windows.Media.ScaleTransform($zoom, $zoom) }
    }
    # The top bar keeps clear of the window's own three buttons. When the window is much
    # wider than the column of content, the column's edge is already clear of them.
    $width = [double]$window.ActualWidth / $zoom
    $side = [Math]::Max([double]0, ($width - 1480) / 2)
    $script:Ui.TopBar.Margin = New-Object Windows.Thickness(34, 8, [Math]::Max([double]34, 150 - $side), 0)
    # The light stays above the corner of the content, wherever that is.
    $left = [Math]::Round($side)
    if ($left -ne $script:LightLeft) {
        $script:LightLeft = $left
        Set-Resource 'CornerLight' (New-CornerLight $script:Palettes[$script:EffectiveTheme].CornerLight $left)
    }
}

# Rounded corners, and a frame to match the theme, where Windows offers them.
function Set-WindowLook {
    try {
        $handle = (New-Object Windows.Interop.WindowInteropHelper($script:Window)).Handle
        if ($handle -ne [IntPtr]::Zero) { [Debloater.Ui.Win32]::SetWindowLook($handle, ($script:EffectiveTheme -eq 'dark')) }
    } catch {}
}

# ================================================================ State and selection

# Takes a fresh look at the PC, with the window waiting. Start-StateScan is the one to
# use where the window is busy showing something.
function Update-State {
    Set-State (Get-DebloaterState -Catalog $script:Catalog -Demo:$script:Demo)
}

# Looks at the PC on another thread and hands over to $Then, on the window's own
# thread, when the answer is in. The scan takes a noticeable moment on a slow disk, and
# while it ran in place nothing in the window could move. If the other thread cannot
# be set up, or reports a problem, the scan is done in place after all.
function Start-StateScan {
    # -Stalled: for the self-test, a scan that never comes back.
    param([scriptblock]$Then, [switch]$Stalled)
    # A demo pretends, so there is nothing to look at.
    if ($script:Demo -and -not $Stalled) { Update-State; & $Then; return }
    $shell = $null
    try {
        $shell = [powershell]::Create()
        [void]$shell.AddScript({
            param($ModulePath, $Stalled)
            if ($Stalled) { Start-Sleep -Seconds 86400 }
            Import-Module $ModulePath -Force
            $state = Get-DebloaterState -Catalog @(Get-DebloaterCatalog)
            $result = @{}
            foreach ($key in @($state.Keys)) { $result[[string]$key] = [string]$state[$key].State }
            $result
        }.ToString()).AddArgument((Join-Path $PSScriptRoot 'Debloater.Engine.psm1')).AddArgument([bool]$Stalled)
        $handle = $shell.BeginInvoke()
    } catch {
        if ($shell) { $shell.Dispose() }
        Update-State
        & $Then
        return
    }
    $timer = New-Object Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(40)
    $script:ScanJob = @{ Shell = $shell; Handle = $handle; Timer = $timer; Then = $Then; Clock = [Diagnostics.Stopwatch]::StartNew() }
    $timer.Add_Tick({
        Invoke-Guarded {
            $job = $script:ScanJob
            if (-not $job) { return }
            if (-not $job.Handle.IsCompleted) {
                if ($job.Clock.Elapsed.TotalSeconds -lt $script:ScanPatience) { return }
                # Which apps are installed is asked of a Windows service, and that one can
                # be too busy to answer: the same thing that holds up the removal of an
                # app. The window does not wait for it for good. It reads everything else
                # itself, which takes a moment, and keeps what it knew about the apps.
                $job.Timer.Stop()
                $script:ScanJob = $null
                try { [void]$job.Shell.BeginStop($null, $null) } catch {}
                Set-State (Get-DebloaterState -Catalog $script:Catalog -Demo:$script:Demo -KnownApps (Get-KnownApps))
                & $job.Then
                return
            }
            $job.Timer.Stop()
            $script:ScanJob = $null
            $result = $null
            $failed = $false
            try { $result = @($job.Shell.EndInvoke($job.Handle))[0] } catch { $failed = $true }
            if ($job.Shell.HadErrors -or $result -isnot [hashtable]) { $failed = $true }
            $job.Shell.Dispose()
            if ($failed) {
                Update-State
            } else {
                $state = @{}
                foreach ($key in @($result.Keys)) { $state[$key] = [pscustomobject]@{ State = [string]$result[$key] } }
                Set-State $state
            }
            & $job.Then
        }
    })
    $timer.Start()
}

# The apps that were on this PC the last time Windows said which are, in the form
# Get-DebloaterState takes them: for when Windows does not answer now. An app that a
# run has just removed is then still listed until the next look, which is the careful
# way to be wrong.
function Get-KnownApps {
    $known = @{}
    if (-not $script:State) { return $known }
    foreach ($item in $script:Catalog) {
        $before = $script:State[$item.Id]
        if (-not $before -or [string]$before.State -ne 'todo') { continue }
        foreach ($name in @($item.Packages)) { $known[([string]$name).ToLowerInvariant()] = $true }
    }
    return $known
}

# Takes over a table of item id -> state as the current picture of the PC.
function Set-State {
    param($State)
    $script:State = $State
    foreach ($item in $script:Catalog) {
        if (-not $script:State.ContainsKey($item.Id)) { $script:State[$item.Id] = [pscustomobject]@{ State = 'absent' } }
    }
    if ($script:Demo) {
        # A demo changes nothing, so it remembers what it pretended to do: a removed
        # app is gone and an applied setting counts as done.
        foreach ($id in @($script:DemoDone.Keys)) {
            $item = $script:ById[$id]
            if (-not $item) { continue }
            $value = 'done'
            if (@($item.Packages).Count -gt 0) { $value = 'absent' }
            $script:State[$id] = [pscustomobject]@{ State = $value }
        }
    }
    # What is ticked is what is wanted and can be done on the PC as it is now.
    Sync-Selection
}

# A text with a number in it. Uses the "<key>.one" wording for exactly one.
function TN {
    param([string]$Key, [int]$Number)
    if ($Number -eq 1) { return (T ($Key + '.one')) }
    return (T $Key $Number)
}

# What earlier runs did on this PC: every item any of them got done ($script:AppliedIds),
# and the most recent run that has not been put back ($script:LastApplied). The first is
# how the overview knows which apps this tool removed, since an app that is gone looks
# the same as one that was never there. A demo keeps its own made-up record instead.
function Update-RunRecord {
    $script:AppliedIds = @{}
    # When each item was last put in place by a run that has not been reverted. An item
    # that is to do again after that was switched back on by Windows or by hand.
    $script:AppliedWhen = @{}
    if ($script:Demo) {
        foreach ($id in @($script:DemoDone.Keys)) { $script:AppliedIds[$id] = $true }
        return
    }
    $script:LastApplied = $null
    # The newest run comes first.
    foreach ($run in @(Get-DebloaterRuns)) {
        if ($run.DryRun -or @($run.Done).Count -eq 0) { continue }
        foreach ($id in @($run.Done)) { $script:AppliedIds[[string]$id] = $true }
        if ($run.Undone) { continue }
        $when = $null
        try { $when = [datetime]::ParseExact($run.Created, 'yyyy-MM-dd HH:mm:ss', [Globalization.CultureInfo]::InvariantCulture) } catch {}
        if ($when) { foreach ($id in @($run.Done)) { if (-not $script:AppliedWhen.ContainsKey([string]$id)) { $script:AppliedWhen[[string]$id] = $when } } }
        if ($script:LastApplied) { continue }
        $script:LastApplied = @{ When = $when; Done = @($run.Done); Dir = $run.Dir; Undoable = ($run.UndoableUser + $run.UndoableAdmin); Session = $false }
    }
}

# True once nothing recommended is left: the overview then shows results, not a to-do list.
function Test-HomeFinished {
    return (@(Get-TodoItems | Where-Object { $_.Recommended }).Count -eq 0)
}

function Get-TodoItems {
    param([string]$PageId)
    return @($script:Catalog | Where-Object {
        $script:State[$_.Id].State -eq 'todo' -and (-not $PageId -or $_.Page -eq $PageId) })
}

function Get-SelectedIds {
    return @($script:Catalog |
        Where-Object { $script:Selected[$_.Id] -and $script:State[$_.Id].State -eq 'todo' } |
        ForEach-Object { $_.Id })
}

# Ticks or unticks items from code and refreshes whatever is on screen.
function Set-ItemsSelected {
    param($Items, [bool]$Value)
    foreach ($item in @($Items)) {
        if ($script:State[$item.Id].State -ne 'todo') { continue }
        if ($Value) { $script:Selected[$item.Id] = $true; $script:Wanted[$item.Id] = $true }
        else { $script:Selected.Remove($item.Id); $script:Wanted.Remove($item.Id) }
        $vm = $script:PageVms[$item.Id]
        if ($vm) { $vm.SetSelectedQuietly($Value) }
    }
    Update-Choice
    $script:ChoiceDirty = $true
    Update-Chrome
    Update-Bars
}

# The starting point: every recommended change ticked, nothing optional.
function Reset-ToRecommended {
    Set-Choice 'recommended'
}

function New-ItemVm {
    param($Item)
    $vm = New-Object Debloater.Ui.ItemVm
    $vm.Id = $Item.Id
    $vm.Title = Get-DebloaterItemTitle $Item
    $vm.Description = Get-DebloaterItemDescription $Item
    $vm.Details = Get-DebloaterItemDetails $Item
    $vm.NeedsAdmin = [bool](Test-DebloaterItemNeedsAdmin $Item)
    $vm.Recommended = [bool]$Item.Recommended
    $vm.AdminText = T 'badge.admin'
    $vm.RecommendedText = T 'badge.recommended'
    $vm.DetailsLabel = T 'item.details'
    $vm.StateText = T 'state.done'
    $vm.Hint = Get-DebloaterItemKey $Item
    # A setting this tool switched off that is to do again: Windows, or somebody, has
    # switched it back on. Apps and pictures are left out: there it is a choice.
    $when = $script:AppliedWhen[$Item.Id]
    $plain = ((@($Item.Packages).Count + @($Item.Actions).Count) -eq 0)
    if ($when -and $plain -and $script:State[$Item.Id].State -eq 'todo') {
        $vm.Flag = T 'flag.backon'
        $vm.FlagTip = T 'flag.backon.tip' ($when.ToString('d MMMM yyyy', (Get-UiCulture)))
    } elseif ($Item.Insider -and $script:InsiderPc) {
        $vm.Flag = T 'flag.insider'
        $vm.FlagTip = T 'flag.insider.tip'
    }
    $vm.IsDone = ($script:State[$Item.Id].State -eq 'done')
    $vm.SetSelectedQuietly([bool]$script:Selected[$Item.Id])
    return $vm
}

# A tile: one row of the catalog, standing for the changes that share it. It is filled
# with them one by one and then finished with Complete-TileVm, which gives it what
# follows from them.
function New-TileVm {
    param([string]$Row, $Group)
    $vm = New-Object Debloater.Ui.ItemVm
    $vm.Id = $Row
    $vm.Title = Get-DebloaterRowTitle $Row
    $vm.Description = Get-DebloaterRowDescription $Row
    $vm.OutText = Get-DebloaterRowOutcome $Row
    $vm.Icon = Get-RowIcon $Row
    $vm.AdminText = T 'badge.admin'
    $vm.RecommendedText = T 'badge.recommended'
    $vm.DoneText = T 'state.done'
    $vm.PartsSomeFormat = T 'tile.some'
    $vm.OpenTip = T 'tile.open'
    $vm.LevelText = $Group.Title
    $vm.Dot2 = $Group.Dot2
    $vm.Dot3 = $Group.Dot3
    return $vm
}

function Complete-TileVm {
    param($Vm)
    $parts = @($Vm.Parts)
    # With nothing left to do in it, the tile shows a green tick instead of a box.
    $Vm.IsDone = ($parts.Count -eq 0)
    $all = $parts + @($Vm.DoneParts)
    $Vm.NeedsAdmin = (@($all | Where-Object { $_.NeedsAdmin }).Count -gt 0)
    $Vm.Recommended = (@($all | Where-Object { -not $_.Recommended }).Count -eq 0)
    # One of its changes is back on: the tile says so without being opened.
    $back = @($parts | Where-Object { $_.Flag -eq (T 'flag.backon') }) | Select-Object -First 1
    if ($back) { $Vm.Flag = $back.Flag; $Vm.FlagTip = $back.FlagTip }
}

# Fills in the line under a group's label from one text. A part between two asterisks
# is the part that stands out.
function Set-GroupNote {
    param($Group, [string]$Key)
    if (-not (Test-DebloaterText $Key)) { return }
    $pieces = @((T $Key) -split '\*', 3)
    $Group.Note = $pieces[0]
    if ($pieces.Count -gt 1) { $Group.NoteStrong = $pieces[1] }
    if ($pieces.Count -gt 2) { $Group.NoteTail = $pieces[2] }
}

# ================================================================ Top bar
#
# There is no sidebar. The rows on the overview lead to the areas, and the top bar
# holds the two pages that are not areas: History and Settings.

# One small object per page, holding its icon and its name for whatever shows them:
# the top bar buttons and the heading of each page.
function Build-Nav {
    $script:NavItems = New-Collection
    $script:NavById = @{}
    foreach ($page in $script:Pages) {
        $entry = New-Object Debloater.Ui.NavVm
        $entry.Id = $page.Id
        Set-AreaIcon $entry $page
        $script:NavItems.Add($entry)
        $script:NavById[$page.Id] = $entry
    }
    $script:Ui.BtnHistory.Content = $script:NavById['history'].PSObject.BaseObject
    $script:Ui.BtnSettings.Content = $script:NavById['settings'].PSObject.BaseObject
    # The Revert button of the finished overview is drawn the same way: a glyph and a word.
    $script:RevertLabel = New-Object Debloater.Ui.NavVm
    $script:RevertLabel.Glyph = Glyph 0xE7A7
    $script:Ui.BtnHomeUndo.Content = $script:RevertLabel.PSObject.BaseObject
    # So are the two actions at the foot of the list of selections.
    $script:PickSaveLabel = New-Object Debloater.Ui.NavVm
    $script:PickSaveLabel.Glyph = Glyph 0xE74E
    $script:Ui.BtnPickSave.Content = $script:PickSaveLabel.PSObject.BaseObject
    $script:PickOpenLabel = New-Object Debloater.Ui.NavVm
    $script:PickOpenLabel.Glyph = Glyph 0xE8E5
    $script:Ui.BtnPickOpen.Content = $script:PickOpenLabel.PSObject.BaseObject
}

# Texts that are not part of a single view: page names, the app's name, the mode tag.
function Update-Chrome {
    $ui = $script:Ui
    foreach ($entry in $script:NavItems) { $entry.Title = T ('nav.' + $entry.Id) }
    if ($script:RevertLabel) { $script:RevertLabel.Title = T 'btn.undo' }
    $ui.BrandName.Text = T 'app.name'
    $tag = ''
    if ($script:Demo) { $tag = T 'app.demo' } elseif ($script:DryRun) { $tag = T 'app.dryrun' }
    if ($tag) {
        $ui.ModeTag.Text = $tag
        $ui.ModeRow.Visibility = 'Visible'
    }
    Update-UpdatePill
}

# Marks the top bar button of the page that is open, if it has one.
function Select-NavEntry {
    param([string]$Id)
    if ($Id -eq 'history') { $script:Ui.BtnHistory.Tag = 'on' } else { $script:Ui.BtnHistory.Tag = '' }
    if ($Id -eq 'settings') { $script:Ui.BtnSettings.Tag = 'on' } else { $script:Ui.BtnSettings.Tag = '' }
}

# The top bar is out of reach while a question is open or a run is going.
function Set-NavEnabled {
    param([bool]$Enabled)
    $script:Ui.BtnHistory.IsEnabled = $Enabled
    $script:Ui.BtnSettings.IsEnabled = $Enabled
    $script:Ui.BtnUpdate.IsEnabled = $Enabled
}

# The text of the button that leads back to the overview.
function Get-BackText { return ([string][char]0x2039 + '  ' + (T 'btn.overview')) }

# ================================================================ Pages

function Show-Page {
    param([string]$Id)
    # Ticks made by hand are written down on the way to the next page, so they are not
    # lost with a window that never gets to close properly.
    if ($script:ChoiceDirty) { Save-UiSettings }
    $script:CurrentPage = $Id
    $script:PageVms = @{}
    Select-NavEntry $Id
    switch ($Id) {
        'home'     { Build-Home; Show-View 'ViewHome'; Start-Cascade $script:Ui.HomeCards 60 45 8 10; Start-HomeCount }
        'history'  { Build-History; Show-View 'ViewHistory'; Start-Cascade $script:Ui.HistoryRuns 70 45 8 }
        'settings' { Build-Settings; Show-View 'ViewSettings' }
        default    {
            $script:Ui.SearchBox.Text = ''
            Build-List
            Show-View 'ViewList'
            $script:Ui.ListScroll.ScrollToTop()
            Start-Cascade $script:Ui.ListGroups 70 60 6
        }
    }
    Update-Chrome
    Update-Bars
}

# The number on the overview's panel counts up from nothing as the page arrives.
function Start-HomeCount {
    $block = $script:Ui.HomeCount
    $number = 0
    if (-not $script:Motion -or $block.Visibility -ne 'Visible') { return }
    if ([int]::TryParse([string]$block.Text, [ref]$number) -and $number -gt 1) {
        [Debloater.Ui.Counter]::Run($block, 0, $number, 620, 120)
        Register-Motion 900
    }
}

# The ring around the app's mark on the loading screen spreads out and fades, again
# and again, until the PC has been looked at.
function Start-LoadingPulse {
    if (-not $script:Motion) { return }
    $halo = $script:Ui.LoadingHalo
    $grow = New-Object Windows.Media.Animation.DoubleAnimation
    $grow.From = 1
    $grow.To = 1.9
    $grow.Duration = New-Object Windows.Duration([TimeSpan]::FromMilliseconds(1300))
    $grow.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
    $grow.EasingFunction = New-Ease 'cubic'
    $fade = $grow.Clone()
    $fade.From = 0.9
    $fade.To = 0
    $halo.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $grow)
    $halo.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $grow)
    $halo.BeginAnimation([Windows.UIElement]::OpacityProperty, $fade)
}

function Stop-LoadingPulse {
    $halo = $script:Ui.LoadingHalo
    $halo.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $null)
    $halo.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $null)
    $halo.BeginAnimation([Windows.UIElement]::OpacityProperty, $null)
}

# An area's picture, and the glyph that stands in for it when the file is missing.
function Set-AreaIcon {
    param($Vm, $Page)
    $Vm.Glyph = Glyph $Page.Glyph
    $Vm.Icon = Get-AreaIcon $Page.Id
}

# How many changes are in place, in one area or in all of them. For apps that is what
# this tool removed, since an app that is gone looks the same as one that was never
# there; for settings it is whatever is switched off, whoever did it.
function Get-AchievedCount {
    param([string]$PageId)
    $count = 0
    foreach ($item in $script:Catalog) {
        if ($PageId -and $item.Page -ne $PageId) { continue }
        $state = $script:State[$item.Id].State
        if ($state -eq 'todo') { continue }
        if (@($item.Packages).Count -gt 0) { if ($script:AppliedIds[$item.Id]) { $count++ } }
        # The Apps row counts apps only, so that it can say "removed".
        elseif ($PageId -eq 'apps') { continue }
        elseif ($state -eq 'done' -or $script:AppliedIds[$item.Id]) { $count++ }
    }
    return $count
}

# The overview's list: a row for each area that says what is in it, with how much of
# it is ticked in a box at the end. Once nothing recommended is left, the rows say what
# has been done instead.
function Build-Home {
    $ui = $script:Ui
    $finished = Test-HomeFinished
    $rows = New-Collection
    foreach ($id in $script:CategoryIds) {
        $todo = @(Get-TodoItems $id)
        $ticked = @($todo | Where-Object { $script:Selected[$_.Id] }).Count
        $recommended = @($todo | Where-Object { $_.Recommended }).Count
        $done = @($script:Catalog | Where-Object { $_.Page -eq $id -and $script:State[$_.Id].State -eq 'done' }).Count

        $row = New-Object Debloater.Ui.AreaVm
        $row.Id = $id
        $row.Title = T ('nav.' + $id)
        Set-AreaIcon $row (Get-Page $id)
        if ($finished) {
            # A result instead of a to-do: what is in place here, and what is still optional.
            $achieved = Get-AchievedCount $id
            if ($todo.Count -eq 0) {
                if ($achieved -eq 0) {
                    $row.Summary = T 'card.none'
                } else {
                    if ($id -eq 'onedrive') { $row.Summary = T 'card.fin.onedrive' }
                    else { $row.Summary = TN ('card.fin.' + $id) $achieved }
                    $row.Chip = T 'state.done'
                    $row.ChipKind = 'done'
                }
            } elseif ($ticked -gt 0) {
                $row.Summary = T 'card.fin.ticked' $ticked, $todo.Count
                $row.Chip = ('{0} / {1}' -f $ticked, $todo.Count)
            } else {
                if ($id -eq 'apps') { $row.Summary = TN 'card.fin.left.apps' $todo.Count }
                else { $row.Summary = TN 'card.fin.left' $todo.Count }
                if ($achieved -eq 0) {
                    $row.Chip = T 'card.fin.untouched'
                    $row.ChipKind = 'quiet'
                } else {
                    if ($id -eq 'apps') { $row.Chip = TN 'card.fin.count.apps' $achieved }
                    else { $row.Chip = TN 'card.fin.count' $achieved }
                    $row.ChipKind = 'done'
                }
            }
        } elseif ($todo.Count -gt 0) {
            $optional = $todo.Count - $recommended
            if ($optional -eq 0) { $row.Summary = T 'card.sub.recommended' $recommended }
            elseif ($recommended -eq 0) { $row.Summary = T 'card.sub.optional' $optional }
            else { $row.Summary = T 'card.sub' $recommended, $optional }
            $row.Chip = ('{0} / {1}' -f $ticked, $todo.Count)
            if ($ticked -eq 0) { $row.ChipKind = 'quiet' }
        } elseif ($done -gt 0) {
            $row.Summary = T 'card.clean'
            $row.Chip = T 'state.done'
            $row.ChipKind = 'done'
        } else {
            $row.Summary = T 'card.none'
        }
        $rows.Add($row)
    }
    $ui.HomeCards.ItemsSource = $rows
    $ui.HomeEyebrow.Text = Format-Caps (T 'home.eyebrow')
    $ui.BtnDebloat.Content = T 'btn.debloat'
    Update-Bars
}

function Build-List {
    $ui = $script:Ui
    $id = $script:CurrentPage
    $page = Get-Page $id
    $ui.ListTitle.Text = T ('nav.' + $id)
    $ui.ListIntro.Text = T ('page.' + $id + '.intro')
    $ui.ListOrb.Content = $script:NavById[$id].PSObject.BaseObject
    $ui.BtnBack.Content = Get-BackText
    $ui.SearchBox.Tag = T 'list.search'
    $ui.BtnSelectAll.Content = T 'list.selectall'
    $ui.BtnSelectNone.Content = T 'list.clear'
    $ui.BtnProof.Content = T 'proof.button'
    $ui.BtnTilesProof.Content = T 'proof.button'
    $ui.BtnDebloatSmall.Content = T 'btn.debloat'

    if ($page.Tiles) { Build-Tiles $page; return }
    $ui.TileArea.Visibility = 'Collapsed'
    $ui.TileGroups.ItemsSource = $null
    $ui.ListTools.Visibility = 'Visible'
    $ui.ListGroups.Visibility = 'Visible'

    $filter = ([string]$ui.SearchBox.Text).Trim()
    $script:PageVms = @{}
    $groups = New-Collection
    $shown = 0
    $pageTodo = 0
    foreach ($groupId in $page.Groups) {
        $items = @($script:Catalog | Where-Object { $_.Page -eq $id -and $_.Group -eq $groupId -and $script:State[$_.Id].State -eq 'todo' })
        $pageTodo += $items.Count
        $group = New-Object Debloater.Ui.GroupVm
        $group.Title = Format-Caps (T ('group.' + $id + '.' + $groupId))
        Set-GroupNote $group ('group.' + $id + '.' + $groupId + '.note')
        foreach ($item in $items) {
            $vm = New-ItemVm $item
            if ($filter -and ($vm.Title + ' ' + $vm.Description).IndexOf($filter, [StringComparison]::CurrentCultureIgnoreCase) -lt 0) { continue }
            $script:PageVms[$item.Id] = $vm
            $group.Items.Add($vm)
        }
        if ($group.Items.Count -eq 0) { continue }
        $group.CountText = [string]$group.Items.Count
        $groups.Add($group)
        $shown += $group.Items.Count
    }
    $ui.ListGroups.ItemsSource = $groups

    $doneItems = New-Collection
    foreach ($item in @($script:Catalog | Where-Object { $_.Page -eq $id -and $script:State[$_.Id].State -eq 'done' })) {
        $vm = New-ItemVm $item
        if ($filter -and $vm.Title.IndexOf($filter, [StringComparison]::CurrentCultureIgnoreCase) -lt 0) { continue }
        $doneItems.Add($vm)
    }
    $ui.DoneItems.ItemsSource = $doneItems
    if ($doneItems.Count -gt 0) {
        $ui.DoneLabel.Text = Format-Caps (T 'list.done' $doneItems.Count)
        $ui.DoneLabel.Visibility = 'Visible'
        $ui.DoneCard.Visibility = 'Visible'
    } else {
        $ui.DoneLabel.Visibility = 'Collapsed'
        $ui.DoneCard.Visibility = 'Collapsed'
    }

    # Empty states: nothing left to do on this page, or nothing matches the search.
    $background = [Windows.Controls.Border]::BackgroundProperty
    $border = [Windows.Controls.Border]::BorderBrushProperty
    $foreground = [Windows.Controls.TextBlock]::ForegroundProperty
    if ($shown -eq 0 -and $filter) {
        $ui.ListEmptyGlyph.Text = Glyph 0xE721
        $ui.ListEmptyBadge.SetResourceReference($background, 'ChipFill')
        $ui.ListEmptyBadge.SetResourceReference($border, 'RuleFill')
        $ui.ListEmptyGlyph.SetResourceReference($foreground, 'Text2')
        $ui.ListEmptyTitle.Text = T 'list.noresults'
        $ui.ListEmptyText.Text = ''
        if ($doneItems.Count -eq 0) { $ui.ListEmpty.Visibility = 'Visible' } else { $ui.ListEmpty.Visibility = 'Collapsed' }
    } elseif ($pageTodo -eq 0) {
        $ui.ListEmptyGlyph.Text = Glyph 0xE73E
        $ui.ListEmptyBadge.SetResourceReference($background, 'SuccessBg')
        $ui.ListEmptyBadge.SetResourceReference($border, 'SuccessLine')
        $ui.ListEmptyGlyph.SetResourceReference($foreground, 'SuccessFg')
        $ui.ListEmptyTitle.Text = T 'list.clean.title'
        $ui.ListEmptyText.Text = T 'page.empty'
        $ui.ListEmpty.Visibility = 'Visible'
    } else {
        $ui.ListEmpty.Visibility = 'Collapsed'
    }
    $ui.BtnSelectAll.IsEnabled = ($pageTodo -gt 0)
    $ui.BtnSelectNone.IsEnabled = ($pageTodo -gt 0)
}

# An area as tiles, level by level: one tile for each row of the catalog that says
# something about this PC. A tile holds the changes of its row that can still be made,
# which its tick stands for, and the ones that are in place already.
function Build-Tiles {
    param($Page)
    $ui = $script:Ui
    $id = $Page.Id
    $ui.ListTools.Visibility = 'Collapsed'
    $ui.ListGroups.ItemsSource = $null
    $ui.ListGroups.Visibility = 'Collapsed'
    $ui.DoneItems.ItemsSource = $null
    $ui.DoneLabel.Visibility = 'Collapsed'
    $ui.DoneCard.Visibility = 'Collapsed'
    $ui.BtnTilesAll.Content = T 'list.selectall'
    $ui.BtnTilesNone.Content = T 'list.clear'

    $script:PageVms = @{}
    $groups = New-Collection
    $pageTodo = 0
    $depth = 0
    foreach ($groupId in $Page.Groups) {
        $depth++
        $items = @($script:Catalog | Where-Object { $_.Page -eq $id -and $_.Group -eq $groupId -and $script:State[$_.Id].State -in 'todo', 'done' })
        if ($items.Count -eq 0) { continue }
        $group = New-Object Debloater.Ui.GroupVm
        $group.Title = Format-Caps (T ('group.' + $id + '.' + $groupId))
        # How deep the level goes: one dot for the first, two for the second, three for the third.
        $group.HasDots = (@($Page.Groups).Count -gt 1)
        $group.Dot2 = ($depth -ge 2)
        $group.Dot3 = ($depth -ge 3)
        Set-GroupNote $group ('group.' + $id + '.' + $groupId + '.note')
        $tiles = @{}
        foreach ($item in $items) {
            $row = [string]$item.Row
            if (-not $tiles.ContainsKey($row)) {
                $tiles[$row] = New-TileVm $row $group
                $group.Items.Add($tiles[$row])
            }
            $vm = New-ItemVm $item
            if ($script:State[$item.Id].State -eq 'todo') {
                $tiles[$row].AddPart($vm)
                $script:PageVms[$item.Id] = $vm
                $pageTodo++
            } else {
                $tiles[$row].DoneParts.Add($vm)
            }
        }
        foreach ($tile in @($tiles.Values)) { Complete-TileVm $tile }
        $group.CountText = [string]$group.Items.Count
        # The note stands beside the tiles when the last row of four has room left.
        $last = $group.Items.Count % 4
        if ($group.HasNote -and $last -gt 0) {
            $group.NoteBeside = $true
            $group.NoteColumn = $last
            $group.NoteSpan = 4 - $last
        }
        $groups.Add($group)
    }
    $ui.TileGroups.ItemsSource = $groups

    if ($groups.Count -gt 0) {
        $ui.TileArea.Visibility = 'Visible'
        $ui.ListEmpty.Visibility = 'Collapsed'
    } else {
        # Nothing on this page says anything about this PC.
        $ui.TileArea.Visibility = 'Collapsed'
        $ui.ListEmptyGlyph.Text = Glyph 0xE73E
        $ui.ListEmptyBadge.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'SuccessBg')
        $ui.ListEmptyBadge.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'SuccessLine')
        $ui.ListEmptyGlyph.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'SuccessFg')
        $ui.ListEmptyTitle.Text = T 'list.clean.title'
        $ui.ListEmptyText.Text = T 'page.empty'
        $ui.ListEmpty.Visibility = 'Visible'
    }
    $ui.BtnTilesAll.IsEnabled = ($pageTodo -gt 0)
    $ui.BtnTilesNone.IsEnabled = ($pageTodo -gt 0)
}

# One tile, opened over the page: what it does, and its changes with a tick each. The
# ticks are the tile's own, so the tile behind the sheet follows them as they change.
function Show-Detail {
    param($Tile)
    if (-not $Tile -or $script:Mode -ne 'browse' -or $script:DetailOpen) { return }
    $script:DetailOpen = $true
    $ui = $script:Ui
    $ui.DetailIcon.Source = $Tile.Icon
    if ($Tile.Icon) { $ui.DetailIcon.Visibility = 'Visible' } else { $ui.DetailIcon.Visibility = 'Collapsed' }
    $ui.DetailTitle.Text = $Tile.Title
    $ui.DetailLevel.Text = $Tile.LevelText
    $fill = [Windows.Shapes.Shape]::FillProperty
    $second = 'Chip2'
    $third = 'Chip2'
    if ($Tile.Dot2) { $second = 'Accent' }
    if ($Tile.Dot3) { $third = 'Accent' }
    $ui.DetailDot2.SetResourceReference($fill, $second)
    $ui.DetailDot3.SetResourceReference($fill, $third)
    $ui.DetailText.Text = [string]$Tile.Description
    if ($Tile.Description) { $ui.DetailText.Visibility = 'Visible' } else { $ui.DetailText.Visibility = 'Collapsed' }

    # What can still be done first, then what is in place already.
    $parts = New-Collection
    foreach ($part in @($Tile.Parts)) { $parts.Add($part) }
    foreach ($part in @($Tile.DoneParts)) { $parts.Add($part) }
    $ui.DetailParts.ItemsSource = $parts

    $ui.DetailRecommendedText.Text = T 'badge.recommended'
    $ui.DetailAdminText.Text = T 'badge.admin'
    if ($Tile.Recommended) { $ui.DetailRecommended.Visibility = 'Visible' } else { $ui.DetailRecommended.Visibility = 'Collapsed' }
    if ($Tile.NeedsAdmin) { $ui.DetailAdmin.Visibility = 'Visible' } else { $ui.DetailAdmin.Visibility = 'Collapsed' }
    $ui.BtnDetailDone.Content = T 'btn.done'

    # It arrives the way the confirmation sheet does.
    $ui.DetailOverlay.IsHitTestVisible = $true
    $ui.DetailOverlay.Visibility = 'Visible'
    Start-Motion $ui.DetailOverlay ([Windows.UIElement]::OpacityProperty) 1 200 -From 0 -Keep
    $scale = $ui.DetailSheet.RenderTransform.Children[0]
    $offset = $ui.DetailSheet.RenderTransform.Children[1]
    Start-Motion $scale ([Windows.Media.ScaleTransform]::ScaleXProperty) 1 320 -From 0.92 -Ease 'back'
    Start-Motion $scale ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 320 -From 0.92 -Ease 'back'
    Start-Motion $offset ([Windows.Media.TranslateTransform]::YProperty) 0 320 -From 18 -Ease 'quint'
    [void]$ui.BtnDetailDone.Focus()
}

function Hide-Detail {
    if (-not $script:DetailOpen) { return }
    $script:DetailOpen = $false
    $overlay = $script:Ui.DetailOverlay
    $overlay.IsHitTestVisible = $false
    Start-Motion $overlay ([Windows.UIElement]::OpacityProperty) 0 160 -Keep -Then {
        if (-not $script:DetailOpen) { $script:Ui.DetailOverlay.Visibility = 'Collapsed' }
    }
}

# ================================================================ Proof
#
# The proof list: what Windows itself says, right now, about every change of an area, or
# of the run that has just finished. It is read afresh each time the list opens and each
# time "Check again" is pressed, and never taken from what the tool did or remembers.

# The proof for a list of items, read here and now, as a table of item id -> lines.
function Read-ProofNow {
    param($Items)
    $proof = @{}
    $read = Get-DebloaterProof $Items
    foreach ($key in @($read.Keys)) { $proof[[string]$key] = @($read[$key].Lines) }
    return $proof
}

# Reads the proof for the given items and hands it to $Then, with the ids it was read
# for. A real PC is read on another thread, since asking Windows which apps are
# installed takes a moment. A demo makes the lines up from what it has pretended.
function Start-ProofScan {
    param([string[]]$Ids, [scriptblock]$Then)
    if ($script:ProofJob) { return }
    $items = @($Ids | ForEach-Object { $script:ById[$_] } | Where-Object { $_ })
    if ($script:Demo) {
        $proof = @{}
        foreach ($item in $items) {
            $pretend = 'todo'
            if ($script:State[$item.Id].State -ne 'todo') { $pretend = 'done' }
            $lines = @(Get-DebloaterItemEvidence $item $null $pretend)
            if ($lines.Count -gt 0) { $proof[$item.Id] = $lines }
        }
        & $Then $proof $Ids
        return
    }
    $shell = $null
    try {
        $shell = [powershell]::Create()
        [void]$shell.AddScript({
            param($ModulePath, $Language, $Ids)
            Import-Module $ModulePath -Force
            Initialize-DebloaterLanguage $Language
            $byId = @{}
            foreach ($item in @(Get-DebloaterCatalog)) { $byId[$item.Id] = $item }
            $proof = Get-DebloaterProof @($Ids | ForEach-Object { $byId[$_] } | Where-Object { $_ })
            $result = @{}
            foreach ($key in @($proof.Keys)) {
                $lines = New-Object System.Collections.ArrayList
                foreach ($line in @($proof[$key].Lines)) {
                    [void]$lines.Add(@{ Text = [string]$line.Text; Detail = [string]$line.Detail; Ok = [bool]$line.Ok })
                }
                $result[[string]$key] = $lines.ToArray()
            }
            $result
        }.ToString()).AddArgument((Join-Path $PSScriptRoot 'Debloater.Engine.psm1')).AddArgument((Get-DebloaterLanguage)).AddArgument([string[]]$Ids)
        $handle = $shell.BeginInvoke()
    } catch {
        if ($shell) { $shell.Dispose() }
        & $Then (Read-ProofNow $items) $Ids
        return
    }
    $timer = New-Object Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(40)
    $script:ProofJob = @{ Shell = $shell; Handle = $handle; Timer = $timer; Then = $Then; Items = $items; Ids = $Ids }
    $timer.Add_Tick({
        Invoke-Guarded {
            $job = $script:ProofJob
            if (-not $job -or -not $job.Handle.IsCompleted) { return }
            $job.Timer.Stop()
            $script:ProofJob = $null
            $result = $null
            $failed = $false
            try { $result = @($job.Shell.EndInvoke($job.Handle))[0] } catch { $failed = $true }
            if ($job.Shell.HadErrors -or $result -isnot [hashtable]) { $failed = $true }
            $job.Shell.Dispose()
            if ($failed) { $result = Read-ProofNow $job.Items }
            & $job.Then $result $job.Ids
        }
    })
    $timer.Start()
}

# The items a proof list is about, in the order of the pages: those of the area that is
# open, or those of the run that has just finished.
function Get-ProofScope {
    param([string]$Kind)
    $scope = @{ Kind = $Kind; Page = ''; Title = ''; Orb = $null; Items = @(); Ids = @() }
    $wanted = @{}
    if ($Kind -eq 'run') {
        foreach ($step in @($script:Steps)) { $wanted[[string]$step.Id] = $true }
        $scope.Title = T 'proof.title.run'
    } else {
        $scope.Page = [string]$script:CurrentPage
        foreach ($item in $script:Catalog) { if ($item.Page -eq $scope.Page) { $wanted[$item.Id] = $true } }
        $scope.Title = T 'proof.title' (T ('nav.' + $scope.Page))
        $scope.Orb = $script:NavById[$scope.Page].PSObject.BaseObject
    }
    $items = @()
    foreach ($pageId in $script:CategoryIds) {
        foreach ($groupId in (Get-Page $pageId).Groups) {
            $items += @($script:Catalog | Where-Object { $_.Page -eq $pageId -and $_.Group -eq $groupId -and $wanted[$_.Id] })
        }
    }
    $scope.Items = $items
    $scope.Ids = [string[]]@($items | ForEach-Object { $_.Id })
    return $scope
}

# The heading a change stands under in the proof list: its tile on a page of tiles, its
# group on a page of rows, and its area in the list of a run.
function Get-ProofHeading {
    param($Scope, $Item)
    if ($Scope.Kind -eq 'run') {
        return @{ Key = 'page:' + $Item.Page; Title = (T ('nav.' + $Item.Page)); Icon = (Get-AreaIcon $Item.Page) }
    }
    if ((Get-Page $Item.Page).Tiles) {
        return @{ Key = 'row:' + $Item.Row; Title = (Get-DebloaterRowTitle $Item.Row); Icon = (Get-RowIcon $Item.Row) }
    }
    return @{ Key = 'group:' + $Item.Group; Title = (T ('group.' + $Item.Page + '.' + $Item.Group)); Icon = $null }
}

# Says in one line how much of the list is in place, the count in bold.
function Set-ProofSummary {
    param([int]$Ok, [int]$Total)
    $text = $script:Ui.ProofSummary
    $text.Inlines.Clear()
    if ($Total -eq 0) { $text.Text = T 'proof.none'; return }
    if ($Ok -eq $Total) { $strong = TN 'proof.summary.all' $Total } else { $strong = T 'proof.summary.some' $Ok, $Total }
    $run = New-Object Windows.Documents.Run($strong)
    $run.FontWeight = [Windows.FontWeights]::SemiBold
    $run.SetResourceReference([Windows.Documents.TextElement]::ForegroundProperty, 'Text')
    $text.Inlines.Add($run)
    $text.Inlines.Add((New-Object Windows.Documents.Run(' ' + (T 'proof.summary.tail'))))
}

# Fills the open list with what has just been read.
function Set-Proof {
    param($Proof, $Ids)
    if (-not $script:ProofOpen) { return }
    $scope = $script:ProofScope
    # Read for another list, one that was closed in the meantime: read for this one.
    if ((@($Ids) -join '|') -ne (@($scope.Ids) -join '|')) { Update-Proof; return }
    $ui = $script:Ui
    $now = Get-Date
    $groups = New-Collection
    $byKey = @{}
    $counts = @{}
    $order = New-Object System.Collections.ArrayList
    $total = 0
    $okTotal = 0
    $text = New-Object System.Collections.ArrayList
    foreach ($item in $scope.Items) {
        if (-not $Proof.ContainsKey($item.Id)) { continue }
        $lines = @($Proof[$item.Id])
        if ($lines.Count -eq 0) { continue }
        $heading = Get-ProofHeading $scope $item
        if (-not $byKey.ContainsKey($heading.Key)) {
            $group = New-Object Debloater.Ui.ProofGroupVm
            $group.Title = $heading.Title
            $group.Icon = $heading.Icon
            $byKey[$heading.Key] = $group
            $counts[$heading.Key] = @{ Ok = 0; Total = 0; Text = (New-Object System.Collections.ArrayList) }
            [void]$order.Add($heading.Key)
            $groups.Add($group)
        }
        $group = $byKey[$heading.Key]
        $count = $counts[$heading.Key]
        $bad = @($lines | Where-Object { -not $_.Ok }).Count
        $line = New-Object Debloater.Ui.ProofLineVm
        $line.Title = Get-DebloaterItemTitle $item
        $line.Ok = ($bad -eq 0)
        if ($lines.Count -eq 1) { $line.Value = [string]$lines[0].Text }
        else { $line.Value = T 'proof.many' ($lines.Count - $bad), $lines.Count }
        $line.Tip = (@($lines | ForEach-Object { [string]$_.Detail }) -join "`n")
        $line.Indent = $group.HasIcon
        $group.Lines.Add($line)
        $count.Total++
        $total++
        if ($line.Ok) { $count.Ok++; $okTotal++ }
        # The same line for the list that is copied: every single thing, with its full name.
        $mark = '[ ]'
        if ($line.Ok) { $mark = '[x]' }
        [void]$count.Text.Add($mark + ' ' + $line.Title)
        foreach ($entry in $lines) { [void]$count.Text.Add('      ' + [string]$entry.Detail) }
    }
    foreach ($key in @($byKey.Keys)) {
        $byKey[$key].CountText = T 'proof.count' $counts[$key].Ok, $counts[$key].Total
        $byKey[$key].AllOk = ($counts[$key].Ok -eq $counts[$key].Total)
    }
    $ui.ProofGroups.ItemsSource = $groups
    $ui.ProofGroups.UpdateLayout()
    $ui.ProofScroll.Height = [Math]::Min([double]$script:ProofListMax, [Math]::Max([double]60, [double]$ui.ProofGroups.ActualHeight))
    Set-ProofSummary $okTotal $total
    $ui.ProofRead.Text = Format-Caps (T 'proof.read' ($now.ToString('HH:mm:ss')))
    $ui.BtnProofCopy.IsEnabled = ($total -gt 0)
    $ui.BtnProofAgain.IsEnabled = $true

    # The same list as plain text, for "Copy as text".
    [void]$text.Add((T 'app.name') + ' ' + (Get-DebloaterVersion))
    [void]$text.Add($scope.Title)
    [void]$text.Add((T 'proof.text.read' ($now.ToString('yyyy-MM-dd')), ($now.ToString('HH:mm:ss'))))
    if ($script:Demo) { [void]$text.Add((T 'proof.text.demo')) }
    if ($total -gt 0) {
        if ($okTotal -eq $total) { [void]$text.Add((TN 'proof.summary.all' $total)) } else { [void]$text.Add((T 'proof.summary.some' $okTotal, $total)) }
    } else {
        [void]$text.Add((T 'proof.none'))
    }
    foreach ($key in $order) {
        [void]$text.Add('')
        [void]$text.Add($byKey[$key].Title + ' (' + $byKey[$key].CountText + ')')
        foreach ($entry in $counts[$key].Text) { [void]$text.Add([string]$entry) }
    }
    $script:ProofText = ($text.ToArray() -join "`r`n")
    $script:ProofCounts = @{ Ok = $okTotal; Total = $total }
    Sync-ProofState $Proof
}

# The list is read afresh; the page behind it is not. Where the two disagree the PC has
# changed since the page was built, so the whole picture of the PC is taken again.
function Sync-ProofState {
    param($Proof)
    if ($script:Demo -or $script:ScanJob) { return }
    $stale = $false
    foreach ($id in @($Proof.Keys)) {
        $ok = (@($Proof[$id] | Where-Object { -not $_.Ok }).Count -eq 0)
        if ($ok -eq ($script:State[$id].State -eq 'todo')) { $stale = $true; break }
    }
    if (-not $stale) { return }
    Start-StateScan {
        if ($script:Mode -eq 'browse' -and $script:CategoryIds -contains $script:CurrentPage) { Build-List; Update-Bars }
        elseif ($script:Mode -eq 'result') { Show-RunCheck }
    }
}

# Reads Windows again for the list that is open.
function Update-Proof {
    if (-not $script:ProofOpen -or $script:ProofJob) { return }
    $ui = $script:Ui
    $ui.ProofRead.Text = Format-Caps (T 'proof.reading')
    $ui.BtnProofCopy.IsEnabled = $false
    $ui.BtnProofAgain.IsEnabled = $false
    Start-ProofScan $script:ProofScope.Ids { param($proof, $ids) Set-Proof $proof $ids }
}

# Opens the proof list: 'page' for the area that is open, 'run' for the run just finished.
function Show-Proof {
    param([string]$Kind)
    if ($script:ProofOpen -or $script:DetailOpen -or $script:PickOpen) { return }
    if ($Kind -eq 'run') { if ($script:Mode -ne 'result') { return } }
    elseif ($script:Mode -ne 'browse' -or $script:CategoryIds -notcontains $script:CurrentPage) { return }
    $script:ProofOpen = $true
    $script:ProofScope = Get-ProofScope $Kind
    $script:ProofText = ''
    $script:ProofCounts = $null
    $ui = $script:Ui
    $ui.ProofTitle.Text = $script:ProofScope.Title
    if ($script:ProofScope.Orb) {
        $ui.ProofOrb.Content = $script:ProofScope.Orb
        $ui.ProofOrbBox.Visibility = 'Visible'
    } else {
        $ui.ProofOrbBox.Visibility = 'Collapsed'
    }
    $ui.ProofGroups.ItemsSource = $null
    $ui.ProofSummary.Inlines.Clear()
    $ui.ProofSummary.Text = T 'proof.summary.tail'
    $ui.BtnProofCopy.Content = T 'proof.copy'
    $ui.BtnProofAgain.Content = T 'proof.again'
    $ui.BtnProofDone.Content = T 'btn.done'
    $ui.ProofScroll.ScrollToTop()
    # The list is as tall as what it will hold, up to a point, so that a short one does
    # not sit in an empty box and the sheet does not jump when Windows has been read.
    $headings = @{}
    foreach ($item in $script:ProofScope.Items) { $headings[(Get-ProofHeading $script:ProofScope $item).Key] = $true }
    $ui.ProofScroll.Height = [Math]::Min([double]$script:ProofListMax, [Math]::Max([double]60, [double](27 * @($script:ProofScope.Items).Count + 44 * $headings.Count)))

    # It arrives the way the other sheets do.
    $ui.ProofOverlay.IsHitTestVisible = $true
    $ui.ProofOverlay.Visibility = 'Visible'
    Update-Proof
    Start-Motion $ui.ProofOverlay ([Windows.UIElement]::OpacityProperty) 1 200 -From 0 -Keep
    $scale = $ui.ProofSheet.RenderTransform.Children[0]
    $offset = $ui.ProofSheet.RenderTransform.Children[1]
    Start-Motion $scale ([Windows.Media.ScaleTransform]::ScaleXProperty) 1 320 -From 0.92 -Ease 'back'
    Start-Motion $scale ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 320 -From 0.92 -Ease 'back'
    Start-Motion $offset ([Windows.Media.TranslateTransform]::YProperty) 0 320 -From 18 -Ease 'quint'
    [void]$ui.BtnProofDone.Focus()
}

function Hide-Proof {
    if (-not $script:ProofOpen) { return }
    $script:ProofOpen = $false
    $script:ProofText = ''
    $overlay = $script:Ui.ProofOverlay
    $overlay.IsHitTestVisible = $false
    Start-Motion $overlay ([Windows.UIElement]::OpacityProperty) 0 160 -Keep -Then {
        if (-not $script:ProofOpen) {
            $script:Ui.ProofOverlay.Visibility = 'Collapsed'
            $script:Ui.ProofGroups.ItemsSource = $null
        }
    }
    if ($script:Mode -eq 'result') { [void]$script:Ui.BtnProgressDone.Focus() }
}

# Puts the list on the clipboard as plain text, to keep or to send to someone.
function Copy-Proof {
    if (-not $script:ProofOpen -or -not $script:ProofText) { return }
    $done = $false
    if ($script:SelfTestDir) {
        # A self-test leaves the clipboard of the person at the PC alone, and puts the
        # text beside its pictures instead.
        $script:ProofCopied = $script:ProofText
        try { [IO.File]::WriteAllText((Join-Path $script:SelfTestDir 'proof.txt'), $script:ProofText, (New-Object System.Text.UTF8Encoding($false))) } catch {}
        $done = $true
    } else {
        # The clipboard can be held by another program for a moment.
        for ($try = 0; $try -lt 3 -and -not $done; $try++) {
            try { [Windows.Clipboard]::SetDataObject($script:ProofText, $true); $done = $true } catch { Start-Sleep -Milliseconds 60 }
        }
    }
    if (-not $done) { return }
    # The button says so for a moment, then is itself again.
    $script:Ui.BtnProofCopy.Content = T 'proof.copied'
    if ($script:ProofCopyTimer) { $script:ProofCopyTimer.Stop() }
    $timer = New-Object Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(1600)
    $script:ProofCopyTimer = $timer
    $timer.Add_Tick({
        param($s, $e)
        Invoke-Guarded {
            $s.Stop()
            $script:Ui.BtnProofCopy.Content = T 'proof.copy'
        }
    })
    $timer.Start()
}

# After a run that changed something, the fresh picture of the PC is held against what
# the run set out to do, and the finished screen says what came of it.
function Show-RunCheck {
    $ui = $script:Ui
    $run = $script:Run
    $ui.ProgressCheck.Visibility = 'Collapsed'
    if (-not $run -or $run.Undo -or ($script:DryRun -and -not $script:Demo)) { return }
    $steps = @($script:Steps | Where-Object { $script:ById[[string]$_.Id] })
    $total = $steps.Count
    if ($total -eq 0) { return }
    $inPlace = @($steps | Where-Object { $script:State[[string]$_.Id].State -ne 'todo' }).Count
    $kind = 'Success'
    if ($inPlace -eq $total) { $words = TN 'check.all' $total }
    else { $words = T 'check.some' $inPlace, $total; $kind = 'Caution' }
    $ui.ProgressCheck.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, $kind + 'Bg')
    $ui.ProgressCheck.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, $kind + 'Line')
    $ui.ProgressCheckGlyph.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, $kind + 'Fg')
    $text = $ui.ProgressCheckText
    $text.Inlines.Clear()
    $strong = New-Object Windows.Documents.Run((T 'check.strong'))
    $strong.FontWeight = [Windows.FontWeights]::SemiBold
    $strong.SetResourceReference([Windows.Documents.TextElement]::ForegroundProperty, 'Text')
    $text.Inlines.Add($strong)
    $text.Inlines.Add((New-Object Windows.Documents.Run(' ' + $words)))
    $ui.BtnCheckProof.Content = (T 'check.show') + '  ' + [string][char]0x203A
    $script:RunCheck = @{ InPlace = $inPlace; Total = $total }
    $ui.ProgressCheck.Visibility = 'Visible'
}

function Get-UiCulture {
    try { return [Globalization.CultureInfo]::GetCultureInfo((Get-DebloaterLanguage)) } catch {}
    return [Globalization.CultureInfo]::InvariantCulture
}

# The heading of a finished overview: when the last run was and what it did. Says
# whether that run has settings that can still be put back.
function Update-HomeBanner {
    $ui = $script:Ui
    $last = $script:LastApplied
    if (-not $last) {
        $ui.HomeBannerTitle.Text = T 'home.title.clean'
        $ui.HomeBannerSub.Text = T 'home.done.sub.none'
        return $false
    }
    if (-not $last.When) { $ui.HomeBannerTitle.Text = T 'home.title.clean' }
    elseif ($last.When.Date -eq (Get-Date).Date) { $ui.HomeBannerTitle.Text = T 'home.done.today' ($last.When.ToString('HH:mm')) }
    else { $ui.HomeBannerTitle.Text = T 'home.done.on' ($last.When.ToString('d MMMM yyyy', (Get-UiCulture))) }
    $text = TN 'home.done.sub' @($last.Done).Count
    if ($last.Session) { $text += ' ' + (T 'home.done.restart') }
    $ui.HomeBannerSub.Text = $text
    # A dry run changed nothing, so it has nothing to put back. A demo pretends.
    return ($last.Undoable -gt 0 -and ($script:Demo -or -not $script:DryRun))
}

# The texts around the Debloat button, on the overview and on area pages.
function Update-Bars {
    $ui = $script:Ui
    if ($script:Mode -notin 'browse', 'confirm') { return }
    $todo = @(Get-TodoItems)
    $selected = @($todo | Where-Object { $script:Selected[$_.Id] })
    $count = $selected.Count
    $areas = @($selected | ForEach-Object { $_.Page } | Sort-Object -Unique).Count
    $recommended = @($todo | Where-Object { $_.Recommended })
    $optional = @($todo | Where-Object { -not $_.Recommended })

    if ($script:CurrentPage -eq 'home') {
        # Nothing recommended left: the heading says what was done instead of what to do.
        $finished = ($recommended.Count -eq 0)
        $undoable = $false
        if ($finished) {
            $undoable = [bool](Update-HomeBanner)
            $ui.HomeHead.Visibility = 'Collapsed'
            $ui.HomeBanner.Visibility = 'Visible'
        } else {
            $ui.HomeBanner.Visibility = 'Collapsed'
            $ui.HomeHead.Visibility = 'Visible'
            if ($todo.Count -eq 1) { $ui.HomeTitle.Text = T 'home.title.one' }
            else { $ui.HomeTitle.Text = T 'home.title.todo' $todo.Count }

            $onlyRecommended = ($count -eq $recommended.Count) -and (@($selected | Where-Object { -not $_.Recommended }).Count -eq 0)
            if ($count -eq 0) { $ui.HomeSub.Text = T 'home.sub.none' }
            elseif ($onlyRecommended) { $ui.HomeSub.Text = T 'home.sub.ticked' $count }
            else { $ui.HomeSub.Text = T 'home.sub.custom' $count }
        }

        # The panel: how much is ticked and the button that applies it. With nothing
        # recommended left and nothing ticked it rests: the number is what is in place,
        # and a tick stands where the button was.
        $resting = ($finished -and $count -eq 0)
        if ($resting) {
            $inPlace = Get-AchievedCount ''
            $ui.HomePanelLabel.Text = Format-Caps (T 'home.panel.done')
            if ($inPlace -gt 0) {
                $ui.HomeCount.Text = [string]$inPlace
                $ui.HomeCount.Visibility = 'Visible'
                # The number stands above these words, so they do not repeat it.
                if ($inPlace -eq 1) { $ui.HomeReady.Text = T 'home.inplace.one' } else { $ui.HomeReady.Text = T 'home.inplace' }
            } else {
                $ui.HomeCount.Visibility = 'Collapsed'
                $ui.HomeReady.Text = T 'home.done.sub.none'
            }
            if ($optional.Count -gt 0) { $ui.HomeReadySub.Text = TN 'home.done.ready.sub' $optional.Count }
            else { $ui.HomeReadySub.Text = T 'home.sub.clean' }
            $ui.BtnDebloat.Visibility = 'Collapsed'
            $ui.HomeMedal.Visibility = 'Visible'
            $script:HomeCountShown = -1
        } else {
            if ($count -eq 0) {
                $ui.HomePanelLabel.Text = Format-Caps (T 'home.panel.none')
                $ui.HomeReady.Text = T 'home.ready.none'
                $ui.HomeReadySub.Text = T 'home.ready.sub.none'
            } else {
                $ui.HomePanelLabel.Text = Format-Caps (T 'home.panel.ready')
                if ($count -eq 1) { $ui.HomeReady.Text = T 'home.ready.one' }
                elseif ($areas -eq 1) { $ui.HomeReady.Text = T 'home.ready.area' }
                else { $ui.HomeReady.Text = T 'home.ready' $areas }
                $ui.HomeReadySub.Text = T 'home.note'
            }
            $ui.HomeMedal.Visibility = 'Collapsed'
            $ui.HomeCount.Visibility = 'Visible'
            $ui.BtnDebloat.Visibility = 'Visible'
            if ($script:HomeCountShown -ne $count) {
                $ui.HomeCount.Text = [string]$count
                # A nudge when the number changes under the eyes, not when the page arrives.
                if ($script:HomeCountShown -ge 0 -and $script:CurrentView -eq 'ViewHome') { Start-Bump $ui.HomeCount 1.1 }
                $script:HomeCountShown = $count
            }
        }
        $ui.BtnDebloat.IsEnabled = ($count -gt 0)
        if ($resting -and $undoable) { $ui.BtnHomeUndo.Visibility = 'Visible' } else { $ui.BtnHomeUndo.Visibility = 'Collapsed' }

        # The selection in use, for as long as there is anything to choose between.
        if ($todo.Count -gt 0) {
            $ui.SelectionLabel.Text = T 'select.label'
            $ui.BtnSelection.Content = Get-ChoiceTitle
            $ui.SelectionRow.Visibility = 'Visible'
        } else {
            $ui.SelectionRow.Visibility = 'Collapsed'
        }
    } elseif ($script:CategoryIds -contains $script:CurrentPage) {
        $onPage = @($selected | Where-Object { $_.Page -eq $script:CurrentPage }).Count
        if ($count -eq 0) { $ui.BarTitle.Text = T 'home.ready.none' }
        elseif ($count -eq 1) { $ui.BarTitle.Text = T 'bar.selected.one' }
        else { $ui.BarTitle.Text = T 'bar.selected' $count }
        $ui.BarSub.Text = T 'bar.page' $onPage
        $ui.BtnDebloatSmall.IsEnabled = ($count -gt 0)
    }
}

# ================================================================ Confirmation

function Show-Confirm {
    $selected = @(Get-SelectedIds | ForEach-Object { $script:ById[$_] })
    if ($selected.Count -eq 0) { return }
    $script:Mode = 'confirm'
    $script:ConfirmAction = @{ Kind = 'apply'; Dir = '' }
    Reset-ConfirmSheet
    Set-NavEnabled $false
    $ui = $script:Ui

    $rows = New-Collection
    $anyAdmin = $false
    foreach ($id in $script:CategoryIds) {
        $items = @($selected | Where-Object { $_.Page -eq $id })
        if ($items.Count -eq 0) { continue }
        $page = Get-Page $id
        $admin = (@($items | Where-Object { Test-DebloaterItemNeedsAdmin $_ }).Count -gt 0)
        if ($admin) { $anyAdmin = $true }
        $entries = @()
        if ($id -eq 'apps') {
            $apps = @($items | Where-Object { @($_.Packages).Count -gt 0 }).Count
            if ($apps -eq 1) { $entries += ,@((T 'confirm.row.apps.one'), (T 'confirm.note.store')) }
            elseif ($apps -gt 1) { $entries += ,@((T 'confirm.row.apps' $apps), (T 'confirm.note.store')) }
            if (@($items | Where-Object { @($_.Packages).Count -eq 0 }).Count -gt 0) { $entries += ,@((T 'confirm.row.gamebar'), '') }
        } elseif ($id -eq 'onedrive') {
            $entries += ,@((T 'confirm.row.onedrive'), '')
        } else {
            $note = ''
            if ($admin) { $note = T 'badge.admin' }
            if ($items.Count -eq 1) { $entries += ,@((T ('confirm.row.' + $id + '.one')), $note) }
            else { $entries += ,@((T ('confirm.row.' + $id) $items.Count), $note) }
        }
        foreach ($entry in $entries) {
            $row = New-Object Debloater.Ui.SummaryVm
            Set-AreaIcon $row $page
            $row.Text = $entry[0]
            $row.Note = $entry[1]
            $rows.Add($row)
        }
    }
    $ui.ConfirmRows.ItemsSource = $rows

    $areas = @($selected | ForEach-Object { $_.Page } | Sort-Object -Unique).Count
    $ui.ConfirmTitle.Text = T 'confirm.title'
    if ($selected.Count -eq 1) { $ui.ConfirmSub.Text = T 'confirm.sub.one' }
    elseif ($areas -eq 1) { $ui.ConfirmSub.Text = T 'confirm.sub.area' $selected.Count }
    else { $ui.ConfirmSub.Text = T 'confirm.sub' $selected.Count, $areas }

    $fine = @()
    if ($script:DryRun) { $fine += T 'confirm.fine.dryrun' }
    $fine += T 'confirm.fine.backup'
    if ($anyAdmin) { $fine += T 'confirm.fine.admin' }
    if (@($selected | Where-Object { $_.Id -eq 'onedrive.remove' }).Count -gt 0) { $fine += T 'confirm.fine.onedrive' }
    # The one change Revert cannot fully put back: Windows deletes what Recall had saved.
    if (@($selected | Where-Object { $_.Id -eq 'privacy.recall' }).Count -gt 0) { $fine += T 'confirm.fine.recall' }
    $ui.ConfirmFine.Text = $fine -join ' '

    $ui.BtnConfirmCancel.Content = T 'btn.cancel'
    $ui.BtnConfirmGo.Content = T 'btn.debloat.now'
    Open-ConfirmSheet
}

# The sheet arrives with a small bounce over a dimmed window.
function Open-ConfirmSheet {
    $ui = $script:Ui
    $ui.ConfirmOverlay.IsHitTestVisible = $true
    $ui.ConfirmOverlay.Visibility = 'Visible'
    Start-Motion $ui.ConfirmOverlay ([Windows.UIElement]::OpacityProperty) 1 200 -From 0 -Keep
    $scale = $ui.ConfirmSheet.RenderTransform.Children[0]
    $offset = $ui.ConfirmSheet.RenderTransform.Children[1]
    Start-Motion $scale ([Windows.Media.ScaleTransform]::ScaleXProperty) 1 320 -From 0.92 -Ease 'back'
    Start-Motion $scale ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 320 -From 0.92 -Ease 'back'
    Start-Motion $offset ([Windows.Media.TranslateTransform]::YProperty) 0 320 -From 18 -Ease 'quint'
    [void]$ui.BtnConfirmGo.Focus()
}

# The same sheet, asking before a run is reverted, and saying what comes back: its
# settings, the apps it removed, OneDrive. An empty $RunDir means the pretended changes
# of a demo.
function Show-UndoConfirm {
    param([string]$RunDir)
    $counts = @{ settings = 0; apps = 0; onedrive = 0 }
    if ($RunDir) {
        foreach ($scope in 'User', 'Admin') {
            foreach ($entry in @(Get-DebloaterJournal $RunDir $scope)) {
                $group = Get-DebloaterEntryGroup $entry
                if ($group) { $counts[$group]++ }
            }
        }
    } else {
        foreach ($id in @(Get-DemoUndoIds)) {
            $item = $script:ById[$id]
            if (@($item.Actions) -contains 'RemoveOneDrive') { $counts.onedrive++ }
            elseif (@($item.Packages).Count -gt 0) { $counts.apps++ }
            else { $counts.settings++ }
        }
    }
    if (($counts.settings + $counts.apps + $counts.onedrive) -eq 0) { return }
    $script:Mode = 'confirm'
    $script:ConfirmAction = @{ Kind = 'undo'; Dir = $RunDir }
    Reset-ConfirmSheet
    Set-NavEnabled $false
    $ui = $script:Ui

    $rows = New-Collection
    $lines = @()
    if ($counts.settings -gt 0) { $lines += , @((TN 'confirm.undo.row' $counts.settings), (T 'confirm.undo.row.note'), 'history') }
    if ($counts.apps -gt 0) { $lines += , @((TN 'confirm.undo.apps' $counts.apps), (T 'confirm.undo.apps.note'), 'apps') }
    if ($counts.onedrive -gt 0) { $lines += , @((T 'confirm.undo.onedrive'), (T 'confirm.undo.onedrive.note'), 'onedrive') }
    foreach ($entry in $lines) {
        $row = New-Object Debloater.Ui.SummaryVm
        Set-AreaIcon $row (Get-Page $entry[2])
        $row.Text = $entry[0]
        $row.Note = $entry[1]
        $rows.Add($row)
    }
    $ui.ConfirmRows.ItemsSource = $rows
    $ui.ConfirmTitle.Text = T 'confirm.undo.title'
    $ui.ConfirmSub.Text = T 'confirm.undo.sub'
    $ui.ConfirmFine.Text = T 'confirm.undo.fine'
    $ui.BtnConfirmCancel.Content = T 'btn.cancel'
    $ui.BtnConfirmGo.Content = T 'btn.undo.now'
    Open-ConfirmSheet
}

# The sheet fades away. What it covered can be used at once; only the picture lingers.
function Hide-Confirm {
    # Not in the middle of a download: the installer is about to take over.
    if ($script:ConfirmAction -and $script:ConfirmAction.Kind -eq 'update-working') { return }
    $script:Mode = 'browse'
    Set-NavEnabled $true
    $overlay = $script:Ui.ConfirmOverlay
    $overlay.IsHitTestVisible = $false
    Start-Motion $overlay ([Windows.UIElement]::OpacityProperty) 0 160 -Keep -Then {
        if ($script:Mode -ne 'confirm') { $script:Ui.ConfirmOverlay.Visibility = 'Collapsed' }
    }
}

# The confirming button of the sheet, for whichever question it asked.
function Invoke-ConfirmGo {
    $action = $script:ConfirmAction
    if ($action -and $action.Kind -like 'update*') {
        if ($action.Kind -eq 'update') { Start-UpdateInstall }
        return
    }
    if ($action -and $action.Kind -like 'select-*') { Invoke-SelectionGo; return }
    Hide-Confirm
    if ($action -and $action.Kind -eq 'undo') {
        if ($action.Dir) { Start-UndoRun ([string]$action.Dir) } else { Start-DemoUndo }
    } else {
        Start-Apply
    }
}

function Exit-ToBrowse {
    $script:Mode = 'browse'
    Set-NavEnabled $true
    Show-Page 'home'
}

# ================================================================ Apply and undo runs

function Get-RunItemTitle {
    param([string]$Id)
    $item = $script:ById[$Id]
    if ($item) { return (Get-DebloaterItemTitle $item) }
    return $Id
}

function Get-Step {
    param([string]$Id)
    if (-not $script:StepById.ContainsKey($Id)) {
        $step = New-Object Debloater.Ui.StepVm
        $step.Id = $Id
        $step.Title = Get-RunItemTitle $Id
        $step.Status = 'pending'
        $step.StatusText = T 'status.pending'
        $script:StepById[$Id] = $step
        $script:Steps.Add($step)
    }
    return $script:StepById[$Id]
}

function Set-StepStatus {
    param([string]$Id, [string]$Status, [string]$Message)
    $step = Get-Step $Id
    # A failure reported by one worker is not hidden by the other worker succeeding.
    if (-not ($step.Status -eq 'failed' -and $Status -in 'ok', 'running')) {
        $step.Status = $Status
        $step.StatusText = T ('status.' + $Status)
    }
    if ($Message) {
        $parts = @()
        if ($step.Message) { $parts = @($step.Message -split '; ') }
        if ($parts -notcontains $Message) { $step.Message = (@($parts) + $Message) -join '; ' }
    }
}

# Moves the overall bar smoothly. -Now sets it without the glide.
function Set-ProgressValue {
    param([double]$Value, [switch]$Now)
    $bar = $script:Ui.ProgressBar
    $property = [Windows.Controls.Primitives.RangeBase]::ValueProperty
    if ($Now) {
        $bar.BeginAnimation($property, $null)
        $bar.Value = $Value
        $script:BarTarget = $Value
        return
    }
    if ($script:BarTarget -eq $Value) { return }
    $script:BarTarget = $Value
    $animation = New-Object Windows.Media.Animation.DoubleAnimation
    $animation.To = $Value
    $animation.Duration = New-Object Windows.Duration([TimeSpan]::FromMilliseconds(280))
    $bar.BeginAnimation($property, $animation)
}

function Update-RunCounter {
    $run = $script:Run
    $script:Ui.ProgressCount.Text = T 'progress.count' $run.Finished, $run.Total
    # Doubles on purpose: with whole numbers PowerShell picks the integer Min and rounds
    # the fraction to 0 or 1.
    Set-ProgressValue ([Math]::Min([double]1, [double]$run.Finished / [double]$run.Total))
}

# One lane for each area that has something in this run, in the order of the overview's rows.
function Build-Lanes {
    param([string[]]$Ids)
    $script:Lanes = New-Collection
    $script:LaneByItem = @{}
    $script:LaneProblems = @{}
    foreach ($pageId in $script:CategoryIds) {
        $items = @($Ids | Where-Object { $script:ById[$_] -and $script:ById[$_].Page -eq $pageId })
        if ($items.Count -eq 0) { continue }
        $lane = New-Object Debloater.Ui.LaneVm
        $lane.Id = $pageId
        $lane.Title = T ('nav.' + $pageId)
        Set-AreaIcon $lane (Get-Page $pageId)
        $lane.Total = $items.Count
        $lane.TotalText = T 'lane.total' $items.Count
        $lane.Status = T 'status.pending'
        $script:Lanes.Add($lane)
        foreach ($id in $items) { $script:LaneByItem[$id] = $lane }
    }
    # Never fewer than four columns, so one or two lanes keep the shape of a card.
    $script:Ui.ProgressLanes.Tag = [Math]::Max(4, $script:Lanes.Count)
    $script:Ui.ProgressLanes.ItemsSource = $script:Lanes
}

function Show-ProgressView {
    $script:Mode = 'progress'
    Set-NavEnabled $false
    $ui = $script:Ui
    $ui.ProgressBar.SetResourceReference([Windows.Controls.Control]::ForegroundProperty, 'Accent')
    if ($script:Run.Undo) { $ui.ProgressEyebrow.Text = Format-Caps (T 'undo.title') }
    else { $ui.ProgressEyebrow.Text = Format-Caps (T 'progress.eyebrow') }
    $ui.ProgressTitle.Text = T 'progress.starting'
    if ($script:DryRun) { $ui.ProgressIntro.Text = T 'progress.intro.dryrun' } else { $ui.ProgressIntro.Text = T 'progress.intro' }
    $ui.ProgressIntro.Visibility = 'Visible'
    $ui.ProgressNote.Visibility = 'Collapsed'
    $ui.ProgressButtons.Visibility = 'Collapsed'
    $ui.ProgressCheck.Visibility = 'Collapsed'
    $script:RunCheck = $null
    Set-ProgressValue 0 -Now
    $script:Feed = New-Collection
    $ui.ProgressFeed.ItemsSource = $script:Feed
    Show-View 'ViewProgress'

    # The parts of each lane that are moved from here: its bar and its count.
    $ui.ProgressLanes.UpdateLayout()
    $script:LaneParts = @{}
    for ($i = 0; $i -lt $script:Lanes.Count; $i++) {
        $container = $ui.ProgressLanes.ItemContainerGenerator.ContainerFromIndex($i)
        if (-not $container -or -not $container.ContentTemplate) { continue }
        $script:LaneParts[$script:Lanes[$i].Id] = @{
            Bar   = $container.ContentTemplate.FindName('LaneBar', $container)
            Count = $container.ContentTemplate.FindName('LaneCount', $container)
        }
    }
    Start-Cascade $ui.ProgressLanes 90 80 8 22
}

# Adds a line to the list of what has just been done. The newest is on top and
# bright; the ones below it fade, and the last drops off.
function Add-FeedLine {
    param([string]$Id, [string]$Kind)
    $line = New-Object Debloater.Ui.FeedVm
    $line.Title = Get-RunItemTitle $Id
    $line.Kind = $Kind
    $item = $script:ById[$Id]
    if ($item) { $line.Area = T ('nav.' + $item.Page) }
    $script:Feed.Insert(0, $line)
    while ($script:Feed.Count -gt 5) { $script:Feed.RemoveAt($script:Feed.Count - 1) }
    $strengths = @(1, 0.6, 0.36, 0.18, 0.07)
    for ($i = 0; $i -lt $script:Feed.Count; $i++) { $script:Feed[$i].Strength = $strengths[$i] }
    # The whole list starts one line higher and settles: the new line slides in from
    # above while the others move down to make room.
    Start-Motion $script:Ui.ProgressFeed.RenderTransform ([Windows.Media.TranslateTransform]::YProperty) 0 260 -From -30 -Ease 'quint'
}

# Each start function hands Start-Run a table of how many reports to expect per item
# from each worker: an item counts as finished when all of them have come in.
function Start-Apply {
    $ids = @(Get-SelectedIds)
    if ($ids.Count -eq 0) { return }
    $runDir = New-DebloaterRunFolder
    $plan = [pscustomobject]@{
        runId   = (Split-Path -Leaf $runDir)
        created = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
        version = (Get-DebloaterVersion)
        userSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        dryRun  = [bool]$script:DryRun
        lang    = (Get-DebloaterLanguage)
        steps   = $ids
    }
    $planPath = Join-Path $runDir 'plan.json'
    Write-DebloaterJson $plan $planPath

    $parts = @{ Admin = @{}; User = @{} }
    foreach ($scope in 'Admin', 'User') {
        foreach ($id in $ids) { if (Test-DebloaterItemHasScope $script:ById[$id] $scope) { $parts[$scope][$id] = 1 } }
    }
    Start-Run -RunDir $runDir -PlanPath $planPath -Ids $ids -Parts $parts -Undo $false
}

function Start-UndoRun {
    param([string]$RunDir)
    $planPath = Join-Path $RunDir 'plan.json'
    if (-not (Test-Path -LiteralPath $planPath)) { return }
    $parts = @{ Admin = @{}; User = @{} }
    $ids = @()
    foreach ($scope in 'Admin', 'User') {
        foreach ($entry in @(Get-DebloaterJournal $RunDir $scope)) {
            if (-not (Test-DebloaterEntryUndoable $entry)) { continue }
            $id = [string]$entry.Item
            $parts[$scope][$id] = 1 + [int]$parts[$scope][$id]
            if ($ids -notcontains $id) { $ids += $id }
        }
    }
    if ($ids.Count -eq 0) { return }
    Start-Run -RunDir $RunDir -PlanPath $planPath -Ids $ids -Parts $parts -Undo $true
}

# What a demo could revert: everything it pretended to do, as a real run can be.
function Get-DemoUndoIds {
    return @($script:Catalog | Where-Object { $script:DemoDone[$_.Id] } | ForEach-Object { $_.Id })
}

# A demo has no journal to undo, so the same screen is played from made-up reports.
function Start-DemoUndo {
    $ids = @(Get-DemoUndoIds)
    if ($ids.Count -eq 0) { return }
    $parts = @{ Admin = @{}; User = @{} }
    $reports = @()
    foreach ($id in $ids) {
        $parts.User[$id] = 1
        $reports += @{ Id = $id; Status = 'start'; Message = '' }
        $reports += @{ Id = $id; Status = 'ok'; Message = (T 'msg.undo.would') }
    }
    Start-Run -RunDir '' -PlanPath '' -Ids $ids -Parts $parts -Undo $true -Reports $reports
}

function Start-Run {
    param([string]$RunDir, [string]$PlanPath, [string[]]$Ids, [hashtable]$Parts, [bool]$Undo, [object[]]$Reports)
    $script:LastRunDir = $RunDir
    $remaining = @{}
    $phases = @()
    foreach ($scope in 'Admin', 'User') {
        foreach ($id in @($Parts[$scope].Keys)) { $remaining[$id] = [int]$remaining[$id] + [int]$Parts[$scope][$id] }
        # Made-up reports need no worker.
        if ($Parts[$scope].Count -gt 0 -and -not $Reports) { $phases += $scope }
    }
    $script:Run = @{
        Dir        = $RunDir
        PlanPath   = $PlanPath
        Phases     = $phases
        Parts      = $Parts
        Remaining  = $remaining
        Total      = [Math]::Max(1, $remaining.Count)
        Finished   = 0
        Undo       = $Undo
        Current    = $null
        Problem    = ''
        ActiveLane = ''
        Queue      = New-Object System.Collections.Queue
        # The step that is being worked on, since when, what it says about itself, and
        # what the line under the bar shows at the moment (see Update-RunNote).
        Running    = ''
        Since      = New-Object Diagnostics.Stopwatch
        Note       = ''
        Shown      = ''
    }
    foreach ($report in @($Reports)) { if ($report) { $script:Run.Queue.Enqueue($report) } }

    $script:Steps = New-Collection
    $script:StepById = @{}
    foreach ($id in $Ids) { [void](Get-Step $id) }
    Build-Lanes $Ids
    Show-ProgressView
    Update-RunCounter
    if (-not $script:Timer) {
        $script:Timer = New-Object Windows.Threading.DispatcherTimer
        $script:Timer.Interval = [TimeSpan]::FromMilliseconds(110)
        $script:Timer.Add_Tick({ Invoke-Guarded { Update-RunProgress } })
    }
    $script:TickBusy = $false
    # The first worker is started by the first tick, once the lanes are on screen.
    $script:Timer.Start()
}

function Show-ProgressNote {
    param([string]$Text)
    $script:Ui.ProgressNote.Text = $Text
    if ($Text) { $script:Ui.ProgressNote.Visibility = 'Visible' } else { $script:Ui.ProgressNote.Visibility = 'Collapsed' }
}

# The line under the bar while a run is going. A step that has been at it for a while
# is named, with what happens if it never ends: a bar that stands still and says nothing
# looks like a tool that has hung. A step that knows how far it is says that instead.
# Otherwise the line holds what went wrong with the run, if anything did.
function Update-RunNote {
    $run = $script:Run
    $text = [string]$run.Problem
    if ($run.Running -and $run.Queue.Count -eq 0) {
        if ($run.Note) { $text = $run.Note }
        elseif ($run.Since.Elapsed.TotalSeconds -ge $script:SlowAfter) { $text = T 'progress.slow' (Get-RunItemTitle $run.Running) }
    }
    if ($text -ne $run.Shown) {
        $run.Shown = $text
        Show-ProgressNote $text
    }
}

# An item is about to be worked on: its lane comes forward and the heading names its area.
function Start-RunItem {
    param([string]$Id)
    $run = $script:Run
    Set-StepStatus $Id 'running' ''
    $lane = $script:LaneByItem[$Id]
    if (-not $lane) { return }
    $lane.Status = Get-RunItemTitle $Id
    if ($run.ActiveLane -eq $lane.Id) { return }
    foreach ($other in $script:Lanes) {
        if (-not $other.IsActive) { continue }
        $other.IsActive = $false
        if (-not $other.IsDone) { $other.Status = T 'status.pending' }
    }
    $lane.IsActive = $true
    $run.ActiveLane = $lane.Id
    if ($run.Undo) { $script:Ui.ProgressTitle.Text = $lane.Title }
    else { $script:Ui.ProgressTitle.Text = T ('progress.area.' + $lane.Id) }
    Start-Entrance $script:Ui.ProgressTitle 0 300 9
}

function Complete-Lane {
    param($Lane)
    $problems = [int]$script:LaneProblems[$Lane.Id]
    $Lane.IsActive = $false
    if ($problems -gt 0) {
        $Lane.Status = TN 'lane.problems' $problems
        $Lane.HasProblem = $true
    } else {
        $Lane.Status = T 'status.ok'
    }
    $Lane.IsDone = $true
}

# One report for an item has come in, or will never come. When it was the last one
# expected, the item is finished and its lane moves on by one.
function Complete-RunPart {
    param([string]$Id, [string]$Status, [string]$Message)
    $run = $script:Run
    Set-StepStatus $Id $Status $Message
    if (-not $run.Remaining.ContainsKey($Id)) { return }
    $run.Remaining[$Id] = [int]$run.Remaining[$Id] - 1
    if ($run.Remaining[$Id] -gt 0) { return }
    $run.Remaining.Remove($Id)
    $run.Finished++
    $lane = $script:LaneByItem[$Id]
    if (-not $lane) { return }
    $lane.Count++
    $lane.CountText = [string]$lane.Count
    $lane.Progress = $lane.Count / [Math]::Max(1, $lane.Total)
    $parts = $script:LaneParts[$lane.Id]
    if ($parts) {
        Start-Motion $parts.Bar ([Windows.Controls.Primitives.RangeBase]::ValueProperty) $lane.Progress 340 -Keep
        Start-Bump $parts.Count
    }
    Add-FeedLine $Id ([string](Get-Step $Id).Status)
    if ((Get-Step $Id).Status -ne 'ok') { $script:LaneProblems[$lane.Id] = 1 + [int]$script:LaneProblems[$lane.Id] }
    if ($lane.Count -ge $lane.Total) { Complete-Lane $lane }
}

# Starts the next worker. Whatever happens, the timer decides what comes after.
function Start-RunPhase {
    $run = $script:Run
    $scope = $run.Phases[0]
    $run.Phases = @($run.Phases | Select-Object -Skip 1)

    $suffix = ''
    if ($run.Undo) { $suffix = '-undo' }
    $progressPath = Join-Path $run.Dir ('progress-' + $scope.ToLowerInvariant() + $suffix + '.jsonl')
    # Lines that are there already are from an earlier go at the same thing: a revert
    # that was started before and not finished.
    $before = @(Read-DebloaterLines $progressPath).Count
    $entry = Join-Path $PSScriptRoot 'Debloater.ps1'
    # -NonInteractive: a question nobody can see must fail, not wait for an answer.
    $arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $entry + '" -Worker -PlanPath "' + $run.PlanPath + '" -Scope ' + $scope
    if ($run.Undo) { $arguments += ' -Undo' }

    $process = $null
    try {
        if ($scope -eq 'Admin' -and -not $script:DryRun) {
            # The one place where Windows asks for administrator permission.
            Show-ProgressNote (T 'progress.admin.prompt')
            # Let the lanes and the note reach the screen before Windows dims it.
            Invoke-UiIdle
            $process = Start-Process -FilePath 'powershell.exe' -ArgumentList $arguments -Verb RunAs -WindowStyle Hidden -PassThru
            Show-ProgressNote ''
            $run.Shown = ''
        } else {
            $process = Start-Process -FilePath 'powershell.exe' -ArgumentList $arguments -WindowStyle Hidden -PassThru
        }
    } catch {
        $run.Problem = T 'progress.admin.declined'
        Show-ProgressNote $run.Problem
        $run.Shown = $run.Problem
        foreach ($id in @($run.Parts[$scope].Keys)) {
            $parts = [int]$run.Parts[$scope][$id]
            # The other worker can still do its share of the same item, so only mark it
            # skipped outright when this worker was all it needed.
            $status = 'skipped'
            if ([int]$run.Remaining[$id] -gt $parts) { $status = 'pending' }
            for ($i = 0; $i -lt $parts; $i++) { Complete-RunPart $id $status $run.Problem }
        }
        Update-RunCounter
        return
    }
    $run.Current = New-RunWorker $scope $process $progressPath $before
}

# What the window keeps about a worker: where it writes, how much of that has been read,
# and for how long it has said nothing.
function New-RunWorker {
    param([string]$Scope, $Process, [string]$Path, [int]$Lines)
    return @{
        Scope = $Scope; Process = $Process; Path = $Path; Lines = $Lines; ExitTicks = 0; Ended = $false
        Quiet = [double]0; Tick = [Diagnostics.Stopwatch]::StartNew()
    }
}

# One tick of the run: collect what the worker wrote, play a little of it, move on.
function Update-RunProgress {
    $run = $script:Run
    if ($script:Mode -ne 'progress' -or -not $run -or $script:TickBusy) { return }
    $script:TickBusy = $true
    try {
        $current = $run.Current
        if ($current -and -not $current.Ended) {
            $lines = @(Read-DebloaterLines $current.Path)
            # For how long the worker has said nothing. It is counted a tick at a time,
            # so that a PC that slept in the middle of a run does not wake up to a
            # worker that "has been silent" for all the hours it was asleep.
            $passed = [Math]::Min([double]1, $current.Tick.Elapsed.TotalSeconds)
            $current.Tick.Restart()
            if ($current.Lines -lt $lines.Count) { $current.Quiet = 0 } else { $current.Quiet += $passed }
            while ($current.Lines -lt $lines.Count) {
                $line = $lines[$current.Lines]
                $current.Lines++
                if (-not $line.Trim()) { continue }
                $step = $null
                try { $step = $line | ConvertFrom-Json } catch { continue }
                $status = [string]$step.status
                if ($status -eq 'done') { $current.Ended = $true; break }
                # Signs of life, and the worker's own bookkeeping: heard, nothing to show.
                if ($status -in 'beat', 'alive', 'end') { continue }
                $run.Queue.Enqueue(@{ Id = [string]$step.id; Status = $status; Message = [string]$step.message })
            }
            if (-not $current.Ended) {
                $exited = $false
                try { $exited = $current.Process.HasExited } catch {}
                if ($exited) {
                    # Give the last lines a moment to land before deciding the worker died.
                    $current.ExitTicks++
                    if ($current.ExitTicks -ge 12) {
                        $run.Queue.Enqueue(@{ Id = ''; Status = 'fatal'; Message = (T 'progress.worker.failed') })
                        $current.Ended = $true
                    }
                } elseif ($current.Quiet -ge $script:WorkerSilence) {
                    # A worker writes a line every few seconds even while a step keeps it
                    # waiting. One that has said nothing for this long is lost: the run
                    # goes on without it, and what it did not get to counts as skipped.
                    $run.Queue.Enqueue(@{ Id = ''; Status = 'fatal'; Message = (T 'progress.worker.failed') })
                    $current.Ended = $true
                    try { $current.Process.Kill() } catch {}
                }
            }
        }

        # Play finished items one at a time, a few more when there is a backlog, so a
        # fast run can still be followed and a slow one is never held up for long.
        $budget = [Math]::Max(1, [int][Math]::Ceiling($run.Queue.Count / 30))
        while ($run.Queue.Count -gt 0 -and $budget -gt 0) {
            $report = $run.Queue.Dequeue()
            switch ([string]$report.Status) {
                'start'  { Start-RunItem $report.Id; $run.Running = [string]$report.Id; $run.Note = ''; $run.Since.Restart() }
                'ok'     { Complete-RunPart $report.Id 'ok' $report.Message; $run.Running = ''; $run.Note = ''; $budget-- }
                'failed' { Complete-RunPart $report.Id 'failed' $report.Message; $run.Running = ''; $run.Note = ''; $budget-- }
                'note'   { $run.Note = [string]$report.Message }
                'fatal'  { $run.Problem = $report.Message; $run.Running = ''; $run.Note = '' }
            }
        }
        Update-RunCounter
        Update-RunNote

        if ($run.Queue.Count -eq 0) {
            if ($run.Current -and $run.Current.Ended) { $run.Current = $null }
            if (-not $run.Current) {
                if (@($run.Phases).Count -gt 0) { Start-RunPhase } else { Complete-Run }
            }
        }
    } finally {
        $script:TickBusy = $false
    }
}

function Complete-Run {
    $run = $script:Run
    if ($script:Timer) { $script:Timer.Stop() }
    # Nothing is being worked on any more, so the line under the bar is back to what
    # went wrong with the run, or to nothing.
    $run.Running = ''
    $run.Note = ''
    Update-RunNote
    # Anything a worker never reached counts as skipped.
    foreach ($step in $script:Steps) {
        if ($step.Status -in 'pending', 'running') { $step.Status = 'skipped'; $step.StatusText = T 'status.skipped' }
    }
    foreach ($lane in $script:Lanes) {
        if ($lane.IsDone) { continue }
        $script:LaneProblems[$lane.Id] = [int]$script:LaneProblems[$lane.Id] + ($lane.Total - $lane.Count)
        Complete-Lane $lane
    }
    $ok = @($script:Steps | Where-Object { $_.Status -eq 'ok' } | ForEach-Object { $_.Id })

    if ($script:Demo) {
        # Nothing was changed, so the demo keeps its own record of what it pretended.
        if ($run.Undo) {
            foreach ($id in $ok) { $script:DemoDone.Remove($id) }
            $script:LastApplied = $null
        } else {
            foreach ($id in $ok) { $script:DemoDone[$id] = $true }
            if ($ok.Count -gt 0) {
                $script:LastApplied = @{ When = (Get-Date); Done = $ok; Dir = ''; Undoable = @(Get-DemoUndoIds).Count; Session = $true }
            }
        }
    } elseif (-not $script:DryRun) {
        if ($run.Undo) { [IO.File]::WriteAllText((Join-Path $run.Dir 'undone.txt'), (Get-Date).ToString('yyyy-MM-dd HH:mm')) }
    }
    Update-RunRecord
    if ($script:LastApplied -and $run.Dir -and $script:LastApplied.Dir -eq $run.Dir) { $script:LastApplied.Session = $true }

    # The result is shown at once. Looking at the PC again takes a moment, so it happens
    # behind the picture, and the buttons appear when the overview is ready to be seen.
    $script:Mode = 'finishing'
    Show-RunFinished
    Start-StateScan {
        # Ready for the next round: whatever is wanted and still to do is ticked again.
        # (Taking over the new picture of the PC has already seen to that.)
        $script:Mode = 'result'
        $ui = $script:Ui
        # The PC has just been read back, so the screen can say whether the changes took.
        Show-RunCheck
        if ($ui.ProgressCheck.Visibility -eq 'Visible') { Start-Entrance $ui.ProgressCheck 0 320 10 }
        $ui.BtnProgressDetails.Content = T 'btn.details'
        $ui.BtnProgressDone.Content = T 'btn.done'
        $ui.ProgressButtons.Visibility = 'Visible'
        Start-Entrance $ui.ProgressButtons 0 320 10
        [void]$ui.BtnProgressDone.Focus()
        Update-Chrome
    }
}

# The lanes stay on screen, all ticked, with what happened and where to go next.
function Show-RunFinished {
    $run = $script:Run
    $ui = $script:Ui
    $ok = @($script:Steps | Where-Object { $_.Status -eq 'ok' }).Count
    $failed = @($script:Steps | Where-Object { $_.Status -eq 'failed' }).Count
    $skipped = @($script:Steps | Where-Object { $_.Status -eq 'skipped' }).Count

    if ($failed -gt 0 -or $skipped -gt 0 -or $run.Problem) {
        $ui.ProgressTitle.Text = T 'result.title.problems'
        $ui.ProgressCount.Text = T 'result.summary' $ok, $failed, $skipped
    } else {
        # A clean finish: the bar across the top turns from the accent to green.
        $ui.ProgressBar.SetResourceReference([Windows.Controls.Control]::ForegroundProperty, 'SuccessFg')
        if ($run.Undo) {
            $ui.ProgressTitle.Text = T 'undo.done'
            $ui.ProgressCount.Text = TN 'undo.summary' $ok
        } elseif ($script:DryRun -and -not $script:Demo) {
            $ui.ProgressTitle.Text = T 'result.title.dryrun'
            $ui.ProgressCount.Text = (TN 'result.dryrun.summary' $ok) + ' ' + (T 'result.dryrun')
        } else {
            $ui.ProgressTitle.Text = T 'result.title'
            $ui.ProgressCount.Text = (TN 'home.done.sub' $ok) + ' ' + (T 'home.done.restart')
        }
    }
    Set-ProgressValue 1
    $ui.ProgressEyebrow.Text = Format-Caps (T 'progress.eyebrow.done')
    $ui.ProgressIntro.Visibility = 'Collapsed'
    Start-Entrance $ui.ProgressTitle 0 360 12
}

# The full list of steps, behind the Details button of a finished run.
function Show-Result {
    $script:Mode = 'result'
    $run = $script:Run
    $ui = $script:Ui
    $ok = @($script:Steps | Where-Object { $_.Status -eq 'ok' }).Count
    $failed = @($script:Steps | Where-Object { $_.Status -eq 'failed' }).Count
    $skipped = @($script:Steps | Where-Object { $_.Status -eq 'skipped' }).Count

    if ($failed -gt 0 -or $run.Problem) {
        $ui.ResultTitle.Text = T 'result.title.problems'
        $ui.ResultGlyph.Text = Glyph 0xE7BA
        $ui.ResultBadge.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'CautionBg')
        $ui.ResultGlyph.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'CautionFg')
    } else {
        # The same words as on the finished lanes this list was opened from.
        $ui.ResultTitle.Text = $ui.ProgressTitle.Text
        $ui.ResultGlyph.Text = Glyph 0xE73E
        $ui.ResultBadge.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'SuccessBg')
        $ui.ResultGlyph.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'SuccessFg')
    }
    if ($script:Steps.Count -eq 0) { $ui.ResultSummary.Text = T 'result.nothing' }
    else { $ui.ResultSummary.Text = T 'result.summary' $ok, $failed, $skipped }

    $stats = New-Collection
    foreach ($row in @(@($ok, 'status.ok', 'ok'), @($failed, 'status.failed', 'failed'), @($skipped, 'status.skipped', 'skipped'))) {
        $stat = New-Object Debloater.Ui.StatVm
        $stat.Value = [string]$row[0]
        $stat.Label = T $row[1]
        $stat.Kind = $row[2]
        $stats.Add($stat)
    }
    $ui.ResultStats.ItemsSource = $stats

    $notes = New-Collection
    $rows = @()
    if ($run.Problem) { $rows += ,@($run.Problem, 'warning', 0xE7BA) }
    if ($script:DryRun) { $rows += ,@((T 'result.dryrun'), 'success', 0xE73E) }
    elseif ($ok -gt 0) { $rows += ,@((T 'result.restart'), 'info', 0xE946) }
    foreach ($row in $rows) {
        $note = New-Object Debloater.Ui.NoteVm
        $note.Text = $row[0]
        $note.Kind = $row[1]
        $note.Glyph = Glyph $row[2]
        $notes.Add($note)
    }
    $ui.ResultNotes.ItemsSource = $notes

    # Problems first, then the rest in page order.
    $ordered = New-Collection
    foreach ($step in @($script:Steps | Where-Object { $_.Status -eq 'failed' })) { $ordered.Add($step) }
    foreach ($step in @($script:Steps | Where-Object { $_.Status -ne 'failed' })) { $ordered.Add($step) }
    $ui.ResultSteps.ItemsSource = $ordered
    $ui.BtnOpenLog.Content = T 'btn.openlog'
    $ui.BtnDone.Content = T 'btn.done'

    Show-View 'ViewResult'
    $ui.ResultScroll.ScrollToTop()
    Start-Cascade $ui.ResultStats 40 50 3 12
    Start-Cascade $ui.ResultSteps 120 28 12 12
    Update-Chrome
}

# ================================================================ History

function Build-History {
    $ui = $script:Ui
    $ui.HistoryOrb.Content = $script:NavById['history'].PSObject.BaseObject
    $ui.BtnHistoryBack.Content = Get-BackText
    $ui.HistoryTitle.Text = T 'nav.history'
    $ui.HistoryIntro.Text = T 'page.history.intro'
    $ui.HistoryEmptyTitle.Text = T 'history.empty.title'
    $ui.HistoryEmptyText.Text = T 'history.empty'

    $runs = New-Collection
    foreach ($run in @(Get-DebloaterRuns)) {
        $vm = New-Object Debloater.Ui.RunVm
        $vm.Dir = $run.Dir
        $changes = @($run.Steps).Count
        $vm.Title = $run.Created + '    ' + (T 'history.changes' $changes)
        if ($run.DryRun) { $vm.Title += '    (' + (T 'history.dryrun') + ')' }
        $undoable = $run.UndoableUser + $run.UndoableAdmin
        if ($run.Undone) { $vm.Subtitle = T 'history.undone' $run.Undone }
        elseif ($undoable -gt 0) { $vm.Subtitle = TN 'history.revert' $undoable }
        $vm.CanUndo = ($undoable -gt 0 -and -not $run.Undone -and -not $script:DryRun)
        $vm.UndoText = T 'btn.undo'
        $vm.OpenText = T 'btn.openfolder'
        $vm.AppsLabel = T 'history.apps'
        foreach ($app in @($run.Apps)) {
            $link = New-Object Debloater.Ui.AppLinkVm
            $link.Name = [string]$app.Name
            $link.Family = [string]$app.Family
            $link.Tip = T 'btn.store'
            $vm.Apps.Add($link)
        }
        $runs.Add($vm)
    }
    $ui.HistoryRuns.ItemsSource = $runs
    if ($runs.Count -eq 0) { $ui.HistoryEmpty.Visibility = 'Visible' } else { $ui.HistoryEmpty.Visibility = 'Collapsed' }
}

# ================================================================ Settings

function Build-Settings {
    $ui = $script:Ui
    $ui.SettingsOrb.Content = $script:NavById['settings'].PSObject.BaseObject
    $ui.BtnSettingsBack.Content = Get-BackText
    $ui.SettingsTitle.Text = T 'nav.settings'
    $ui.SettingsIntro.Text = T 'page.settings.intro'
    $ui.SettingsLangLabel.Text = Format-Caps (T 'settings.language')
    $ui.SettingsThemeLabel.Text = Format-Caps (T 'settings.theme')
    $ui.SettingsAboutLabel.Text = Format-Caps (T 'settings.about')

    $languages = New-Collection
    foreach ($language in Get-DebloaterLanguages) {
        $choice = New-Object Debloater.Ui.ChoiceVm
        $choice.Id = $language.Code
        $choice.Title = $language.Name
        $choice.IsChosen = ($language.Code -eq (Get-DebloaterLanguage))
        $languages.Add($choice)
    }
    $ui.LangChoices.ItemsSource = $languages

    $themes = New-Collection
    foreach ($theme in 'dark', 'light', 'system') {
        $choice = New-Object Debloater.Ui.ChoiceVm
        $choice.Id = $theme
        $choice.Title = T ('settings.theme.' + $theme)
        $choice.IsChosen = ($theme -eq $script:Theme)
        $themes.Add($choice)
    }
    $ui.ThemeChoices.ItemsSource = $themes

    $ui.AboutName.Text = T 'app.name'
    $ui.AboutVersion.Text = T 'settings.version' (Get-DebloaterVersion)
    $ui.AboutPrivacy.Text = T 'settings.privacy'
    $ui.LinkRepo.Content = T 'settings.link.repo'
    $ui.LinkChanges.Content = T 'settings.link.changes'
    $ui.LinkData.Content = T 'settings.link.data'
    $ui.AboutCopyright.Text = T 'settings.copyright' (Get-DebloaterCopyrightYear)
    $ui.LinkLicence.Content = T 'settings.link.licence'
    $ui.LinkSite.Content = 'coursion.studio'
    $ui.LinkSupport.Content = 'support@coursion.studio'
    Update-UpdateSettings ''
}

# Language, appearance, the size the window is at and what is ticked, so it opens the
# same way next time.
function Save-UiSettings {
    if ($script:SelfTestDir) { return }
    $window = $script:Window
    $maximized = ($window.WindowState -eq 'Maximized')
    # A maximised or minimised window remembers the size it would go back to.
    $bounds = $window.RestoreBounds
    $width = [int]$window.ActualWidth
    $height = [int]$window.ActualHeight
    if ($window.WindowState -ne 'Normal' -and -not $bounds.IsEmpty) { $width = [int]$bounds.Width; $height = [int]$bounds.Height }
    # What is ticked is remembered too. A demo's ticks are not real, and a window closed
    # before it had looked at the PC has none, so both leave what was written before.
    if ($script:ChoiceReady -and -not $script:Demo) { $script:StoredChoice = Get-ChoiceRecord }
    Save-DebloaterSettings ([pscustomobject]@{
        lang = (Get-DebloaterLanguage); theme = $script:Theme; width = $width; height = $height; maximized = $maximized
        updates = [bool]$script:UpdatesOn; updateChecked = [string]$script:UpdateChecked
        selection = $script:StoredChoice
    })
    $script:ChoiceDirty = $false
}

function Set-UiLanguage {
    param([string]$Code)
    Initialize-DebloaterLanguage $Code
    Save-UiSettings
    Update-Chrome
    if ($script:Mode -eq 'browse') { Show-Page $script:CurrentPage }
}

# ================================================================ Selections
#
# What is ticked is where two things meet: what is wanted ($script:Wanted, item ids that
# outlive a run) and what can be done on this PC right now. What is wanted is a choice:
# the tool's recommended list, everything, a list saved under a name, or whatever was
# ticked by hand. $script:Choice says which, the box on the overview shows it, and it
# is written down when the window closes so that it opens with the same ticks.

# The selections saved under a name. A demo and a test keep theirs in memory, so they
# never touch the real ones.
function Get-SavedSelections {
    if ($null -eq $script:SavedSelections) {
        if ($script:Demo -or $script:SelfTestDir) { $script:SavedSelections = @() }
        else { $script:SavedSelections = @(Get-DebloaterSelections) }
    }
    return $script:SavedSelections
}

function Set-SavedSelections {
    param($List)
    $script:SavedSelections = @($List)
    if (-not $script:Demo -and -not $script:SelfTestDir) {
        try { Save-DebloaterSelections $script:SavedSelections } catch {}
    }
}

# The ids one of the named choices stands for: 'recommended', 'everything', or 'saved'
# with the name it was saved under.
function Get-ChoiceIds {
    param([string]$Kind, [string]$Name = '')
    $choice = [pscustomobject]@{ kind = $Kind; name = $Name; ids = @(); known = @() }
    return @((Resolve-DebloaterSelection $choice $script:Catalog @(Get-SavedSelections)).Ids)
}

# How many changes a choice would tick on this PC.
function Get-ChoiceCount {
    param([string]$Kind, [string]$Name = '')
    return @(Get-ChoiceIds $Kind $Name | Where-Object { $script:State.ContainsKey($_) -and $script:State[$_].State -eq 'todo' }).Count
}

# Ticks what is wanted and can be done here, and nothing else.
function Sync-Selection {
    $script:Selected = @{}
    foreach ($item in $script:Catalog) {
        $on = ([bool]$script:Wanted[$item.Id] -and $script:State[$item.Id].State -eq 'todo')
        if ($on) { $script:Selected[$item.Id] = $true }
        $vm = $script:PageVms[$item.Id]
        if ($vm) { $vm.SetSelectedQuietly($on) }
    }
}

function Set-Wanted {
    param($Ids)
    $script:Wanted = @{}
    foreach ($id in @($Ids)) { $script:Wanted[[string]$id] = $true }
}

# The choice the window opens with: the one it was closed with, or the recommended
# list the first time. A demo and a test always start from the recommended list.
function Initialize-Selection {
    $stored = $null
    if (-not $script:Demo -and -not $script:SelfTestDir) { $stored = $script:StoredChoice }
    $resolved = Resolve-DebloaterSelection $stored $script:Catalog @(Get-SavedSelections)
    $script:Choice = @{ Kind = [string]$resolved.Kind; Name = [string]$resolved.Name }
    Set-Wanted $resolved.Ids
    Sync-Selection
    $script:ChoiceReady = $true
}

# Takes one of the named choices into use and shows the ticks it comes to.
function Set-Choice {
    param([string]$Kind, [string]$Name = '')
    $resolved = Resolve-DebloaterSelection ([pscustomobject]@{ kind = $Kind; name = $Name; ids = @(); known = @() }) $script:Catalog @(Get-SavedSelections)
    $script:Choice = @{ Kind = [string]$resolved.Kind; Name = [string]$resolved.Name }
    Set-Wanted $resolved.Ids
    Sync-Selection
    Update-Chrome
    if ($script:CurrentPage -eq 'home') { Build-Home } else { Update-Bars }
    Save-UiSettings
}

# An item that says something about this PC: it can be done here, it is in place, or
# this tool removed it. An app that was never installed says nothing either way.
function Test-ItemRelevant {
    param([string]$Id)
    return ($script:State[$Id].State -in 'todo', 'done' -or [bool]$script:AppliedIds[$Id])
}

# The part of a list that matters on this PC, as one text, for telling two lists apart.
function Get-WantedMark {
    param($Ids)
    $set = @{}
    foreach ($id in @($Ids)) { $set[[string]$id] = $true }
    return (@($script:Catalog | Where-Object { $set.ContainsKey($_.Id) -and (Test-ItemRelevant $_.Id) } | ForEach-Object { $_.Id }) -join '|')
}

# After something was ticked by hand: is what is wanted still one of the lists that
# have a name? The one that was in use is asked first, so that it keeps its name for as
# long as it fits. If none fits, what is wanted is simply the person's own.
function Update-Choice {
    $mine = Get-WantedMark @($script:Wanted.Keys)
    $candidates = @()
    if ($script:Choice.Kind -ne 'custom') { $candidates += , @([string]$script:Choice.Kind, [string]$script:Choice.Name) }
    $candidates += , @('recommended', '')
    $candidates += , @('everything', '')
    foreach ($entry in @(Get-SavedSelections)) { $candidates += , @('saved', [string]$entry.Name) }
    foreach ($candidate in $candidates) {
        $ids = @(Get-ChoiceIds $candidate[0] $candidate[1])
        if ((Get-WantedMark $ids) -ne $mine) { continue }
        if ($script:Choice.Kind -ne $candidate[0] -or $script:Choice.Name -ne $candidate[1]) {
            $script:Choice = @{ Kind = $candidate[0]; Name = $candidate[1] }
            # The two lists differ only in things this PC says nothing about.
            Set-Wanted $ids
        }
        return
    }
    $script:Choice = @{ Kind = 'custom'; Name = '' }
}

# The name the box on the overview shows.
function Get-ChoiceTitle {
    if ($script:Choice.Kind -eq 'saved') { return [string]$script:Choice.Name }
    if ($script:Choice.Kind -in 'recommended', 'everything') { return (T ('select.' + $script:Choice.Kind)) }
    return (T 'select.custom')
}

# What is written down about the choice when the window closes. "known" is every item
# there was to choose from, so that a later version can tell what is new.
function Get-ChoiceRecord {
    return [pscustomobject]@{
        kind = [string]$script:Choice.Kind; name = [string]$script:Choice.Name
        ids = @($script:Wanted.Keys | Sort-Object)
        known = @($script:Catalog | ForEach-Object { $_.Id })
    }
}

# ---- The list under the box

function Show-PickMenu {
    if ($script:Mode -ne 'browse' -or $script:CurrentPage -ne 'home' -or $script:PickOpen) { return }
    $ui = $script:Ui
    $builtIn = New-Collection
    foreach ($kind in 'recommended', 'everything') {
        $row = New-Object Debloater.Ui.PickVm
        $row.Id = $kind
        $row.Title = T ('select.' + $kind)
        $row.Count = [string](Get-ChoiceCount $kind)
        $row.IsChosen = ($script:Choice.Kind -eq $kind)
        $builtIn.Add($row)
    }
    $saved = New-Collection
    foreach ($entry in @(Get-SavedSelections)) {
        $row = New-Object Debloater.Ui.PickVm
        $row.Id = 'saved:' + [string]$entry.Name
        $row.Title = [string]$entry.Name
        $row.Count = [string](Get-ChoiceCount 'saved' ([string]$entry.Name))
        $row.IsChosen = ($script:Choice.Kind -eq 'saved' -and $script:Choice.Name -eq $entry.Name)
        $row.CanEdit = $true
        $row.EditTip = T 'select.edit.tip'
        $saved.Add($row)
    }
    $ui.PickBuiltIn.ItemsSource = $builtIn
    $ui.PickSaved.ItemsSource = $saved
    $ui.PickSavedLabel.Text = Format-Caps (T 'select.saved')
    if ($saved.Count -gt 0) { $ui.PickSavedBlock.Visibility = 'Visible' } else { $ui.PickSavedBlock.Visibility = 'Collapsed' }
    $script:PickSaveLabel.Title = T 'select.save'
    $script:PickOpenLabel.Title = T 'select.open'
    $counts = Get-SaveCounts
    $ui.BtnPickSave.IsEnabled = (($counts.Ticked + $counts.InPlace) -gt 0)

    # Under the box, with its right edge on the box's, and never past the window's foot.
    $script:PickOpen = $true
    $ui.BtnSelection.Tag = 'open'
    $ui.PickOverlay.Visibility = 'Visible'
    $ui.PickOverlay.UpdateLayout()
    $anchor = $ui.BtnSelection.TranslatePoint((New-Object Windows.Point(0, 0)), $ui.PickOverlay)
    $left = [Math]::Max([double]8, $anchor.X + $ui.BtnSelection.ActualWidth - $ui.PickMenu.Width)
    $top = $anchor.Y + $ui.BtnSelection.ActualHeight + 6
    $ui.PickScroll.MaxHeight = [Math]::Max([double]150, $ui.PickOverlay.ActualHeight - $top - 24)
    $ui.PickMenu.Margin = New-Object Windows.Thickness($left, $top, 0, 0)
    # The keyboard starts on the line that is in use, or on the first.
    $rows = @(@(Find-Visuals $ui.PickBuiltIn ([Windows.Controls.Button])) + @(Find-Visuals $ui.PickSaved ([Windows.Controls.Button])) | Where-Object { $_.Tag -eq 'pick' })
    $start = @($rows | Where-Object { $_.DataContext.IsChosen }) | Select-Object -First 1
    if (-not $start -and $rows.Count -gt 0) { $start = $rows[0] }
    if ($start) { [void]$start.Focus() }
    Start-Motion $ui.PickMenu ([Windows.UIElement]::OpacityProperty) 1 140 -From 0
    Start-Motion $ui.PickMenu.RenderTransform.Children[1] ([Windows.Media.TranslateTransform]::YProperty) 0 200 -From -6 -Ease 'quint'
}

function Hide-PickMenu {
    if (-not $script:PickOpen) { return }
    $script:PickOpen = $false
    $script:Ui.BtnSelection.Tag = ''
    $script:Ui.PickOverlay.Visibility = 'Collapsed'
}

# A line of the list was pressed: 'recommended', 'everything' or 'saved:' and a name.
function Invoke-Pick {
    param([string]$Id)
    Hide-PickMenu
    if ($Id -like 'saved:*') { Set-Choice 'saved' $Id.Substring(6) } else { Set-Choice $Id }
}

# ---- Saving, changing and opening

# What there is to save: the changes ticked now, and those that are wanted and already
# in place on this PC.
function Get-SaveCounts {
    $inPlace = @($script:Catalog | Where-Object {
        $script:Wanted[$_.Id] -and $script:State[$_.Id].State -ne 'todo' -and (Test-ItemRelevant $_.Id) }).Count
    return @{ Ticked = @(Get-SelectedIds).Count; InPlace = $inPlace }
}

# The sheet, made ready for a question about a selection.
function Open-SelectionSheet {
    param([hashtable]$Action)
    $script:Mode = 'confirm'
    $script:ConfirmAction = $Action
    Reset-ConfirmSheet
    Set-NavEnabled $false
}

# Asks for a name to save what is wanted under.
function Show-SelectionSave {
    if ($script:Mode -ne 'browse') { return }
    $counts = Get-SaveCounts
    if (($counts.Ticked + $counts.InPlace) -eq 0) { return }
    Open-SelectionSheet @{ Kind = 'select-save' }
    $ui = $script:Ui
    $ui.ConfirmTitle.Text = T 'select.save.title'
    if ($counts.InPlace -eq 0) { $ui.ConfirmSub.Text = TN 'select.save.sub' $counts.Ticked }
    elseif ($counts.Ticked -eq 0) { $ui.ConfirmSub.Text = TN 'select.save.sub.done' $counts.InPlace }
    else { $ui.ConfirmSub.Text = T 'select.save.sub.both' ($counts.Ticked + $counts.InPlace), $counts.Ticked, $counts.InPlace }
    $ui.ConfirmCard.Visibility = 'Collapsed'
    $ui.ConfirmField.Tag = T 'select.name.hint'
    $name = ''
    if ($script:Choice.Kind -eq 'saved') { $name = [string]$script:Choice.Name }
    $ui.ConfirmField.Text = $name
    $ui.ConfirmField.Visibility = 'Visible'
    $ui.ConfirmSwitchTitle.Text = T 'select.save.file'
    $ui.ConfirmSwitchNote.Text = T 'select.save.file.note'
    $ui.ConfirmSwitch.IsChecked = $false
    $ui.ConfirmSwitchCard.Visibility = 'Visible'
    $ui.BtnConfirmCancel.Content = T 'btn.cancel'
    $ui.BtnConfirmGo.Content = T 'btn.save'
    Update-SelectionName
    Open-ConfirmSheet
    [void]$ui.ConfirmField.Focus()
    $ui.ConfirmField.SelectAll()
}

# Lets a saved selection be renamed, written to a file or deleted.
function Show-SelectionEdit {
    param([string]$Name)
    if ($script:Mode -ne 'browse') { return }
    $entry = @(Get-SavedSelections | Where-Object { $_.Name -eq $Name }) | Select-Object -First 1
    if (-not $entry) { return }
    Open-SelectionSheet @{ Kind = 'select-edit'; Name = [string]$entry.Name; Sure = $false }
    $ui = $script:Ui
    $ui.ConfirmTitle.Text = T 'select.edit.title'
    $ui.ConfirmSub.Text = T 'select.edit.sub'
    $ui.ConfirmCard.Visibility = 'Collapsed'
    $ui.ConfirmField.Tag = T 'select.name.hint'
    $ui.ConfirmField.Text = [string]$entry.Name
    $ui.ConfirmField.Visibility = 'Visible'
    $ui.BtnConfirmAside.Content = T 'select.edit.delete'
    $ui.BtnConfirmAside.Visibility = 'Visible'
    $ui.BtnConfirmCancel.Content = T 'btn.cancel'
    $ui.BtnConfirmMore.Content = T 'select.edit.file'
    $ui.BtnConfirmMore.Visibility = 'Visible'
    $ui.BtnConfirmGo.Content = T 'btn.save'
    Update-SelectionName
    Open-ConfirmSheet
    [void]$ui.ConfirmField.Focus()
    $ui.ConfirmField.SelectAll()
}

# Looks at the name being typed. The button waits for one that can be used, and the
# small print says so when it would take the place of a list that is already there.
function Update-SelectionName {
    $action = $script:ConfirmAction
    if (-not $action -or $action.Kind -notin 'select-save', 'select-edit') { return }
    $ui = $script:Ui
    $name = ConvertTo-DebloaterSelectionName $ui.ConfirmField.Text
    $fine = ''
    $usable = [bool]$name
    if ($name -and @((T 'select.recommended'), (T 'select.everything'), (T 'select.custom')) -contains $name) {
        $fine = T 'select.name.taken'
        $usable = $false
    } elseif (@(Get-SavedSelections | Where-Object { $_.Name -eq $name }).Count -gt 0) {
        if ($action.Kind -eq 'select-save') { $fine = T 'select.name.replace' $name }
        elseif ($name -ne $action.Name) { $fine = T 'select.name.used'; $usable = $false }
    }
    Set-ConfirmFine $fine
    $ui.BtnConfirmGo.IsEnabled = $usable
}

# Keeps a list under a name, in the place of one of the same name if there is one.
function Save-SelectionAs {
    param([string]$Name, $Ids, [string]$Saved = '')
    if (-not $Saved) { $Saved = (Get-Date).ToString('yyyy-MM-dd') }
    $entry = [pscustomobject]@{ Name = $Name; Saved = $Saved; Ids = @($Ids) }
    $list = @()
    $placed = $false
    foreach ($existing in @(Get-SavedSelections)) {
        if ($existing.Name -eq $Name) { $list += $entry; $placed = $true } else { $list += $existing }
    }
    if (-not $placed) { $list += $entry }
    Set-SavedSelections $list
}

# A name as part of a file name.
function Get-SelectionFileName {
    param([string]$Name)
    $safe = ($Name -replace '[\\/:*?"<>|]', '-').Trim(' ', '.')
    if (-not $safe) { $safe = 'selection' }
    return ($safe + '.debloat.json')
}

# Writes a saved selection to a file for another PC, asking where unless told.
function Save-SelectionFile {
    param([string]$Name, [string]$Path = '')
    $entry = @(Get-SavedSelections | Where-Object { $_.Name -eq $Name }) | Select-Object -First 1
    if (-not $entry) { return $false }
    if (-not $Path) {
        $dialog = New-Object Microsoft.Win32.SaveFileDialog
        $dialog.Title = T 'select.file.save.title'
        $dialog.Filter = (T 'select.file.filter') + ' (*.json)|*.json'
        $dialog.DefaultExt = '.json'
        $dialog.AddExtension = $true
        $dialog.OverwritePrompt = $true
        $dialog.FileName = Get-SelectionFileName ([string]$entry.Name)
        if (-not $dialog.ShowDialog($script:Window)) { return $false }
        $Path = $dialog.FileName
    }
    try {
        Export-DebloaterSelection -Name ([string]$entry.Name) -Ids $entry.Ids -Path $Path
    } catch {
        Show-SelectionProblem (T 'select.fail.write')
        return $false
    }
    return $true
}

# Reads a selection file, asking which unless told, and shows what it comes to here.
function Open-SelectionFile {
    param([string]$Path = '')
    if ($script:Mode -ne 'browse') { return }
    if (-not $Path) {
        $dialog = New-Object Microsoft.Win32.OpenFileDialog
        $dialog.Title = T 'select.file.open.title'
        $dialog.Filter = (T 'select.file.filter') + ' (*.json)|*.json'
        if (-not $dialog.ShowDialog($script:Window)) { return }
        $Path = $dialog.FileName
    }
    $file = $null
    try {
        $file = Import-DebloaterSelection $Path
    } catch {
        $key = [string]$_.Exception.Message
        if ($key -notlike 'select.fail.*') { $key = 'select.fail.format' }
        Show-SelectionProblem (T $key)
        return
    }
    Show-SelectionUse $file
}

# The sheet that says what a selection file comes to on this PC, before it is used:
# what will be ticked, and what is left out because it is not here or already done.
function Show-SelectionUse {
    param($File)
    if ($script:Mode -ne 'browse') { return }
    $fit = Get-DebloaterSelectionFit $File.Ids $script:Catalog $script:State
    Open-SelectionSheet @{ Kind = 'select-use'; File = $File }
    $ui = $script:Ui
    $ui.ConfirmEyebrow.Text = Format-Caps (T 'select.use.eyebrow' $File.Name)
    $ui.ConfirmEyebrow.Visibility = 'Visible'
    $ui.ConfirmTitle.Text = T 'select.use.title' $File.Name
    $sub = TN 'select.use.lists' @($File.Ids).Count
    $when = [datetime]::MinValue
    if ($File.Version -and [datetime]::TryParseExact([string]$File.Saved, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$when)) {
        $sub = (T 'select.use.saved' ($when.ToString('d MMMM yyyy', (Get-UiCulture))), $File.Version) + ' ' + $sub
    }
    $ui.ConfirmSub.Text = $sub

    $lines = @()
    $ticked = @($fit.Ticked).Count
    if ($ticked -eq 0) { $lines += , @((T 'select.use.none'), (T 'select.use.none.note'), 0xE738) }
    elseif ($ticked -eq 1) { $lines += , @((T 'select.use.ticked.one'), (T 'select.use.ticked.note.one'), 0xE73E) }
    else { $lines += , @((T 'select.use.ticked' $ticked), (T 'select.use.ticked.note'), 0xE73E) }
    $left = @($fit.Done).Count + @($fit.Missing).Count + @($fit.Unknown).Count
    if ($left -gt 0 -and $ticked -gt 0) {
        $why = @()
        if (@($fit.Missing).Count -gt 0) { $why += TN 'select.use.left.missing' @($fit.Missing).Count }
        if (@($fit.Done).Count -gt 0) { $why += TN 'select.use.left.done' @($fit.Done).Count }
        if (@($fit.Unknown).Count -gt 0) { $why += TN 'select.use.left.unknown' @($fit.Unknown).Count }
        $lines += , @((TN 'select.use.left' $left), (($why -join ', ') + '.'), 0xE738)
    }
    $rows = New-Collection
    foreach ($entry in $lines) {
        $row = New-Object Debloater.Ui.SummaryVm
        $row.Glyph = Glyph $entry[2]
        $row.Text = $entry[0]
        $row.Note = $entry[1]
        $rows.Add($row)
    }
    $ui.ConfirmRows.ItemsSource = $rows
    $fine = T 'select.use.fine'
    if (@(Get-SavedSelections | Where-Object { $_.Name -eq $File.Name }).Count -gt 0) { $fine += ' ' + (T 'select.use.fine.replace') }
    Set-ConfirmFine $fine
    $ui.BtnConfirmCancel.Content = T 'btn.cancel'
    $ui.BtnConfirmGo.Content = T 'select.use.go'
    Open-ConfirmSheet
}

# Something about a selection file went wrong: the sheet says what, with one button.
function Show-SelectionProblem {
    param([string]$Message)
    Open-SelectionSheet @{ Kind = 'select-problem' }
    $ui = $script:Ui
    $ui.ConfirmCard.Visibility = 'Collapsed'
    $ui.ConfirmTitle.Text = T 'select.fail.title'
    $ui.ConfirmSub.Text = $Message
    Set-ConfirmFine ''
    $ui.BtnConfirmCancel.Content = T 'btn.close'
    $ui.BtnConfirmGo.Visibility = 'Collapsed'
    Open-ConfirmSheet
    [void]$ui.BtnConfirmCancel.Focus()
}

# The confirming button of a sheet about a selection.
function Invoke-SelectionGo {
    $action = $script:ConfirmAction
    $ui = $script:Ui
    if ($action.Kind -eq 'select-save') {
        $name = ConvertTo-DebloaterSelectionName $ui.ConfirmField.Text
        if (-not $name -or -not $ui.BtnConfirmGo.IsEnabled) { return }
        $toFile = [bool]$ui.ConfirmSwitch.IsChecked
        Save-SelectionAs $name @($script:Wanted.Keys | Sort-Object)
        $script:Choice = @{ Kind = 'saved'; Name = $name }
        Hide-Confirm
        Update-Bars
        Save-UiSettings
        if ($toFile -and -not $script:SelfTestDir) { [void](Save-SelectionFile $name) }
    } elseif ($action.Kind -eq 'select-edit') {
        $name = ConvertTo-DebloaterSelectionName $ui.ConfirmField.Text
        if (-not $name -or -not $ui.BtnConfirmGo.IsEnabled) { return }
        if ($name -cne $action.Name) {
            $list = @()
            foreach ($entry in @(Get-SavedSelections)) {
                if ($entry.Name -eq $action.Name) { $list += [pscustomobject]@{ Name = $name; Saved = [string]$entry.Saved; Ids = @($entry.Ids) } }
                else { $list += $entry }
            }
            Set-SavedSelections $list
            if ($script:Choice.Kind -eq 'saved' -and $script:Choice.Name -eq $action.Name) { $script:Choice = @{ Kind = 'saved'; Name = $name } }
        }
        Hide-Confirm
        Update-Bars
        Save-UiSettings
    } elseif ($action.Kind -eq 'select-use') {
        $file = $action.File
        Hide-Confirm
        # It is kept under its name, so it is in the list from now on. A name the tool
        # uses for one of its own lists gets a number.
        $name = [string]$file.Name
        if (@((T 'select.recommended'), (T 'select.everything'), (T 'select.custom')) -contains $name) { $name = ConvertTo-DebloaterSelectionName ($name + ' 2') }
        Save-SelectionAs $name $file.Ids ([string]$file.Saved)
        Set-Choice 'saved' $name
    } else {
        Hide-Confirm
    }
}

# Delete, on the sheet of a saved selection. It asks once more on the button itself.
function Invoke-SelectionDelete {
    $action = $script:ConfirmAction
    if (-not $action -or $action.Kind -ne 'select-edit') { return }
    if (-not $action.Sure) {
        $action.Sure = $true
        $script:Ui.BtnConfirmAside.Content = T 'select.edit.delete.sure'
        return
    }
    Set-SavedSelections @(Get-SavedSelections | Where-Object { $_.Name -ne $action.Name })
    Hide-Confirm
    # What was ticked stays ticked; it has just lost its name.
    if ($script:Choice.Kind -eq 'saved' -and $script:Choice.Name -eq $action.Name) {
        $script:Choice = @{ Kind = 'custom'; Name = '' }
        Update-Choice
    }
    Update-Bars
    Save-UiSettings
}

# Save to a file, on the sheet of a saved selection.
function Invoke-SelectionEditFile {
    $action = $script:ConfirmAction
    if (-not $action -or $action.Kind -ne 'select-edit') { return }
    $name = [string]$action.Name
    Hide-Confirm
    [void](Save-SelectionFile $name)
}

# ================================================================ Updates

# Whether this window may ask the internet at all. A dry run, a demo and a test never do.
function Test-UpdateAllowed {
    return (-not $script:DryRun -and -not $script:Demo -and -not $script:SelfTestDir)
}

# Once a day at most, and only while the switch on the Settings page is on.
function Test-UpdateDue {
    if (-not (Test-UpdateAllowed) -or -not $script:UpdatesOn) { return $false }
    $last = [datetime]::MinValue
    if ($script:UpdateChecked -and [datetime]::TryParse($script:UpdateChecked, [ref]$last)) {
        return (((Get-Date) - $last).TotalHours -ge 20)
    }
    return $true
}

# The pill in the top bar: there while a newer version is known, gone otherwise.
function Update-UpdatePill {
    $ui = $script:Ui
    if ($script:Update) {
        $ui.BtnUpdate.Content = T 'update.pill' $script:Update.Version
        $ui.BtnUpdate.Visibility = 'Visible'
    } else {
        $ui.BtnUpdate.Visibility = 'Collapsed'
    }
}

# Asks GitHub which release is the latest, on another thread so the window keeps
# moving, and hands 'found', 'none' or 'failed' to $Then on the window's own thread.
function Start-UpdateCheck {
    param([scriptblock]$Then)
    if ($script:UpdateJob) { return }
    $shell = [powershell]::Create()
    [void]$shell.AddScript({
        param($ModulePath)
        Import-Module $ModulePath -Force
        $found = Get-DebloaterUpdate
        $result = @{ Version = '' }
        if ($found) { foreach ($property in $found.PSObject.Properties) { $result[$property.Name] = $property.Value } }
        $result
    }.ToString()).AddArgument((Join-Path $PSScriptRoot 'Debloater.Engine.psm1'))
    $handle = $shell.BeginInvoke()
    $timer = New-Object Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(150)
    $script:UpdateJob = @{ Shell = $shell; Handle = $handle; Timer = $timer; Then = $Then }
    $timer.Add_Tick({
        Invoke-Guarded {
            $job = $script:UpdateJob
            if (-not $job -or -not $job.Handle.IsCompleted) { return }
            $job.Timer.Stop()
            $script:UpdateJob = $null
            $result = $null
            $state = 'failed'
            try { $result = @($job.Shell.EndInvoke($job.Handle))[0] } catch {}
            if (-not $job.Shell.HadErrors -and $result -is [hashtable]) {
                if ($result.Version) {
                    $script:Update = [pscustomobject]$result
                    $state = 'found'
                } else {
                    $script:Update = $null
                    $state = 'none'
                }
                Set-DebloaterKnownUpdate $script:Update
                $script:UpdateChecked = (Get-Date).ToString('s')
                Save-UiSettings
            }
            $job.Shell.Dispose()
            Update-UpdatePill
            if ($job.Then) { & $job.Then $state }
        }
    })
    $timer.Start()
}

# A few words about a release, from the notes written for it: the first sentence of
# each of the first points, for as long as they fit on two lines.
function Get-UpdateSummary {
    param($Update)
    $text = ''
    foreach ($line in ([string]$Update.Notes -split "`n")) {
        $plain = ($line -replace '^[\s#>*+-]+', '' -replace '[*_`]', '' -replace '\[([^\]]*)\]\([^)]*\)', '$1').Trim()
        if (-not $plain) { continue }
        $end = $plain.IndexOf('. ')
        if ($end -gt 0) { $plain = $plain.Substring(0, $end) }
        $plain = $plain.TrimEnd('.', ':') + '.'
        if ($text -and ($text.Length + $plain.Length) -gt 150) { break }
        if ($text) { $text += ' ' }
        $text += $plain
    }
    if (-not $text) { return (T 'update.sub.none') }
    if ($text.Length -gt 170) { $text = $text.Substring(0, 167).TrimEnd() + '...' }
    return $text
}
# The small print under the rows. When there is none, its line goes too and the
# buttons keep their distance themselves.
function Set-ConfirmFine {
    param([string]$Text)
    $ui = $script:Ui
    $ui.ConfirmFine.Text = $Text
    if ($Text) {
        $ui.ConfirmFine.Visibility = 'Visible'
        $ui.ConfirmButtons.Margin = New-Object Windows.Thickness(0)
    } else {
        $ui.ConfirmFine.Visibility = 'Collapsed'
        $ui.ConfirmButtons.Margin = New-Object Windows.Thickness(0, 18, 0, 0)
    }
}

# The sheet goes back to its plain form: no label above, no bar, nothing to type or
# switch, two buttons.
function Reset-ConfirmSheet {
    $ui = $script:Ui
    $ui.ConfirmFine.Visibility = 'Visible'
    $ui.ConfirmButtons.Margin = New-Object Windows.Thickness(0)
    $ui.ConfirmEyebrow.Visibility = 'Collapsed'
    $ui.ConfirmMeter.Visibility = 'Collapsed'
    $ui.BtnConfirmMore.Visibility = 'Collapsed'
    $ui.ConfirmCard.Visibility = 'Visible'
    $ui.ConfirmButtons.Visibility = 'Visible'
    $ui.BtnConfirmGo.Visibility = 'Visible'
    $ui.BtnConfirmGo.IsEnabled = $true
    $ui.ConfirmField.Visibility = 'Collapsed'
    $ui.ConfirmSwitchCard.Visibility = 'Collapsed'
    $ui.BtnConfirmAside.Visibility = 'Collapsed'
}

# The same sheet, offering the newer version. A copy the installer put in place can
# update itself; one that was only unpacked is pointed at the release page.
function Show-UpdateSheet {
    param($Installed = $null)
    $update = $script:Update
    if (-not $update -or $script:Mode -ne 'browse') { return }
    if ($null -eq $Installed) { $Installed = Test-DebloaterInstalled }
    # A release whose feed names no signed installer cannot be put in place from here,
    # so it is offered the way it is to an unpacked copy: on its page.
    if (-not $update.SetupUrl -or -not $update.Signature) { $Installed = $false }
    $script:Mode = 'confirm'
    $script:ConfirmAction = @{ Kind = 'update'; Installed = [bool]$Installed }
    Set-NavEnabled $false
    $ui = $script:Ui
    Reset-ConfirmSheet

    $lines = @()
    if ($Installed) {
        $download = T 'update.row.download.nosize'
        if ([int64]$update.SetupSize -gt 0) { $download = T 'update.row.download' (Format-DebloaterSize ([int64]$update.SetupSize)) }
        $lines += , @($download, (T 'update.row.download.note'), 0xE896)
        $lines += , @((T 'update.row.restart'), (T 'update.row.restart.note'), 0xE72C)
    } else {
        $lines += , @((T 'update.row.portable'), (T 'update.row.portable.note'), 0xE896)
    }
    $rows = New-Collection
    foreach ($entry in $lines) {
        $row = New-Object Debloater.Ui.SummaryVm
        $row.Glyph = Glyph $entry[2]
        $row.Text = $entry[0]
        $row.Note = $entry[1]
        $rows.Add($row)
    }
    $ui.ConfirmRows.ItemsSource = $rows
    $ui.ConfirmEyebrow.Text = Format-Caps (T 'update.eyebrow' (Get-DebloaterVersion), $update.Version)
    $ui.ConfirmEyebrow.Visibility = 'Visible'
    $ui.ConfirmTitle.Text = T 'update.title' $update.Version
    $ui.ConfirmSub.Text = Get-UpdateSummary $update
    Set-ConfirmFine ''
    $ui.BtnConfirmCancel.Content = T 'update.btn.later'
    $ui.BtnConfirmMore.Content = T 'update.btn.notes'
    $ui.BtnConfirmMore.Visibility = 'Visible'
    if ($Installed) { $ui.BtnConfirmGo.Content = T 'update.btn.now' } else { $ui.BtnConfirmGo.Content = T 'update.btn.get' }
    Open-ConfirmSheet
}

# The page of the release on GitHub. The address comes from GitHub's answer, so it is
# only opened when it really is a page of this project.
function Open-UpdatePage {
    $page = ''
    if ($script:Update) { $page = [string]$script:Update.Page }
    if (-not $page.StartsWith($script:RepoUrl + '/', [StringComparison]::OrdinalIgnoreCase)) { $page = $script:RepoUrl + '/releases/latest' }
    Start-Process $page
}

# The sheet while the installer is fetched: a bar in place of the rows and the buttons.
function Show-UpdateWorking {
    $ui = $script:Ui
    $script:ConfirmAction = @{ Kind = 'update-working' }
    $ui.ConfirmCard.Visibility = 'Collapsed'
    $ui.ConfirmButtons.Visibility = 'Collapsed'
    $ui.ConfirmMeter.Value = 0
    $ui.ConfirmMeter.Visibility = 'Visible'
    $ui.ConfirmTitle.Text = T 'update.work.download'
    $ui.ConfirmSub.Text = ' '
    Set-ConfirmFine (T 'update.work.fine')
}

function Set-UpdateProgress {
    param([int64]$Done, [int64]$Total, [string]$Stage)
    $ui = $script:Ui
    if ($Stage -eq 'check') {
        $ui.ConfirmTitle.Text = T 'update.work.check'
        $ui.ConfirmMeter.Value = 1
        return
    }
    if ($Total -le 0) { return }
    # As doubles on purpose: handed a whole number and a fraction, PowerShell rounds the
    # fraction to a whole number first, and the bar would stand at full from the start.
    $ui.ConfirmMeter.Value = [Math]::Min([double]1, [double]$Done / [double]$Total)
    $ui.ConfirmSub.Text = T 'update.work.progress' (Format-DebloaterSize $Done), (Format-DebloaterSize $Total)
}

function Show-UpdateFailed {
    param([string]$Message)
    $ui = $script:Ui
    $script:ConfirmAction = @{ Kind = 'update-failed' }
    $ui.ConfirmMeter.Visibility = 'Collapsed'
    $ui.ConfirmCard.Visibility = 'Collapsed'
    $ui.ConfirmTitle.Text = T 'update.fail.title'
    $ui.ConfirmSub.Text = $Message
    Set-ConfirmFine ''
    $ui.ConfirmButtons.Visibility = 'Visible'
    $ui.BtnConfirmCancel.Content = T 'update.btn.later'
    $ui.BtnConfirmMore.Visibility = 'Visible'
    $ui.BtnConfirmGo.Visibility = 'Collapsed'
    [void]$ui.BtnConfirmCancel.Focus()
}

# Update now: fetch the installer on another thread, check it, hand over to it and
# close. The installer waits for this window to be gone before it touches a file.
function Start-UpdateInstall {
    $update = $script:Update
    $action = $script:ConfirmAction
    if (-not $update -or -not $action -or $action.Kind -ne 'update') { return }
    if (-not $action.Installed) {
        Open-UpdatePage
        Hide-Confirm
        return
    }
    Show-UpdateWorking

    $progress = [hashtable]::Synchronized(@{ Done = [int64]0; Total = [int64]$update.SetupSize; Stage = 'download' })
    $wanted = @{}
    foreach ($property in $update.PSObject.Properties) { $wanted[$property.Name] = $property.Value }
    $shell = [powershell]::Create()
    [void]$shell.AddScript({
        param($ModulePath, $Lang, $Update, $Progress)
        Import-Module $ModulePath -Force
        Initialize-DebloaterLanguage $Lang
        Save-DebloaterUpdate -Update ([pscustomobject]$Update) -Progress $Progress
    }.ToString()).AddArgument((Join-Path $PSScriptRoot 'Debloater.Engine.psm1')).AddArgument((Get-DebloaterLanguage)).AddArgument($wanted).AddArgument($progress)
    $handle = $shell.BeginInvoke()
    $timer = New-Object Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(60)
    $script:UpdateWork = @{ Shell = $shell; Handle = $handle; Timer = $timer; Progress = $progress }
    $timer.Add_Tick({
        Invoke-Guarded {
            $work = $script:UpdateWork
            if (-not $work) { return }
            Set-UpdateProgress ([int64]$work.Progress.Done) ([int64]$work.Progress.Total) ([string]$work.Progress.Stage)
            if (-not $work.Handle.IsCompleted) { return }
            $work.Timer.Stop()
            $script:UpdateWork = $null
            $file = ''
            $problem = ''
            try { $file = [string]@($work.Shell.EndInvoke($work.Handle))[-1] }
            catch {
                $problem = $_.Exception.Message
                if ($_.Exception.InnerException) { $problem = $_.Exception.InnerException.Message }
            }
            $work.Shell.Dispose()
            if ($problem -or -not $file -or -not (Test-Path -LiteralPath $file)) {
                if (-not $problem) { $problem = T 'update.fail.network' }
                Show-UpdateFailed $problem
                return
            }
            $script:Ui.ConfirmTitle.Text = T 'update.work.install'
            $script:Ui.ConfirmMeter.Value = 1
            Start-DebloaterUpdate $file
            # A moment for the last words to be read, then the window makes way.
            $closing = New-Object Windows.Threading.DispatcherTimer
            $closing.Interval = [TimeSpan]::FromMilliseconds(500)
            $closing.Add_Tick({ param($s, $e) $s.Stop(); $script:Window.Close() })
            $closing.Start()
        }
    })
    $timer.Start()
}

# The rows about updates on the Settings page.
function Update-UpdateSettings {
    param([string]$State)
    $ui = $script:Ui
    $ui.UpdateSwitch.Content = T 'settings.updates'
    $ui.UpdateSwitch.IsChecked = [bool]$script:UpdatesOn
    $ui.LinkUpdate.Content = T 'settings.updates.check'
    # A dry run and a demo stay off the internet, so there is nothing to press there.
    $ui.LinkUpdate.IsEnabled = ((Test-UpdateAllowed) -and $State -ne 'checking')
    $text = ''
    switch ($State) {
        'checking' { $text = T 'settings.updates.checking' }
        'failed'   { $text = T 'settings.updates.failed' }
        'none'     { $text = T 'settings.updates.none' }
    }
    if ($State -ne 'checking' -and $State -ne 'failed' -and $script:Update) { $text = T 'settings.updates.found' $script:Update.Version }
    $ui.UpdateStatus.Text = $text
}

# ================================================================ Keys

function Invoke-KeyDown {
    param($e)
    # While a tile is open, Esc and Enter close it and nothing else is a shortcut.
    if ($script:DetailOpen) {
        if ($e.Key -in 'Escape', 'Return') { Hide-Detail; $e.Handled = $true }
        return
    }
    # The proof list has buttons of its own, which Enter presses. Esc closes it.
    if ($script:ProofOpen) {
        if ($e.Key -eq 'Escape') { Hide-Proof; $e.Handled = $true }
        return
    }
    $control = ([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Control) -ne 0
    $typing = ([Windows.Input.Keyboard]::FocusedElement -is [Windows.Controls.TextBox])
    $onArea = ($script:CategoryIds -contains $script:CurrentPage)
    if ($control -and $e.Key -eq 'Return') {
        # Ctrl+Enter is always the main action of the screen you are on.
        if ($script:Mode -eq 'browse' -and @(Get-SelectedIds).Count -gt 0 -and ($onArea -or $script:CurrentPage -eq 'home')) { Show-Confirm }
        elseif ($script:Mode -eq 'confirm') { Invoke-ConfirmGo }
        elseif ($script:Mode -eq 'result') { Exit-ToBrowse }
        $e.Handled = $true
    } elseif ($e.Key -eq 'Return' -and $script:Mode -eq 'confirm' -and $typing) {
        # Enter on the line where a name is typed is the sheet's own button.
        Invoke-ConfirmGo
        $e.Handled = $true
    } elseif ($control -and $e.Key -eq 'R' -and $script:Mode -eq 'browse') {
        Hide-PickMenu
        Reset-ToRecommended
        $e.Handled = $true
    } elseif ($control -and $e.Key -eq 'A' -and $script:Mode -eq 'browse' -and -not $typing -and $onArea) {
        Set-ItemsSelected @(Get-TodoItems $script:CurrentPage) $true
        $e.Handled = $true
    } elseif ($control -and $e.Key -eq 'F' -and $script:Mode -eq 'browse' -and $onArea -and $script:Ui.ListTools.Visibility -eq 'Visible') {
        [void]$script:Ui.SearchBox.Focus()
        $script:Ui.SearchBox.SelectAll()
        $e.Handled = $true
    } elseif ($e.Key -eq 'Escape') {
        if ($script:PickOpen) { Hide-PickMenu; $e.Handled = $true }
        elseif ($script:Mode -eq 'confirm') { Hide-Confirm; $e.Handled = $true }
        elseif ($typing -and $script:Ui.SearchBox.Text) { $script:Ui.SearchBox.Text = ''; $e.Handled = $true }
        elseif ($script:Mode -eq 'browse' -and $script:CurrentPage -ne 'home') { Show-Page 'home'; $e.Handled = $true }
    }
}

# ================================================================ Self-test (dry run only)

# Puts a picture of the window on a see-through ground with the rounded corners and the
# shadow Windows 11 gives a window, which is how it looks on a desktop and what makes
# it sit well on a page. The shadow is a layer of its own behind the picture, so the
# picture itself stays sharp.
function ConvertTo-FramedPicture {
    param($Bitmap, [double]$Width, [double]$Height, [double]$Scale)
    $margin = 48
    $radius = New-Object Windows.CornerRadius(10)
    $holder = New-Object Windows.Controls.Grid
    $holder.Width = $Width + 2 * $margin
    $holder.Height = $Height + 2 * $margin

    $shadow = New-Object Windows.Controls.Border
    $shadow.Margin = New-Object Windows.Thickness($margin)
    $shadow.CornerRadius = $radius
    $shadow.Background = [Windows.Media.Brushes]::Black
    $cast = New-Object Windows.Media.Effects.DropShadowEffect
    $cast.BlurRadius = 44; $cast.ShadowDepth = 14; $cast.Direction = 270; $cast.Opacity = 0.5; $cast.Color = [Windows.Media.Colors]::Black
    $shadow.Effect = $cast
    [void]$holder.Children.Add($shadow)

    $face = New-Object Windows.Controls.Border
    $face.Margin = New-Object Windows.Thickness($margin)
    $face.CornerRadius = $radius
    $face.Background = New-Object Windows.Media.ImageBrush($Bitmap)
    $face.BorderBrush = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(0x30, 0xFF, 0xFF, 0xFF))
    $face.BorderThickness = New-Object Windows.Thickness(1)
    [void]$holder.Children.Add($face)

    $size = New-Object Windows.Size($holder.Width, $holder.Height)
    $holder.Measure($size)
    $holder.Arrange((New-Object Windows.Rect($size)))
    $holder.UpdateLayout()
    $framed = New-Object Windows.Media.Imaging.RenderTargetBitmap([int]($holder.Width * $Scale), [int]($holder.Height * $Scale), (96 * $Scale), (96 * $Scale), [Windows.Media.PixelFormats]::Pbgra32)
    $framed.Render($holder)
    return $framed
}

# Saves a picture of the window. It waits for whatever is moving to come to rest first;
# -Now takes it as it is, for a picture from the middle of something.
function Save-DebloaterScreenshot {
    param([string]$Path, [switch]$Now)
    # Pictures for the README (DEBLOATER_SHOTS=readme, see scripts\build-pictures.ps1) are
    # of the window as people get it, so the tag that says "Demo" is not in them. The
    # window shows the tag again whenever it changes page, so it is made see-through.
    $forReadme = ($env:DEBLOATER_SHOTS -eq 'readme')
    if ($forReadme) { $script:Ui.ModeRow.Opacity = 0 }
    if ($Now) { Invoke-UiIdle } else { Wait-MotionSettled }
    $root = $script:Window.Content
    # The layout may be drawn larger than it is laid out; the picture is of what is drawn.
    $width = [int][Math]::Ceiling($root.ActualWidth * $script:Zoom)
    $height = [int][Math]::Ceiling($root.ActualHeight * $script:Zoom)
    # They are also drawn at twice the size, so they stay sharp on a dense screen.
    $scale = 1
    if ($forReadme) { $scale = 2 }
    $bitmap = New-Object Windows.Media.Imaging.RenderTargetBitmap(($width * $scale), ($height * $scale), (96 * $scale), (96 * $scale), [Windows.Media.PixelFormats]::Pbgra32)
    $bitmap.Render($root)
    if ($forReadme) { $bitmap = ConvertTo-FramedPicture $bitmap $width $height $scale }
    $encoder = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
    $stream = [IO.File]::Create($Path)
    try { $encoder.Save($stream) } finally { $stream.Dispose() }
    # A walk-through also notes which texts were cut short in this picture.
    if ($null -ne $script:CutTexts) {
        $name = [IO.Path]::GetFileNameWithoutExtension($Path)
        foreach ($text in @(Get-CutTexts)) { if (-not $script:CutTexts.Contains($text)) { $script:CutTexts[$text] = $name } }
    }
}

# The one-line texts on screen that do not fit their place: they end in dots, or their
# end is behind the edge of what holds them. A translation runs longer than the English
# it was made from, and this is where it shows.
function Get-CutTexts {
    $found = New-Object System.Collections.Generic.List[string]
    $stack = New-Object System.Collections.Stack
    $stack.Push($script:Window.Content)
    while ($stack.Count -gt 0) {
        $element = $stack.Pop()
        # What is not shown has nothing cut short, and neither has anything inside it.
        if ($element -is [Windows.UIElement] -and -not $element.IsVisible) { continue }
        if ($element -is [Windows.Controls.TextBlock]) {
            if ($element.TextWrapping -eq 'NoWrap' -and $element.Text -and $element.ActualWidth -gt 0 -and (Test-TextCut $element)) { $found.Add([string]$element.Text) }
            continue
        }
        $count = [Windows.Media.VisualTreeHelper]::GetChildrenCount($element)
        for ($i = 0; $i -lt $count; $i++) { $stack.Push([Windows.Media.VisualTreeHelper]::GetChild($element, $i)) }
    }
    return $found
}

function Test-TextCut {
    param($Block)
    $typeface = New-Object Windows.Media.Typeface($Block.FontFamily, $Block.FontStyle, $Block.FontWeight, $Block.FontStretch)
    # Measured the way the window lays it out: on the screen's own pixels or not, and at
    # the screen's own scale. Otherwise the two widths differ by more than a cut letter.
    $drawn = New-Object Windows.Media.FormattedText([string]$Block.Text, [Globalization.CultureInfo]::InvariantCulture,
        [Windows.FlowDirection]::LeftToRight, $typeface, [double]$Block.FontSize, [Windows.Media.Brushes]::Black, $null,
        [Windows.Media.TextOptions]::GetTextFormattingMode($Block), [Windows.Media.VisualTreeHelper]::GetDpi($Block).PixelsPerDip)
    $needed = $drawn.WidthIncludingTrailingWhitespace
    $sides = $Block.Margin.Left + $Block.Margin.Right
    # The room it was given is the smaller of what it took and what its place allows: a
    # text can be measured at full length and then be handed less. Half a pixel is
    # allowed for, because sizes are rounded to whole pixels on the way.
    $room = $Block.ActualWidth
    $slot = [Windows.Controls.Primitives.LayoutInformation]::GetLayoutSlot($Block).Width - $sides
    if ($slot -lt $room) { $room = $slot }
    if ($needed -gt ($room + 0.5)) { return $true }
    # A text that ends in dots when it is too long does so for a fraction of a pixel, and
    # then the width it was offered decides, not the rounded one it ended up with. Windows
    # keeps that width to itself, so it is asked for the long way round.
    if ($Block.TextTrimming -ne 'None') {
        if ($null -eq $script:OfferedSize) { $script:OfferedSize = [Windows.UIElement].GetProperty('PreviousConstraint', [Reflection.BindingFlags]'Instance, NonPublic') }
        if ($script:OfferedSize) {
            $offered = $script:OfferedSize.GetValue($Block, $null).Width - $sides
            if ($needed -gt ($offered + 0.01)) { return $true }
        }
    }
    # It fits its own place, but something around it may still end before the text does.
    $parent = [Windows.Media.VisualTreeHelper]::GetParent($Block)
    while ($parent) {
        if ($parent -is [Windows.FrameworkElement] -and $parent.ActualWidth -gt 0 -and
            ($parent.ClipToBounds -or $parent -is [Windows.Controls.ScrollContentPresenter] -or [Windows.Controls.Primitives.LayoutInformation]::GetLayoutClip($parent))) {
            try {
                $end = $Block.TranslatePoint((New-Object Windows.Point($needed, 0)), $parent).X
                if ($end -gt ($parent.ActualWidth + 0.5)) { return $true }
            } catch {}
        }
        $parent = [Windows.Media.VisualTreeHelper]::GetParent($parent)
    }
    return $false
}

# Keeps the window alive until a condition holds. With -Quiet, running out of time is
# not an error, which makes it a plain pause that still lets animations move.
function Wait-DebloaterUi {
    param([scriptblock]$Until, [int]$TimeoutSeconds = 180, [switch]$Quiet)
    $end = (Get-Date).AddSeconds($TimeoutSeconds)
    while (-not (& $Until)) {
        if ($script:SelfTestError) { throw $script:SelfTestError }
        if ((Get-Date) -gt $end) {
            if ($Quiet) { return }
            throw 'Timed out waiting for the window.'
        }
        Invoke-UiIdle
        Start-Sleep -Milliseconds 40
    }
}

function Invoke-TestClick {
    param($Element)
    $Element.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Invoke-UiIdle
    if ($script:SelfTestError) { throw $script:SelfTestError }
}

# Goes to a page the way a person does: an area through its row on the overview,
# History and Settings through the top bar, the overview through the page's own
# Overview button.
function Select-TestNav {
    param([string]$Id)
    $ui = $script:Ui
    if ($script:CurrentPage -ne 'home' -and $Id -notin 'history', 'settings') {
        $back = $ui.BtnBack
        if ($script:CurrentPage -eq 'history') { $back = $ui.BtnHistoryBack }
        elseif ($script:CurrentPage -eq 'settings') { $back = $ui.BtnSettingsBack }
        Invoke-TestClick $back
        if ($script:CurrentPage -ne 'home') { throw 'The Overview button did not return to the overview.' }
    }
    if ($Id -eq 'history') { Invoke-TestClick $ui.BtnHistory }
    elseif ($Id -eq 'settings') { Invoke-TestClick $ui.BtnSettings }
    elseif ($Id -ne 'home') {
        $card = @(Find-Visuals $ui.HomeCards ([Windows.Controls.Button]) | Where-Object { $_.DataContext.Id -eq $Id })[0]
        if (-not $card) { throw "The overview has no row for $Id." }
        Invoke-TestClick $card
    }
    if ($script:CurrentPage -ne $Id) { throw "Navigation to $Id did not happen." }
}

# Every control of one type below an element, found the way a person's click finds it.
function Find-Visuals {
    param($Parent, [type]$Type)
    $found = @()
    $count = [Windows.Media.VisualTreeHelper]::GetChildrenCount($Parent)
    for ($i = 0; $i -lt $count; $i++) {
        $child = [Windows.Media.VisualTreeHelper]::GetChild($Parent, $i)
        if ($child -is $Type) { $found += $child }
        $found += @(Find-Visuals $child $Type)
    }
    return $found
}

# How many times the window drew itself during a short wait. A mistake in the layout
# file can stop the drawing altogether: nothing moves and nothing new appears, yet no
# error is raised. Zero here is how that gets noticed.
function Get-DrawnFrames {
    param([int]$Milliseconds = 300)
    $script:DrawnFrames = 0
    $handler = [EventHandler] { $script:DrawnFrames++ }
    [Windows.Media.CompositionTarget]::add_Rendering($handler)
    try {
        $clock = [Diagnostics.Stopwatch]::StartNew()
        while ($clock.ElapsedMilliseconds -lt $Milliseconds) { Invoke-UiIdle; Start-Sleep -Milliseconds 20 }
    } finally {
        [Windows.Media.CompositionTarget]::remove_Rendering($handler)
    }
    return $script:DrawnFrames
}

# Puts a control through its visual states. Hover and press effects only play under a
# real pointer, so this is how a mistake in one of them is caught without one.
function Test-VisualStates {
    param($Control, [string[]]$States)
    $name = $Control.GetType().Name
    if ($Control.Name) { $name = $Control.Name }
    # Something that has only just been shown may not have been drawn yet.
    $Control.UpdateLayout()
    foreach ($state in $States) {
        if (-not [Windows.VisualStateManager]::GoToState($Control, $state, $true)) {
            $parts = [Windows.Media.VisualTreeHelper]::GetChildrenCount($Control)
            throw ($name + ' has no visual state called ' + $state + ' (visible: ' + $Control.IsVisible + ', drawn parts: ' + $parts + ', width: ' + [int]$Control.ActualWidth + ')')
        }
        Invoke-UiIdle
        if ($script:SelfTestError) { throw ($name + ' / ' + $state + ': ' + $script:SelfTestError) }
    }
}

# Test aid: carries out an action and, when DEBLOATER_FILM is set, saves a strip of
# pictures taken while it plays, so the movement itself can be looked at. -Around
# films only one element and a little of what surrounds it, at full size.
function Save-DebloaterFilmstrip {
    param([string]$Name, [scriptblock]$Action, [int]$Frames = 6, [int]$Pause = 30, [switch]$Now, $Around, [int]$Columns = 3)
    if (-not $env:DEBLOATER_FILM) { & $Action; return }
    if (-not $Now) { Wait-MotionSettled }
    $root = $script:Window.Content
    $width = [int][Math]::Ceiling($root.ActualWidth * $script:Zoom)
    $height = [int][Math]::Ceiling($root.ActualHeight * $script:Zoom)
    $crop = $null
    if ($Around) {
        $corner = $Around.TranslatePoint((New-Object Windows.Point(0, 0)), $root)
        $left = [Math]::Max(0, [int](($corner.X - 46) * $script:Zoom))
        $top = [Math]::Max(0, [int](($corner.Y - 46) * $script:Zoom))
        $right = [Math]::Min($width, [int](($corner.X + $Around.ActualWidth + 46) * $script:Zoom))
        $bottom = [Math]::Min($height, [int](($corner.Y + $Around.ActualHeight + 46) * $script:Zoom))
        $crop = New-Object Windows.Int32Rect($left, $top, ($right - $left), ($bottom - $top))
    }
    $clock = [Diagnostics.Stopwatch]::StartNew()
    & $Action
    $shots = @()
    $times = @()
    for ($i = 0; $i -lt $Frames; $i++) {
        Invoke-UiIdle
        $bitmap = New-Object Windows.Media.Imaging.RenderTargetBitmap($width, $height, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
        $bitmap.Render($root)
        if ($crop) { $bitmap = New-Object Windows.Media.Imaging.CroppedBitmap($bitmap, $crop) }
        $shots += $bitmap
        $times += [int]$clock.ElapsedMilliseconds
        # Sleeping would stop the clock that animations run on, so wait with the window alive.
        $until = $clock.ElapsedMilliseconds + $Pause
        while ($clock.ElapsedMilliseconds -lt $until) { Invoke-UiIdle; Start-Sleep -Milliseconds 10 }
    }
    $columns = $Columns
    $cellWidth = 570
    if ($crop) { $width = $crop.Width; $height = $crop.Height; $cellWidth = $width }
    $cellHeight = [int]($height * $cellWidth / $width)
    $rows = [int][Math]::Ceiling($Frames / $columns)
    $sheet = New-Object Windows.Media.DrawingVisual
    $dc = $sheet.RenderOpen()
    $dc.DrawRectangle([Windows.Media.Brushes]::Black, $null, (New-Object Windows.Rect(0, 0, ($columns * $cellWidth), ($rows * ($cellHeight + 22)))))
    $typeface = New-Object Windows.Media.Typeface('Segoe UI')
    for ($i = 0; $i -lt $shots.Count; $i++) {
        $x = ($i % $columns) * $cellWidth
        $y = [Math]::Floor($i / $columns) * ($cellHeight + 22)
        $dc.DrawImage($shots[$i], (New-Object Windows.Rect($x, ($y + 22), $cellWidth, $cellHeight)))
        $label = New-Object Windows.Media.FormattedText(([string]$times[$i] + ' ms'), [Globalization.CultureInfo]::InvariantCulture, [Windows.FlowDirection]::LeftToRight, $typeface, 13, [Windows.Media.Brushes]::White)
        $dc.DrawText($label, (New-Object Windows.Point(($x + 8), ($y + 2))))
    }
    $dc.Close()
    $strip = New-Object Windows.Media.Imaging.RenderTargetBitmap(($columns * $cellWidth), ($rows * ($cellHeight + 22)), 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
    $strip.Render($sheet)
    $encoder = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($strip))
    $stream = [IO.File]::Create((Join-Path $script:SelfTestDir ('film-' + $Name + '.png')))
    try { $encoder.Save($stream) } finally { $stream.Dispose() }
}

# Presses Debloat, confirms and waits for the run to end, saving a picture of each
# stage. Leaves the finished lanes on screen and adds what went through to $OkIds.
function Invoke-TestApply {
    param([string]$Dir, [string]$Prefix, [hashtable]$OkIds)
    $ui = $script:Ui
    Save-DebloaterFilmstrip ($Prefix + 'confirm') { Invoke-TestClick $ui.BtnDebloat }
    if ($script:Mode -ne 'confirm') { throw 'Debloat did not ask for confirmation.' }
    Save-DebloaterScreenshot (Join-Path $Dir ($Prefix + 'confirm.png'))
    Save-DebloaterFilmstrip ($Prefix + 'run-start') { Invoke-TestClick $ui.BtnConfirmGo } 9 60
    if ($script:Mode -notin 'progress', 'result') { throw 'Debloat now did not start.' }
    if ($ui.ViewProgress.Visibility -ne 'Visible' -or $script:Lanes.Count -eq 0) { throw 'The run did not show its lanes.' }

    # A picture from the middle of the run, with a lane lit up.
    Wait-DebloaterUi { $script:Mode -eq 'result' -or $script:Run.Finished -ge [Math]::Ceiling($script:Run.Total * 0.45) }
    if ($script:Mode -eq 'progress') {
        if (@($script:Lanes | Where-Object { $_.IsActive }).Count -ne 1) { throw 'No lane was lit up in the middle of the run.' }
        # The overall bar must be part of the way along, not empty and not full.
        if ($script:BarTarget -le 0 -or $script:BarTarget -ge 1) { throw 'The overall bar did not follow the run.' }
        Save-DebloaterScreenshot (Join-Path $Dir ($Prefix + 'progress.png')) -Now
    }
    if ($env:DEBLOATER_FILM) {
        # The last moments of the run and what follows, as a strip of pictures.
        Wait-DebloaterUi { $script:Mode -ne 'progress' -or $script:Run.Finished -ge ($script:Run.Total - 1) }
        Save-DebloaterFilmstrip ($Prefix + 'finish') { } 12 90 -Now
    }
    Wait-DebloaterUi { $script:Mode -eq 'result' }
    foreach ($lane in $script:Lanes) {
        if (-not $lane.IsDone -or $lane.Count -ne $lane.Total) { throw ('The lane ' + $lane.Id + ' did not finish.') }
    }
    if ($ui.ProgressButtons.Visibility -ne 'Visible') { throw 'The finished run did not offer Details and Done.' }
    # Let the ticks finish popping in before the picture.
    Wait-DebloaterUi { $false } 1 -Quiet
    Save-DebloaterScreenshot (Join-Path $Dir ($Prefix + 'progress-done.png'))
    foreach ($step in $script:Steps) { if ($step.Status -eq 'ok') { $OkIds[$step.Id] = $true } }

    # A run that changed something ends with Windows read back, and the proof of it. A
    # dry run changed nothing, so it has no such line.
    if ($script:Demo) {
        if ($ui.ProgressCheck.Visibility -ne 'Visible' -or -not $script:RunCheck) { throw 'The finished run did not say whether its changes are in place.' }
        if ($script:RunCheck.Total -ne $script:Steps.Count -or $script:RunCheck.InPlace -ne $script:RunCheck.Total) { throw 'The finished run counted its changes wrongly.' }
        Test-VisualStates $ui.BtnCheckProof @('MouseOver', 'Pressed', 'MouseOver', 'Normal')
        $lines = Invoke-TestProof $ui.BtnCheckProof
        if ($script:ProofCounts.Ok -ne $lines) { throw 'The proof of a finished run lists changes that are not in place.' }
        if (@($ui.ProofGroups.Items).Count -ne @($script:Lanes).Count) { throw 'The proof of a finished run is not grouped by area.' }
        Save-DebloaterScreenshot (Join-Path $Dir ($Prefix + 'proof-run.png'))
        Invoke-TestClick $ui.BtnProofDone
        if ($script:ProofOpen -or $script:Mode -ne 'result') { throw 'Closing the proof of a run did not return to the finished screen.' }
    } elseif ($ui.ProgressCheck.Visibility -eq 'Visible') {
        throw 'A dry run claims to have read its changes back.'
    }
}

# A run with a step that takes long, and then a worker that goes silent, played from a
# file the way a real worker writes one. The line under the bar names the slow step, a
# note from the worker takes its place, both go when the step ends, and the run does
# not wait for a worker that is lost.
function Invoke-TestSlowStep {
    param([string]$Dir)
    $ui = $script:Ui
    $ids = @($script:Catalog | Where-Object { $_.Page -eq 'apps' } | Select-Object -First 2 | ForEach-Object { $_.Id })
    $file = Join-Path $Dir 'slow-progress.jsonl'
    if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force }
    $keep = @{ Slow = $script:SlowAfter; Silence = $script:WorkerSilence; Applied = $script:LastApplied; Done = @{} }
    if ($script:Demo) { foreach ($id in @($script:DemoDone.Keys)) { $keep.Done[$id] = $true } }
    $script:SlowAfter = 0.4
    try {
        $parts = @{ Admin = @{}; User = @{} }
        foreach ($id in $ids) { $parts.User[$id] = 1 }
        # A made-up report keeps Start-Run from starting a worker of its own.
        Start-Run -RunDir '' -PlanPath '' -Ids $ids -Parts $parts -Undo $false -Reports @(@{ Id = ''; Status = 'beat'; Message = '' })
        $script:Run.Current = New-RunWorker 'User' $null $file 0

        Write-DebloaterProgress $file $ids[0] 'start' ''
        Wait-DebloaterUi { $script:Run.Shown } 20
        $slow = T 'progress.slow' (Get-RunItemTitle $ids[0])
        if ($ui.ProgressNote.Visibility -ne 'Visible' -or [string]$ui.ProgressNote.Text -ne $slow) { throw 'A step that takes long is not named under the bar.' }
        Save-DebloaterScreenshot (Join-Path $Dir 'progress-slow.png') -Now

        # Signs of life change nothing that is shown.
        Write-DebloaterProgress $file $ids[0] 'alive' '' @{ limit = 120 }
        Write-DebloaterProgress $file '' 'beat' ''
        Wait-DebloaterUi { $false } 1 -Quiet
        if ([string]$ui.ProgressNote.Text -ne $slow) { throw 'A sign of life from the worker changed what the run shows.' }
        if ($script:Run.Finished -ne 0 -or $script:Mode -ne 'progress') { throw 'A sign of life from the worker was taken for a finished step.' }

        Write-DebloaterProgress $file $ids[0] 'note' 'Downloading 12 online-only files (1.4 GB)'
        Wait-DebloaterUi { [string]$ui.ProgressNote.Text -like 'Downloading 12*' } 20
        Write-DebloaterProgress $file $ids[0] 'failed' (T 'msg.timeout')
        Wait-DebloaterUi { $script:Run.Finished -eq 1 } 20
        Wait-DebloaterUi { $false } 1 -Quiet
        if ($ui.ProgressNote.Visibility -eq 'Visible') { throw 'The note of a step stayed after the step had ended.' }
        if ((Get-Step $ids[0]).Status -ne 'failed') { throw 'A step that was cut off does not count as failed.' }

        # The second step begins and the worker is never heard from again.
        Write-DebloaterProgress $file $ids[1] 'start' ''
        Wait-DebloaterUi { $script:Run.Running -eq $ids[1] } 20
        $script:WorkerSilence = 1
        Wait-DebloaterUi { $script:Mode -eq 'result' } 60
        if ([string]$script:Run.Problem -ne (T 'progress.worker.failed')) { throw 'A worker that went silent was not reported.' }
        if ((Get-Step $ids[1]).Status -ne 'skipped') { throw 'The step of a worker that went silent does not count as skipped.' }
        if ([string]$ui.ProgressNote.Text -ne (T 'progress.worker.failed')) { throw 'The finished run does not say that its worker was lost.' }
        Invoke-TestClick $ui.BtnProgressDone
        if ($script:Mode -ne 'browse' -or $script:CurrentPage -ne 'home') { throw 'Done did not return to the overview after a run with a lost worker.' }
    } finally {
        $script:SlowAfter = $keep.Slow
        $script:WorkerSilence = $keep.Silence
        # This run was a made-up one: what the window knows about earlier runs is put back.
        $script:LastApplied = $keep.Applied
        if ($script:Demo) { $script:DemoDone = $keep.Done }
    }
}

# Windows may not answer when it is asked which apps are installed. The window then
# goes on with what it knew before, and does not wait for good.
function Invoke-TestStalledScan {
    $before = @{}
    foreach ($item in $script:Catalog) { $before[$item.Id] = [string]$script:State[$item.Id].State }
    $keep = $script:ScanPatience
    $script:ScanPatience = 1
    $script:TestScanReturned = $false
    try {
        Start-StateScan -Stalled { $script:TestScanReturned = $true }
        Wait-DebloaterUi { $script:TestScanReturned } 30
    } finally {
        $script:ScanPatience = $keep
    }
    if ($script:ScanJob) { throw 'A look at the PC that never came back was left waiting.' }
    $changed = @($script:Catalog | Where-Object { [string]$script:State[$_.Id].State -ne $before[$_.Id] } | ForEach-Object { $_.Id })
    if ($changed.Count -gt 0) { throw ('A look at the PC that never came back changed what the window knows: ' + ($changed -join ', ')) }
}

# Opens the proof list with the button given, waits until Windows has been read, and
# returns the number of lines in it.
function Invoke-TestProof {
    param($Button)
    $ui = $script:Ui
    Invoke-TestClick $Button
    if (-not $script:ProofOpen -or $ui.ProofOverlay.Visibility -ne 'Visible') { throw 'The proof list did not open.' }
    Wait-DebloaterUi { $script:ProofCounts } 60
    $ui.ProofGroups.UpdateLayout()
    $lines = 0
    foreach ($group in @($ui.ProofGroups.Items)) {
        if ($group.Lines.Count -eq 0) { throw 'The proof list has a heading with nothing under it.' }
        $lines += $group.Lines.Count
    }
    if ($lines -eq 0 -or $lines -ne $script:ProofCounts.Total) { throw 'The proof list is empty or miscounted.' }
    if (-not $ui.BtnProofCopy.IsEnabled -or -not $ui.BtnProofAgain.IsEnabled) { throw 'The proof list did not finish reading.' }
    if ([string]$ui.ProofRead.Text -eq (Format-Caps (T 'proof.reading'))) { throw 'The proof list does not say when it was read.' }
    return $lines
}

# A line of the open list of selections: 'recommended', 'everything', or 'saved:' and
# a name. With -Edit, the button at its end instead.
function Get-TestPick {
    param([string]$Id, [switch]$Edit)
    $ui = $script:Ui
    $tag = 'pick'
    if ($Edit) { $tag = 'edit' }
    $found = @(@(Find-Visuals $ui.PickBuiltIn ([Windows.Controls.Button])) + @(Find-Visuals $ui.PickSaved ([Windows.Controls.Button])) |
        Where-Object { $_.Tag -eq $tag -and $_.DataContext -and $_.DataContext.Id -eq $Id })
    if (-not $script:PickOpen -or $found.Count -ne 1) { throw ('The list of selections has no line for ' + $Id + '.') }
    return $found[0]
}

# Everything about selections, the way a person would do it: choosing from the list,
# ticking by hand, saving under a name, using a file from another PC, renaming and
# deleting. It ends where it began, with the recommended list in use.
function Invoke-TestSelections {
    param([string]$Dir, [string[]]$Common, [int]$Recommended, [int]$Everything)
    $ui = $script:Ui
    # Whatever was ticked on the way here, the list brings the recommended ones back.
    Invoke-TestClick $ui.BtnSelection
    if (-not $script:PickOpen -or $ui.PickOverlay.Visibility -ne 'Visible') { throw 'The box did not open the list of selections.' }
    if ($ui.PickSavedBlock.Visibility -eq 'Visible') { throw 'The list shows saved selections where there are none.' }
    Invoke-TestClick (Get-TestPick 'recommended')
    if ([string]$ui.BtnSelection.Content -ne (T 'select.recommended') -or @(Get-SelectedIds).Count -ne $Recommended) { throw 'Choosing the recommended list did not tick the recommended changes.' }
    Invoke-TestClick $ui.BtnSelection
    Test-VisualStates (Get-TestPick 'everything') ($Common + 'Disabled' + 'Normal')
    Test-VisualStates $ui.BtnPickSave ($Common + 'Disabled' + 'Normal')
    Invoke-TestClick (Get-TestPick 'everything')
    if ($script:PickOpen) { throw 'Choosing from the list did not close it.' }
    if (@(Get-SelectedIds).Count -ne $Everything) { throw 'Choosing everything did not tick everything.' }
    if ([string]$ui.BtnSelection.Content -ne (T 'select.everything')) { throw 'The box does not name the selection that was chosen.' }
    Save-DebloaterScreenshot (Join-Path $Dir 'home-all.png')

    # Ticked by hand it is the person's own; ticked back, it has its name again.
    $one = @(Get-TodoItems)[0]
    Set-ItemsSelected @($one) $false
    if ($script:Choice.Kind -ne 'custom' -or [string]$ui.BtnSelection.Content -ne (T 'select.custom')) { throw 'Unticking one thing by hand did not make the selection the person''s own.' }
    Set-ItemsSelected @($one) $true
    if ($script:Choice.Kind -ne 'everything') { throw 'Ticking it again did not give the selection its name back.' }

    # Saved under a name: it is in use, and in the list from then on.
    Invoke-TestClick $ui.BtnSelection
    Invoke-TestClick $ui.BtnPickSave
    if ($script:Mode -ne 'confirm' -or $ui.ConfirmField.Visibility -ne 'Visible') { throw 'Saving a selection did not ask for a name.' }
    if ($ui.BtnConfirmGo.IsEnabled) { throw 'A selection could be saved without a name.' }
    $ui.ConfirmField.Text = T 'select.recommended'
    Invoke-UiIdle
    if ($ui.BtnConfirmGo.IsEnabled) { throw 'A selection could be saved under a name the tool uses itself.' }
    $ui.ConfirmField.Text = 'Gaming PC'
    Invoke-UiIdle
    if (-not $ui.BtnConfirmGo.IsEnabled) { throw 'A name that can be used was refused.' }
    Test-VisualStates $ui.ConfirmSwitch ($Common + 'Checked' + 'Unchecked')
    Save-DebloaterScreenshot (Join-Path $Dir 'select-save.png')
    Invoke-TestClick $ui.BtnConfirmGo
    if ($script:Mode -ne 'browse' -or $script:Choice.Kind -ne 'saved' -or [string]$ui.BtnSelection.Content -ne 'Gaming PC') { throw 'Saving did not take the selection into use under its name.' }
    if (@(Get-SelectedIds).Count -ne $Everything) { throw 'Saving a selection changed what is ticked.' }

    # A file from another PC: shown first, with what fits here, then taken into use. For
    # that first look this PC is made to lack three of the things the file lists and to
    # have two of them in place already, the way a real second PC would.
    $file = Join-Path $Dir 'laptop.debloat.json'
    $some = @(Get-TodoItems | Select-Object -First 10 | ForEach-Object { $_.Id })
    Export-DebloaterSelection -Name "Mum's laptop" -Ids $some -Path $file
    $away = @()
    $inPlace = @()
    if ($some.Count -eq 10) { $away = @($some[5..7]); $inPlace = @($some[8..9]) }
    $real = @{}
    foreach ($id in ($away + $inPlace)) { $real[$id] = $script:State[$id] }
    try {
        foreach ($id in $away) { $script:State[$id] = [pscustomobject]@{ State = 'absent' } }
        foreach ($id in $inPlace) { $script:State[$id] = [pscustomobject]@{ State = 'done' } }
        Open-SelectionFile $file
        if ($script:Mode -ne 'confirm' -or $ui.ConfirmRows.Items.Count -lt 1) { throw 'A selection file was not laid out before it was used.' }
        if ($away.Count -gt 0) {
            $why = (TN 'select.use.left.missing' $away.Count) + ', ' + (TN 'select.use.left.done' $inPlace.Count) + '.'
            if ($ui.ConfirmRows.Items.Count -ne 2 -or [string]$ui.ConfirmRows.Items[1].Note -ne $why) { throw 'The sheet did not say what a selection file leaves out here, and why.' }
        }
        Save-DebloaterScreenshot (Join-Path $Dir 'select-use.png')
        Invoke-TestClick $ui.BtnConfirmCancel
    } finally {
        foreach ($id in @($real.Keys)) { $script:State[$id] = $real[$id] }
    }
    if ($script:Choice.Name -ne 'Gaming PC' -or @(Get-SavedSelections).Count -ne 1) { throw 'Cancel did not leave things as they were.' }
    Open-SelectionFile $file
    Invoke-TestClick $ui.BtnConfirmGo
    if ($script:Mode -ne 'browse' -or $script:Choice.Name -ne "Mum's laptop") { throw 'A selection file was not taken into use.' }
    if (@(Get-SelectedIds).Count -ne $some.Count) { throw 'Using a selection file did not tick what it lists, and only that.' }
    [IO.File]::WriteAllText($file, '{ "kind": "something else" }')
    Open-SelectionFile $file
    if ($script:Mode -ne 'confirm' -or $ui.BtnConfirmGo.Visibility -eq 'Visible') { throw 'A file that is no selection was not refused.' }
    Save-DebloaterScreenshot (Join-Path $Dir 'select-problem.png')
    Invoke-TestClick $ui.BtnConfirmCancel
    if ($script:Mode -ne 'browse' -or $script:Choice.Name -ne "Mum's laptop") { throw 'A refused file changed the selection.' }

    # The list with both in it, and the sheet of a saved one: a new name, then gone.
    Invoke-TestClick $ui.BtnSelection
    if ($ui.PickSaved.Items.Count -ne 2) { throw 'The list does not show the two saved selections.' }
    Test-VisualStates (Get-TestPick "saved:Mum's laptop" -Edit) $Common
    Save-DebloaterScreenshot (Join-Path $Dir 'select-list.png')
    Invoke-TestClick (Get-TestPick "saved:Mum's laptop" -Edit)
    if ($script:PickOpen -or $script:Mode -ne 'confirm' -or $ui.BtnConfirmAside.Visibility -ne 'Visible') { throw 'The button of a saved selection did not open its sheet.' }
    Test-VisualStates $ui.BtnConfirmAside $Common
    Save-DebloaterScreenshot (Join-Path $Dir 'select-edit.png')
    $ui.ConfirmField.Text = 'Gaming PC'
    Invoke-UiIdle
    if ($ui.BtnConfirmGo.IsEnabled) { throw 'Two saved selections could be given the same name.' }
    $ui.ConfirmField.Text = 'Laptop'
    Invoke-UiIdle
    Invoke-TestClick $ui.BtnConfirmGo
    if ($script:Mode -ne 'browse' -or $script:Choice.Name -ne 'Laptop' -or [string]$ui.BtnSelection.Content -ne 'Laptop') { throw 'Renaming the selection in use did not rename it on the overview.' }
    Invoke-TestClick $ui.BtnSelection
    Invoke-TestClick (Get-TestPick 'saved:Laptop' -Edit)
    Invoke-TestClick $ui.BtnConfirmAside
    if ($script:Mode -ne 'confirm' -or @(Get-SavedSelections).Count -ne 2) { throw 'Delete did not ask once more.' }
    Invoke-TestClick $ui.BtnConfirmAside
    if ($script:Mode -ne 'browse' -or @(Get-SavedSelections).Count -ne 1) { throw 'Delete did not delete the selection.' }
    if ($script:Choice.Kind -ne 'custom' -or @(Get-SelectedIds).Count -ne $some.Count) { throw 'Deleting the selection in use changed what is ticked.' }

    # Escape and a press beside the list both close it; then back to the start.
    Invoke-TestClick $ui.BtnSelection
    Hide-PickMenu
    if ($ui.PickOverlay.Visibility -eq 'Visible') { throw 'The list of selections did not close.' }
    Invoke-TestClick $ui.BtnSelection
    Invoke-TestClick (Get-TestPick 'saved:Gaming PC')
    if (@(Get-SelectedIds).Count -ne $Everything) { throw 'Choosing a saved selection did not tick what it holds.' }
    Invoke-TestClick $ui.BtnSelection
    Invoke-TestClick (Get-TestPick 'recommended')
    if (@(Get-SelectedIds).Count -ne $Recommended -or @(Get-SelectedIds | Where-Object { -not $script:ById[$_].Recommended }).Count -ne 0) { throw 'Choosing the recommended list did not go back to the recommended changes.' }
}

# Walks through the whole window without changing anything and saves a screenshot of
# each stage. It raises the same click and selection events a person would, so the
# real handlers run. Used by test\Run-Tests.ps1 and to make the pictures in the README.
function Invoke-DebloaterSelfTest {
    $dir = $script:SelfTestDir
    [void](New-Item -ItemType Directory -Force -Path $dir)
    $report = [ordered]@{ ok = $false; error = ''; done = 0; failed = 0; skipped = 0; undone = 0; finishedHome = $false; failures = @() }
    $ui = $script:Ui
    # Text that was cut short, and the first picture it was cut short in.
    $script:CutTexts = New-Object System.Collections.Specialized.OrderedDictionary
    try {
        if ((Get-DrawnFrames) -eq 0) { throw 'The window is not drawing itself: nothing would move or update.' }

        # The window opens with exactly the recommended changes ticked.
        $recommended = @(Get-TodoItems | Where-Object { $_.Recommended }).Count
        if (@(Get-SelectedIds).Count -ne $recommended) { throw 'The recommended changes were not ticked on opening.' }
        Save-DebloaterScreenshot (Join-Path $dir 'home.png')

        # Hover, press and the other visual states of everything on the overview.
        $common = @('MouseOver', 'Pressed', 'MouseOver', 'Normal')
        # On a PC with nothing recommended left, a tick stands where the button would be.
        if ($ui.BtnDebloat.IsVisible) {
            # One full turn of the light around the button, when filming.
            Save-DebloaterFilmstrip 'button' { } 12 400 -Now -Around $ui.BtnDebloat -Columns 6
            Test-VisualStates $ui.BtnDebloat ($common + 'Disabled' + 'Normal')
        }
        Test-VisualStates $ui.BtnHistory ($common + 'Disabled' + 'Normal')
        Test-VisualStates $ui.BtnMin $common
        Test-VisualStates $ui.BtnClose $common
        foreach ($button in @(Find-Visuals $ui.HomeCards ([Windows.Controls.Button]))) { Test-VisualStates $button $common }
        if ($ui.SelectionRow.Visibility -eq 'Visible') { Test-VisualStates $ui.BtnSelection ($common + 'Disabled' + 'Normal') }

        # Every area, opened from its row.
        foreach ($page in 'apps', 'ads', 'privacy', 'edge', 'look', 'onedrive') {
            Select-TestNav $page
            Save-DebloaterScreenshot (Join-Path $dir ('page-' + $page + '.png'))
        }

        # A page of tiles: a tile's tick stands for all the changes behind it, its arrow
        # opens them in a sheet, and there each can be unticked on its own.
        Select-TestNav 'privacy'
        if ($ui.TileArea.Visibility -ne 'Visible' -or $ui.ListTools.Visibility -eq 'Visible') { throw 'The Privacy page did not come up as tiles.' }
        $ui.TileGroups.UpdateLayout()
        $pageBefore = @(Get-SelectedIds | Where-Object { $script:ById[$_].Page -eq 'privacy' })
        # The fullest tile of the first level.
        $tileVm = @(@($ui.TileGroups.Items)[0].Items | Where-Object { $_.Parts.Count -gt 1 } | Sort-Object { $_.Parts.Count } -Descending) | Select-Object -First 1
        if (-not $tileVm) { throw 'The Privacy page has no tile that holds several changes.' }
        if (-not $tileVm.Icon) { throw 'A tile has no picture.' }
        $tile = @(Find-Visuals $ui.TileGroups ([Windows.Controls.CheckBox]) | Where-Object { $_.DataContext.Id -eq $tileVm.Id }) | Select-Object -First 1
        if (-not $tile) { throw 'A tile that holds several changes is not on the page.' }
        $partIds = @($tileVm.Parts | ForEach-Object { $_.Id })
        $tile.IsChecked = $false
        Invoke-UiIdle
        if (@($partIds | Where-Object { $script:Selected[$_] }).Count -ne 0) { throw 'Unticking a tile left some of its changes ticked.' }
        $tile.IsChecked = $true
        Invoke-UiIdle
        if (@($partIds | Where-Object { $script:Selected[$_] }).Count -ne $partIds.Count) { throw 'Ticking a tile did not tick all of its changes.' }
        # A tile with a change that is back on says that instead.
        if (-not $tileVm.HasFlag -and $tileVm.StatusText -ne $tileVm.OutText) { throw 'A ticked tile does not say what ticking it comes to.' }
        Test-VisualStates $tile ($common + 'Unchecked' + 'Indeterminate' + 'Checked')
        Save-DebloaterScreenshot (Join-Path $dir 'tiles.png')

        # The arrow opens the sheet, and that changes no tick.
        $arrow = @(Find-Visuals $tile ([Windows.Controls.Button]) | Where-Object { [string]$_.Tag -eq 'open' }) | Select-Object -First 1
        if (-not $arrow) { throw 'A tile has no arrow to open it.' }
        Test-VisualStates $arrow $common
        Invoke-TestClick $arrow
        if (-not $script:DetailOpen -or $ui.DetailOverlay.Visibility -ne 'Visible') { throw 'The arrow on a tile did not open its changes.' }
        if (@($partIds | Where-Object { $script:Selected[$_] }).Count -ne $partIds.Count) { throw 'Opening a tile changed its ticks.' }
        $ui.DetailParts.UpdateLayout()
        $partBox = @(Find-Visuals $ui.DetailParts ([Windows.Controls.CheckBox]) | Where-Object { $_.DataContext.Id -eq $partIds[0] }) | Select-Object -First 1
        if (-not $partBox) { throw 'The sheet does not list the changes of its tile.' }
        $partBox.IsChecked = $false
        Invoke-UiIdle
        if ($script:Selected[$partIds[0]]) { throw 'Unticking one change in the sheet did not untick it.' }
        if (@($partIds | Where-Object { $script:Selected[$_] }).Count -ne ($partIds.Count - 1)) { throw 'Unticking one change in the sheet changed the others.' }
        if ($null -ne $tile.IsChecked) { throw 'A tile with one change unticked does not show the in-between tick.' }
        if (-not $tileVm.HasFlag -and $tileVm.StatusText -eq $tileVm.OutText) { throw 'A tile with one change unticked does not say how many are ticked.' }
        Test-VisualStates $partBox ($common + 'Checked' + 'Unchecked')
        Test-VisualStates $ui.BtnDetailDone $common
        Save-DebloaterScreenshot (Join-Path $dir 'detail.png')
        Invoke-TestClick $ui.BtnDetailDone
        if ($script:DetailOpen) { throw 'Done did not close the sheet.' }

        # Every other tile opens too, each into a picture of its own, so a text that is
        # too long for its sheet in some language gets noticed.
        foreach ($other in @(Find-Visuals $ui.TileGroups ([Windows.Controls.CheckBox]) | Where-Object { $_.DataContext.Id -ne $tileVm.Id })) {
            $arrow = @(Find-Visuals $other ([Windows.Controls.Button]) | Where-Object { [string]$_.Tag -eq 'open' }) | Select-Object -First 1
            if (-not $arrow) { continue }
            Invoke-TestClick $arrow
            if (-not $script:DetailOpen) { throw ('The tile ' + $other.DataContext.Id + ' did not open.') }
            $ui.DetailParts.UpdateLayout()
            Save-DebloaterScreenshot (Join-Path $dir ('detail-' + (([string]$other.DataContext.Id) -replace '[^a-z0-9]+', '-') + '.png'))
            Invoke-TestClick $ui.BtnDetailDone
            if ($script:DetailOpen) { throw ('The sheet of the tile ' + $other.DataContext.Id + ' did not close.') }
        }

        # A tile with a change that is in place already lists it too, with a green tick.
        # A demo has none: everything there is still to do.
        $mixed = @(Find-Visuals $ui.TileGroups ([Windows.Controls.CheckBox]) | Where-Object { $_.DataContext.DoneParts.Count -gt 0 -and $_.DataContext.Parts.Count -gt 0 }) | Select-Object -First 1
        if ($mixed) {
            $arrow = @(Find-Visuals $mixed ([Windows.Controls.Button]) | Where-Object { [string]$_.Tag -eq 'open' }) | Select-Object -First 1
            Invoke-TestClick $arrow
            if ($ui.DetailParts.Items.Count -ne ($mixed.DataContext.Parts.Count + $mixed.DataContext.DoneParts.Count)) { throw 'The sheet does not list the changes that are in place already.' }
            Save-DebloaterScreenshot (Join-Path $dir 'detail-done.png')
            Invoke-TestClick $ui.BtnDetailDone
        }

        # Clear and Select all on a page of tiles.
        Invoke-TestClick $ui.BtnTilesNone
        if (@(Get-SelectedIds | Where-Object { $script:ById[$_].Page -eq 'privacy' }).Count -ne 0) { throw 'Clear did not untick the tiles.' }
        if ($tile.IsChecked -ne $false) { throw 'Clear did not untick a tile on screen.' }
        Invoke-TestClick $ui.BtnTilesAll
        if (@(Get-SelectedIds | Where-Object { $script:ById[$_].Page -eq 'privacy' }).Count -ne @(Get-TodoItems 'privacy').Count) { throw 'Select all picked the wrong number of changes on the tiles.' }
        # Back to how the page was.
        Set-ItemsSelected @(Get-TodoItems 'privacy') $false
        Set-ItemsSelected @($pageBefore | ForEach-Object { $script:ById[$_] }) $true

        # The proof list of an area: every change with what Windows says about it now.
        Test-VisualStates $ui.BtnTilesProof $common
        $proofLines = Invoke-TestProof $ui.BtnTilesProof
        $onPage = @($script:Catalog | Where-Object { $_.Page -eq 'privacy' -and $script:State[$_.Id].State -in 'todo', 'done' })
        if ($proofLines -ne $onPage.Count) { throw 'The proof list of Privacy does not have a line for each of its changes.' }
        # Each line agrees with the page behind it, which was read when the window opened.
        if ($script:ProofCounts.Ok -ne @($onPage | Where-Object { $script:State[$_.Id].State -eq 'done' }).Count) { throw 'The proof list and the page disagree about what is in place.' }
        if (@($ui.ProofGroups.Items | Where-Object { -not $_.HasIcon }).Count -ne 0) { throw 'A heading of the proof list has no picture.' }
        if (@($ui.ProofGroups.Items).Count -ne @($onPage | ForEach-Object { $_.Row } | Select-Object -Unique).Count) { throw 'The proof list of Privacy is not grouped by tile.' }
        if (-not ([string]$ui.ProofTitle.Text).Contains((T 'nav.privacy'))) { throw 'The proof list does not name its area.' }
        # "Copy as text" holds every line. A self-test leaves the real clipboard alone.
        Invoke-TestClick $ui.BtnProofCopy
        $copied = @(([string]$script:ProofCopied) -split "`r`n")
        if (@($copied | Where-Object { $_ -match '^\[[ x]\] ' }).Count -ne $proofLines) { throw 'The copied proof does not hold a line for each change.' }
        if ($copied -notcontains [string]$ui.ProofTitle.Text) { throw 'The copied proof does not say what it is the proof of.' }
        if ([string]$ui.BtnProofCopy.Content -ne (T 'proof.copied')) { throw 'Copy as text did not say that it copied.' }
        # "Check again" reads Windows once more.
        $script:ProofCounts = $null
        Invoke-TestClick $ui.BtnProofAgain
        Wait-DebloaterUi { $script:ProofCounts } 60
        if ($script:ProofCounts.Total -ne $proofLines) { throw 'Check again came back with a different list.' }
        Test-VisualStates $ui.BtnProofCopy ($common + 'Disabled' + 'Normal')
        Test-VisualStates $ui.BtnProofAgain ($common + 'Disabled' + 'Normal')
        Test-VisualStates $ui.BtnProofDone $common
        Save-DebloaterScreenshot (Join-Path $dir 'proof.png')
        Invoke-TestClick $ui.BtnProofDone
        if ($script:ProofOpen) { throw 'Done did not close the proof list.' }

        Select-TestNav 'apps'

        # An area of rows has the proof list too, grouped the way the page is.
        Test-VisualStates $ui.BtnProof $common
        $proofLines = Invoke-TestProof $ui.BtnProof
        if ($proofLines -ne @($script:Catalog | Where-Object { $_.Page -eq 'apps' }).Count) { throw 'The proof list of Apps does not have a line for each app.' }
        if (@($ui.ProofGroups.Items | Where-Object { $_.HasIcon }).Count -ne 0) { throw 'The proof list of a page of rows has pictures it should not have.' }
        Save-DebloaterScreenshot (Join-Path $dir 'proof-apps.png')
        Invoke-TestClick $ui.BtnProofDone

        $rows = @(Find-Visuals $ui.ListGroups ([Windows.Controls.CheckBox]))
        if ($rows.Count -gt 0) {
            # Ticking and unticking a row changes the selection.
            $row = $rows[0]
            $id = $row.DataContext.Id
            $was = [bool]$script:Selected[$id]
            $row.IsChecked = (-not $was)
            Invoke-UiIdle
            if ([bool]$script:Selected[$id] -eq $was) { throw 'Clicking a row did not change the selection.' }
            $row.IsChecked = $was
            Invoke-UiIdle
            if ([bool]$script:Selected[$id] -ne $was) { throw 'Clicking a row again did not change it back.' }

            # The visual states of a row and of the buttons around the list.
            $rowState = 'Unchecked'
            if ($row.IsChecked) { $rowState = 'Checked' }
            Test-VisualStates $row ($common + 'Checked' + 'Unchecked' + $rowState)
            Test-VisualStates $ui.BtnBack ($common + 'Disabled' + 'Normal')
            Test-VisualStates $ui.BtnSelectAll ($common + 'Disabled' + 'Normal')
            Test-VisualStates $ui.BtnDebloatSmall ($common + 'Disabled' + 'Normal')

            # Opening "What this changes" must not change the tick.
            $toggle = @(Find-Visuals $row ([Windows.Controls.Primitives.ToggleButton]))[0]
            Test-VisualStates $toggle ($common + 'Checked' + 'Unchecked')
            $toggle.IsChecked = $true
            Invoke-UiIdle
            if (-not $row.DataContext.IsExpanded) { throw 'The details panel did not open.' }
            if ([bool]$script:Selected[$id] -ne $was) { throw 'Opening the details changed the tick.' }
            Save-DebloaterScreenshot (Join-Path $dir 'details.png')
            $toggle.IsChecked = $false

            # Clear and Select all on the page.
            Invoke-TestClick $ui.BtnSelectNone
            if (@(Get-SelectedIds | Where-Object { $script:ById[$_].Page -eq 'apps' }).Count -ne 0) { throw 'Clear did not untick the page.' }
            Invoke-TestClick $ui.BtnSelectAll
            if (@(Get-SelectedIds | Where-Object { $script:ById[$_].Page -eq 'apps' }).Count -ne @(Get-TodoItems 'apps').Count) { throw 'Select all picked the wrong number of items.' }

            # Search filters the list.
            $ui.SearchBox.Text = 'zzzz-no-such-item'
            Invoke-UiIdle
            if ($ui.ListGroups.Items.Count -ne 0) { throw 'Search did not filter the list.' }
            $ui.SearchBox.Text = ''
            Invoke-UiIdle
            if ($ui.ListGroups.Items.Count -eq 0) { throw 'Clearing the search did not restore the list.' }

            # The small Debloat button on an area opens the confirmation; Cancel closes it.
            Invoke-TestClick $ui.BtnDebloatSmall
            if ($script:Mode -ne 'confirm') { throw 'Debloat on an area page did not ask for confirmation.' }
            Test-VisualStates $ui.BtnConfirmGo ($common + 'Disabled' + 'Normal')
            Test-VisualStates $ui.BtnConfirmCancel $common
            Invoke-TestClick $ui.BtnConfirmCancel
            if ($script:Mode -ne 'browse') { throw 'Cancel did not close the confirmation.' }
        }

        # Back returns to the overview, and a row opens its area.
        Save-DebloaterFilmstrip 'to-overview' { Invoke-TestClick $ui.BtnBack }
        if ($script:CurrentPage -ne 'home') { throw 'Back did not return to the overview.' }
        $card = @(Find-Visuals $ui.HomeCards ([Windows.Controls.Button]))[0]
        Save-DebloaterFilmstrip 'to-area' { Invoke-TestClick $card }
        if ($script:CurrentPage -ne $card.DataContext.Id) { throw 'A row did not open its area.' }
        Select-TestNav 'home'

        # The box on the overview names the selection in use, and its list changes it.
        $everything = @(Get-TodoItems).Count
        if ($ui.SelectionRow.Visibility -eq 'Visible') {
            Invoke-TestSelections $dir $common $recommended $everything
            $report.selectionsShown = $true
        }

        # A newer version: the pill in the top bar, the sheet it opens, and the sheet
        # while it downloads. The release is made up, so nothing is asked of the internet.
        $script:Update = [pscustomobject]@{
            Version = '9.9.9'; Notes = "Revert brings removed apps back.`nFixes for Windows 11 Home."
            Page = $script:RepoUrl + '/releases/tag/v9.9.9'; Setup = 'WindowsDebloaterSetup-9.9.9.exe'; SetupSize = [int64]612000
            SetupUrl = $script:RepoUrl + '/releases/download/v9.9.9/WindowsDebloaterSetup-9.9.9.exe'
            Sha256 = ('0' * 64); Signature = 'made-up'
        }
        Update-UpdatePill
        if ($ui.BtnUpdate.Visibility -ne 'Visible') { throw 'A newer version did not bring the pill into the top bar.' }
        Test-VisualStates $ui.BtnUpdate @('MouseOver', 'Pressed', 'MouseOver', 'Normal')
        Show-UpdateSheet $true
        if ($script:Mode -ne 'confirm' -or $ui.ConfirmEyebrow.Visibility -ne 'Visible' -or $ui.BtnConfirmMore.Visibility -ne 'Visible') { throw 'The update sheet did not open in full.' }
        Save-DebloaterScreenshot (Join-Path $dir 'update.png')
        Show-UpdateWorking
        Set-UpdateProgress 404000 612000 'download'
        Save-DebloaterScreenshot (Join-Path $dir 'update-working.png')
        Hide-Confirm
        if ($script:Mode -ne 'confirm') { throw 'The update sheet could be closed in the middle of a download.' }
        Show-UpdateFailed (T 'update.fail.signature')
        Save-DebloaterScreenshot (Join-Path $dir 'update-failed.png')
        Invoke-TestClick $ui.BtnConfirmCancel
        if ($script:Mode -ne 'browse') { throw 'Later did not close the update sheet.' }
        # Opened by the pill, as a person would. Only an installed copy updates in place.
        Invoke-TestClick $ui.BtnUpdate
        if ($script:Mode -ne 'confirm') { throw 'The pill did not open the update sheet.' }
        $expected = 'update.btn.get'
        if (Test-DebloaterInstalled) { $expected = 'update.btn.now' }
        if ([string]$ui.BtnConfirmGo.Content -ne (T $expected)) { throw 'The update sheet offers the wrong thing for this copy.' }
        Invoke-TestClick $ui.BtnConfirmCancel
        $script:Update = $null
        Update-UpdatePill
        if ($ui.BtnUpdate.Visibility -eq 'Visible') { throw 'The pill stayed after the update was gone.' }
        $report.updateShown = $true

        # First run: the recommended changes only, the way most people will use it.
        $okIds = @{}
        if (@(Get-SelectedIds).Count -gt 0) {
            Invoke-TestApply $dir '' $okIds
            Invoke-TestClick $ui.BtnProgressDone
            if ($script:Mode -ne 'browse' -or $script:CurrentPage -ne 'home') { throw 'Done did not return to the overview.' }

            if ($script:Demo) {
                # The overview is now a finished board, with a banner and a medal.
                if (-not (Test-HomeFinished)) { throw 'The overview still lists recommended changes after applying them.' }
                if ($ui.HomeBanner.Visibility -ne 'Visible') { throw 'The finished overview has no banner.' }
                if ($ui.HomeMedal.Visibility -ne 'Visible' -or $ui.BtnDebloat.Visibility -eq 'Visible') { throw 'The Debloat button did not give way to the medal.' }
                $report.finishedHome = $true
                Save-DebloaterScreenshot (Join-Path $dir 'home-done.png')

                # The proof list of an area once the recommended changes are in place: it
                # tells those from the ones that were left alone.
                Select-TestNav 'privacy'
                $lines = Invoke-TestProof $ui.BtnTilesProof
                if ($script:ProofCounts.Ok -eq 0 -or $script:ProofCounts.Ok -eq $lines) { throw 'The proof list does not tell changes in place from ones that are not.' }
                Save-DebloaterScreenshot (Join-Path $dir 'proof-done.png')
                Invoke-TestClick $ui.BtnProofDone
                Select-TestNav 'home'

                # Choosing everything brings the button back, and the recommended list
                # the medal: there is nothing recommended left to do.
                if ($ui.SelectionRow.Visibility -eq 'Visible') {
                    Invoke-TestClick $ui.BtnSelection
                    Invoke-TestClick (Get-TestPick 'everything')
                    if ($ui.BtnDebloat.Visibility -ne 'Visible') { throw 'Choosing everything did not bring the Debloat button back.' }
                    Invoke-TestClick $ui.BtnSelection
                    Invoke-TestClick (Get-TestPick 'recommended')
                    if ($ui.HomeMedal.Visibility -ne 'Visible') { throw 'Choosing the recommended list again did not bring the medal back.' }
                }

                # Revert: asks first, plays the same screen, then lists things to do again.
                if ($ui.BtnHomeUndo.Visibility -ne 'Visible') { throw 'The finished overview does not offer Revert.' }
                Invoke-TestClick $ui.BtnHomeUndo
                if ($script:Mode -ne 'confirm') { throw 'Revert did not ask for confirmation.' }
                Save-DebloaterScreenshot (Join-Path $dir 'undo-confirm.png')
                Invoke-TestClick $ui.BtnConfirmCancel
                if ($script:Mode -ne 'browse' -or -not (Test-HomeFinished)) { throw 'Cancel did not leave the finished overview alone.' }
                Invoke-TestClick $ui.BtnHomeUndo
                Invoke-TestClick $ui.BtnConfirmGo
                Wait-DebloaterUi { $script:Mode -eq 'result' }
                $report.undone = @($script:Steps | Where-Object { $_.Status -eq 'ok' }).Count
                if ($report.undone -eq 0) { throw 'Reverting did nothing.' }
                if ($ui.ProgressCheck.Visibility -eq 'Visible') { throw 'A reverted run shows the line of a run that applied changes.' }
                Wait-DebloaterUi { $false } 1 -Quiet
                Save-DebloaterScreenshot (Join-Path $dir 'undo-done.png')
                Invoke-TestClick $ui.BtnProgressDone
                if (Test-HomeFinished) { throw 'The overview still looks finished after the run was reverted.' }
                if ($ui.HomeHead.Visibility -ne 'Visible' -or $ui.BtnDebloat.Visibility -ne 'Visible') { throw 'The overview did not go back to listing what there is to do.' }
            }
        }

        # Second run: everything that is left, optional items included.
        Set-ItemsSelected @(Get-TodoItems) $true
        Build-Home
        if (@(Get-SelectedIds).Count -gt 0) {
            Invoke-TestApply $dir 'all-' $okIds
            # Details opens the full list of steps.
            Invoke-TestClick $ui.BtnProgressDetails
            if ($ui.ViewResult.Visibility -ne 'Visible') { throw 'Details did not open the list of steps.' }
            Save-DebloaterScreenshot (Join-Path $dir 'result.png')
            Invoke-TestClick $ui.BtnDone
            if ($script:Mode -ne 'browse' -or $script:CurrentPage -ne 'home') { throw 'Done did not return to the overview.' }
            if ($script:Demo) {
                if (@(Get-TodoItems).Count -ne 0) { throw 'Something was still listed after everything had been applied.' }
                Save-DebloaterScreenshot (Join-Path $dir 'home-done-all.png')
            }
        }
        foreach ($step in $script:Steps) {
            if ($step.Status -eq 'failed') { $report.failed++; $report.failures += ($step.Id + ': ' + $step.Message) }
            elseif ($step.Status -ne 'ok') { $report.skipped++ }
        }
        # Every item that went through a run successfully, counted once.
        $report.done = $okIds.Count

        Invoke-TestSlowStep $dir
        Invoke-TestStalledScan

        Select-TestNav 'history'
        Save-DebloaterScreenshot (Join-Path $dir 'history.png')

        # Settings: switch theme and language through the real rows.
        Select-TestNav 'settings'
        Save-DebloaterScreenshot (Join-Path $dir 'settings.png')
        $wanted = 'light'
        if ($script:EffectiveTheme -eq 'light') { $wanted = 'dark' }
        $themeRow = @(Find-Visuals $ui.ThemeChoices ([Windows.Controls.Button]) | Where-Object { $_.DataContext.Id -eq $wanted })[0]
        Test-VisualStates $themeRow @('MouseOver', 'Pressed', 'MouseOver', 'Normal')
        Test-VisualStates $ui.LinkRepo @('MouseOver', 'Pressed', 'MouseOver', 'Normal')
        Invoke-TestClick $themeRow
        if ($script:EffectiveTheme -ne $wanted) { throw 'The theme row did not switch theme.' }
        Select-TestNav 'home'
        Save-DebloaterScreenshot (Join-Path $dir ('home-' + $wanted + '.png'))
        Select-TestNav 'ads'
        Save-DebloaterScreenshot (Join-Path $dir ('page-ads-' + $wanted + '.png'))
        # The tiles once their changes are in place, in the other theme.
        Select-TestNav 'privacy'
        Save-DebloaterScreenshot (Join-Path $dir ('tiles-done-' + $wanted + '.png'))

        Select-TestNav 'settings'
        $languageRow = @(Find-Visuals $ui.LangChoices ([Windows.Controls.Button]) | Where-Object { $_.DataContext.Id -eq 'tr' })[0]
        Invoke-TestClick $languageRow
        if ((Get-DebloaterLanguage) -ne 'tr') { throw 'The language row did not switch language.' }
        Select-TestNav 'home'
        Save-DebloaterScreenshot (Join-Path $dir 'home-tr.png')
        if ((Get-DrawnFrames) -eq 0) { throw 'The window stopped drawing itself somewhere along the way.' }
        if ($script:SelfTestError) { throw $script:SelfTestError }
        $report.ok = $true
    } catch {
        $report.error = $_.Exception.Message + ' @ ' + $_.ScriptStackTrace
    }
    $report.cut = @($script:CutTexts.Keys | ForEach-Object { [string]$script:CutTexts[$_] + ': ' + $_ })
    Write-DebloaterJson ([pscustomobject]$report) (Join-Path $dir 'selftest.json')
    $script:Window.Close()
}

# ================================================================ Window

function Show-DebloaterWindow {
    param([switch]$DryRun, [switch]$Demo, [string]$SelfTestDir, [string]$Theme)

    $script:SelfTestDir = $SelfTestDir
    $script:SelfTestError = $null
    $script:CutTexts = $null
    $script:OfferedSize = $null
    # Seconds after which a step counts as slow and the run says so, and seconds of
    # silence after which a worker counts as lost. A worker's supervisor writes a line
    # every five seconds, and gets two minutes to start, on a PC that is busy.
    $script:SlowAfter = 12
    $script:WorkerSilence = 150
    # Seconds a look at the PC may take before the window goes on without the list of apps.
    $script:ScanPatience = 60
    # A self-test must never change the PC, whatever else was passed.
    $script:DryRun = ([bool]$DryRun -or [bool]$SelfTestDir)
    $script:Demo = [bool]$Demo
    $script:Catalog = @(Get-DebloaterCatalog)
    # A PC that gets Windows Insider builds needs the optional diagnostic data. There the
    # change that switches it off says so, and is left for the person to tick.
    $script:InsiderPc = $false
    if (-not $script:Demo) { try { $script:InsiderPc = [bool](Test-DebloaterInsiderPc) } catch {} }
    if ($script:InsiderPc) { foreach ($item in $script:Catalog) { if ($item.Insider) { $item.Recommended = $false } } }
    $script:ById = @{}
    foreach ($item in $script:Catalog) { $script:ById[$item.Id] = $item }
    $script:State = @{}
    foreach ($item in $script:Catalog) { $script:State[$item.Id] = [pscustomobject]@{ State = 'absent' } }
    $script:Selected = @{}
    $script:Wanted = @{}
    $script:Choice = @{ Kind = 'recommended'; Name = '' }
    $script:ChoiceReady = $false
    $script:ChoiceDirty = $false
    $script:StoredChoice = $null
    $script:SavedSelections = $null
    $script:PickOpen = $false
    $script:PageVms = @{}
    $script:Steps = New-Collection
    $script:StepById = @{}
    $script:Mode = 'loading'
    $script:CurrentPage = 'home'
    $script:HomeCountShown = -1
    $script:LightLeft = 0
    $script:Run = $null
    $script:LastRunDir = $null
    $script:LastApplied = $null
    $script:AppliedIds = @{}
    $script:AppliedWhen = @{}
    $script:DetailOpen = $false
    $script:ProofOpen = $false
    $script:ProofScope = $null
    $script:ProofJob = $null
    $script:ProofText = ''
    $script:ProofCounts = $null
    $script:ProofCopied = ''
    $script:ProofCopyTimer = $null
    # The tallest the proof list gets before it scrolls.
    $script:ProofListMax = 372
    $script:RunCheck = $null
    $script:DemoDone = @{}
    $script:Lanes = New-Collection
    $script:LaneByItem = @{}
    $script:LaneProblems = @{}
    $script:ConfirmAction = $null
    $script:Update = $null
    $script:UpdateJob = $null
    $script:UpdateWork = $null
    $script:UpdatesOn = $true
    $script:UpdateChecked = ''
    $script:BarTarget = 0
    $script:TickBusy = $false
    $script:MotionUntil = [DateTime]::MinValue
    $script:Zoom = 1
    $script:ScanJob = $null
    $script:Feed = New-Collection
    $script:LaneParts = @{}
    $script:FaultShown = $false
    $script:CurrentView = ''
    # No movement when Windows is set to show none, when the PC draws without a graphics
    # card, or when asked for with DEBLOATER_MOTION=0.
    $script:Motion = ([Windows.SystemParameters]::ClientAreaAnimation -and
        ([Windows.Media.RenderCapability]::Tier -shr 16) -gt 0 -and $env:DEBLOATER_MOTION -ne '0')
    $script:Timer = $null
    $script:Scanned = $false

    [Debloater.Ui.Win32]::SetAppId('Coursion.WindowsDebloater')
    $xaml = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'ui\MainWindow.xaml') -Raw -Encoding UTF8
    $script:Window = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader ([xml]$xaml)))
    $names = @(
        'Root', 'TopBar', 'BrandName', 'ModeRow', 'ModeTag', 'BtnHistory', 'BtnSettings',
        'BtnMin', 'BtnMax', 'MaxGlyph', 'BtnClose', 'LoadingText', 'LoadingHalo', 'HistoryScroll',
        'HomeHead', 'HomeEyebrow', 'HomeTitle', 'HomeSub', 'HomeBanner', 'HomeBannerTitle', 'HomeBannerSub', 'BtnHomeUndo',
        'HomeCards', 'HomePanelLabel', 'HomeCount', 'HomeReady', 'HomeReadySub', 'BtnDebloat', 'HomeMedal',
        'SelectionRow', 'SelectionLabel', 'BtnSelection', 'PickOverlay', 'PickMenu', 'PickScroll', 'PickBuiltIn', 'PickSavedBlock',
        'PickSavedLabel', 'PickSaved', 'BtnPickSave', 'BtnPickOpen',
        'BtnBack', 'ListOrb', 'ListTitle', 'ListIntro', 'SearchBox', 'BtnSelectAll', 'BtnSelectNone', 'ListScroll', 'ListGroups',
        'ListEmpty', 'ListEmptyBadge', 'ListEmptyGlyph', 'ListEmptyTitle', 'ListEmptyText', 'DoneLabel', 'DoneCard', 'DoneItems',
        'ListTools', 'TileArea', 'TileGroups', 'BtnTilesAll', 'BtnTilesNone',
        'DetailOverlay', 'DetailSheet', 'DetailIcon', 'DetailTitle', 'DetailLevel', 'DetailDots', 'DetailDot2', 'DetailDot3', 'DetailText',
        'DetailParts', 'DetailRecommended', 'DetailRecommendedText', 'DetailAdmin', 'DetailAdminText', 'BtnDetailDone',
        'BtnProof', 'BtnTilesProof', 'ProofOverlay', 'ProofSheet', 'ProofOrbBox', 'ProofOrb', 'ProofTitle', 'ProofRead', 'ProofSummary',
        'ProofScroll', 'ProofGroups', 'BtnProofCopy', 'BtnProofAgain', 'BtnProofDone',
        'ProgressCheck', 'ProgressCheckGlyph', 'ProgressCheckText', 'BtnCheckProof',
        'BtnDebloatSmall', 'BarTitle', 'BarSub',
        'ProgressEyebrow', 'ProgressTitle', 'ProgressCount', 'ProgressBar', 'ProgressNote', 'ProgressLanes', 'ProgressFeed', 'ProgressIntro',
        'ProgressButtons', 'BtnProgressDetails', 'BtnProgressDone',
        'ResultBadge', 'ResultGlyph', 'ResultTitle', 'ResultSummary', 'ResultStats', 'ResultNotes', 'ResultScroll', 'ResultSteps', 'BtnOpenLog', 'BtnDone',
        'BtnHistoryBack', 'HistoryOrb', 'HistoryTitle', 'HistoryIntro', 'HistoryRuns', 'HistoryEmpty', 'HistoryEmptyTitle', 'HistoryEmptyText',
        'BtnSettingsBack', 'SettingsOrb', 'SettingsTitle', 'SettingsIntro', 'SettingsLangLabel', 'LangChoices', 'SettingsThemeLabel', 'ThemeChoices',
        'SettingsAboutLabel', 'AboutName', 'AboutVersion', 'AboutCopyright', 'AboutPrivacy', 'LinkRepo', 'LinkChanges', 'LinkData',
        'LinkLicence', 'LinkSite', 'LinkSupport',
        'ConfirmOverlay', 'ConfirmSheet', 'ConfirmEyebrow', 'ConfirmTitle', 'ConfirmSub', 'ConfirmCard', 'ConfirmRows', 'ConfirmMeter', 'ConfirmFine',
        'ConfirmButtons', 'BtnConfirmCancel', 'BtnConfirmMore', 'BtnConfirmGo', 'BtnUpdate', 'UpdateSwitch', 'LinkUpdate', 'UpdateStatus',
        'ConfirmField', 'ConfirmSwitchCard', 'ConfirmSwitch', 'ConfirmSwitchTitle', 'ConfirmSwitchNote', 'BtnConfirmAside'
    ) + $script:ViewNames
    foreach ($name in $names) {
        $script:Ui[$name] = $script:Window.FindName($name)
        if (-not $script:Ui[$name]) { throw "The window layout has no element named $name." }
    }
    $ui = $script:Ui

    # The icon is read into memory, so the file itself stays free while the window is open.
    $icon = Join-Path $PSScriptRoot 'ui\icon.ico'
    if (Test-Path -LiteralPath $icon) {
        try {
            $script:IconStream = New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($icon))
            $script:Window.Icon = [Windows.Media.Imaging.BitmapFrame]::Create($script:IconStream,
                [Windows.Media.Imaging.BitmapCreateOptions]::None, [Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
        } catch {}
    }

    if ($SelfTestDir) {
        # Keep the self-test window out of the way; it is rendered to image files instead.
        $script:Window.WindowStartupLocation = 'Manual'
        $script:Window.Left = -20000
        $script:Window.Top = -20000
        $script:Window.ShowInTaskbar = $false
        $script:Window.ShowActivated = $false
        # A size to test the layout at, such as 980x680 for the smallest the window goes.
        if ($env:DEBLOATER_TEST_SIZE -match '^(\d+)x(\d+)$') {
            $script:Window.Width = [int]$Matches[1]
            $script:Window.Height = [int]$Matches[2]
        }
    }

    $saved = Get-DebloaterSettings
    $script:UpdatesOn = [bool]$saved.updates
    $script:UpdateChecked = [string]$saved.updateChecked
    $script:StoredChoice = $saved.selection
    # A newer version found on an earlier day is offered again without asking anew.
    if (Test-UpdateAllowed) { $script:Update = Get-DebloaterKnownUpdate }
    if (-not $SelfTestDir) {
        # Open at the size it was left at, as long as that still fits this screen.
        $area = [Windows.SystemParameters]::WorkArea
        if ($saved.width -ge $script:Window.MinWidth -and $saved.width -le $area.Width -and
            $saved.height -ge $script:Window.MinHeight -and $saved.height -le $area.Height) {
            $script:Window.Width = $saved.width
            $script:Window.Height = $saved.height
        }
        if ($saved.maximized) { $script:Window.WindowState = 'Maximized' }
    }
    if (-not $Theme) { $Theme = $saved.theme }
    if ($Theme -notin 'system', 'light', 'dark') { $Theme = 'dark' }
    Set-UiTheme $Theme

    Build-Nav
    Select-NavEntry 'home'
    $ui.LoadingText.Text = T 'scan.working'
    Show-View 'ViewLoading'
    Update-Chrome

    # The one thing in the layout that moves without end: the light around the Debloat
    # button. It rests when movement is off.
    if ($script:Motion) { $ui.BtnDebloat.Tag = 'lively' }

    # The mouse wheel glides in every list.
    [Debloater.Ui.Glide]::Enabled = [bool]$script:Motion
    foreach ($viewer in $ui.ListScroll, $ui.ResultScroll, $ui.HistoryScroll, $ui.ViewSettings, $ui.ProofScroll) { [Debloater.Ui.Glide]::Attach($viewer) }

    # ---- Events
    # The top bar. Pressing the button of the page that is already open goes back.
    $ui.BtnHistory.Add_Click({
        Invoke-Guarded {
            if ($script:Mode -ne 'browse') { return }
            if ($script:CurrentPage -eq 'history') { Show-Page 'home' } else { Show-Page 'history' }
        }
    })
    $ui.BtnSettings.Add_Click({
        Invoke-Guarded {
            if ($script:Mode -ne 'browse') { return }
            if ($script:CurrentPage -eq 'settings') { Show-Page 'home' } else { Show-Page 'settings' }
        }
    })
    $ui.BtnHistoryBack.Add_Click({ Invoke-Guarded { if ($script:Mode -eq 'browse') { Show-Page 'home' } } })
    $ui.BtnSettingsBack.Add_Click({ Invoke-Guarded { if ($script:Mode -eq 'browse') { Show-Page 'home' } } })

    $script:SelectionHandler = [EventHandler] {
        param($s, $e)
        Invoke-Guarded {
            # A row that holds several changes speaks for all of them.
            $changed = @($s)
            if ($s.HasParts) { $changed = @($s.Parts) }
            foreach ($vm in $changed) {
                if ($vm.IsSelected) { $script:Selected[$vm.Id] = $true; $script:Wanted[$vm.Id] = $true }
                else { $script:Selected.Remove($vm.Id); $script:Wanted.Remove($vm.Id) }
            }
            Update-Choice
            $script:ChoiceDirty = $true
            Update-Bars
        }
    }
    [Debloater.Ui.ItemVm]::add_AnySelectionChanged($script:SelectionHandler)

    # The one main action, wherever it is pressed.
    $ui.BtnDebloat.Add_Click({ Invoke-Guarded { Show-Confirm } })
    $ui.BtnDebloatSmall.Add_Click({ Invoke-Guarded { Show-Confirm } })
    $ui.BtnConfirmCancel.Add_Click({ Invoke-Guarded { Hide-Confirm } })
    $ui.BtnConfirmGo.Add_Click({ Invoke-Guarded { Invoke-ConfirmGo } })
    $ui.BtnConfirmMore.Add_Click({
        Invoke-Guarded {
            if ($script:ConfirmAction -and $script:ConfirmAction.Kind -eq 'select-edit') { Invoke-SelectionEditFile } else { Open-UpdatePage }
        }
    })
    $ui.BtnConfirmAside.Add_Click({ Invoke-Guarded { Invoke-SelectionDelete } })
    $ui.ConfirmField.Add_TextChanged({ Invoke-Guarded { Update-SelectionName } })
    $ui.BtnUpdate.Add_Click({ Invoke-Guarded { Show-UpdateSheet } })
    $ui.UpdateSwitch.Add_Click({
        Invoke-Guarded {
            $script:UpdatesOn = [bool]$script:Ui.UpdateSwitch.IsChecked
            Save-UiSettings
        }
    })
    $ui.LinkUpdate.Add_Click({
        Invoke-Guarded {
            if (-not (Test-UpdateAllowed) -or $script:UpdateJob) { return }
            Update-UpdateSettings 'checking'
            Start-UpdateCheck { param($state) Update-UpdateSettings $state }
        }
    })
    $ui.BtnProgressDetails.Add_Click({ Invoke-Guarded { Show-Result } })
    $ui.BtnProgressDone.Add_Click({ Invoke-Guarded { Exit-ToBrowse } })
    $ui.BtnHomeUndo.Add_Click({
        Invoke-Guarded {
            if (-not $script:LastApplied -or $script:Mode -ne 'browse') { return }
            Show-UndoConfirm ([string]$script:LastApplied.Dir)
        }
    })
    $ui.BtnDone.Add_Click({ Invoke-Guarded { Exit-ToBrowse } })
    $ui.BtnOpenLog.Add_Click({ Invoke-Guarded { Open-Path $script:LastRunDir } })

    # The box that names the selection in use, and the list it opens.
    $ui.BtnSelection.Add_Click({ Invoke-Guarded { if ($script:PickOpen) { Hide-PickMenu } else { Show-PickMenu } } })
    $ui.PickOverlay.Add_MouseLeftButtonDown({
        param($s, $e)
        # Anywhere but on the list itself.
        Invoke-Guarded { if ($e.OriginalSource -eq $script:Ui.PickOverlay) { Hide-PickMenu } }
    })
    $ui.BtnPickSave.Add_Click({ Invoke-Guarded { Hide-PickMenu; Show-SelectionSave } })
    $ui.BtnPickOpen.Add_Click({ Invoke-Guarded { Hide-PickMenu; Open-SelectionFile } })
    $ui.BtnBack.Add_Click({ Invoke-Guarded { Show-Page 'home' } })
    $ui.BtnSelectAll.Add_Click({ Invoke-Guarded { Set-ItemsSelected @($script:PageVms.Keys | ForEach-Object { $script:ById[$_] }) $true } })
    $ui.BtnSelectNone.Add_Click({ Invoke-Guarded { Set-ItemsSelected @(Get-TodoItems $script:CurrentPage) $false } })
    $ui.SearchBox.Add_TextChanged({ Invoke-Guarded { if ($script:Mode -eq 'browse' -and $script:CategoryIds -contains $script:CurrentPage) { Build-List } } })
    $ui.LinkRepo.Add_Click({ Invoke-Guarded { Start-Process $script:RepoUrl } })
    $ui.LinkChanges.Add_Click({ Invoke-Guarded { Open-ChangesList } })
    $ui.LinkData.Add_Click({ Invoke-Guarded { $root = Get-DebloaterDataRoot; [void](New-Item -ItemType Directory -Force -Path $root); Open-Path $root } })
    $ui.LinkLicence.Add_Click({ Invoke-Guarded { Open-Licence } })
    $ui.LinkSite.Add_Click({ Invoke-Guarded { Start-Process 'https://coursion.studio' } })
    $ui.LinkSupport.Add_Click({ Invoke-Guarded { Start-Process 'mailto:support@coursion.studio' } })

    $click = [Windows.Controls.Primitives.ButtonBase]::ClickEvent
    # A page of tiles: its own two buttons, the arrow on a tile, and the sheet it opens.
    $ui.BtnTilesAll.Add_Click({ Invoke-Guarded { Set-ItemsSelected @($script:PageVms.Keys | ForEach-Object { $script:ById[$_] }) $true } })
    $ui.BtnTilesNone.Add_Click({ Invoke-Guarded { Set-ItemsSelected @(Get-TodoItems $script:CurrentPage) $false } })
    $ui.TileGroups.AddHandler($click, [Windows.RoutedEventHandler] {
        param($s, $e)
        Invoke-Guarded {
            $source = $e.OriginalSource
            if ($source -is [Windows.Controls.Button] -and [string]$source.Tag -eq 'open') { Show-Detail $source.DataContext }
        }
    })
    $ui.BtnDetailDone.Add_Click({ Invoke-Guarded { Hide-Detail } })
    $ui.DetailOverlay.Add_MouseLeftButtonDown({
        param($s, $e)
        # Anywhere but on the sheet itself.
        Invoke-Guarded { if ($e.OriginalSource -eq $script:Ui.DetailOverlay) { Hide-Detail } }
    })
    # The proof list: from an area, and from the line a finished run ends with.
    $ui.BtnProof.Add_Click({ Invoke-Guarded { Show-Proof 'page' } })
    $ui.BtnTilesProof.Add_Click({ Invoke-Guarded { Show-Proof 'page' } })
    $ui.BtnCheckProof.Add_Click({ Invoke-Guarded { Show-Proof 'run' } })
    $ui.BtnProofCopy.Add_Click({ Invoke-Guarded { Copy-Proof } })
    $ui.BtnProofAgain.Add_Click({ Invoke-Guarded { Update-Proof } })
    $ui.BtnProofDone.Add_Click({ Invoke-Guarded { Hide-Proof } })
    $ui.ProofOverlay.Add_MouseLeftButtonDown({
        param($s, $e)
        Invoke-Guarded { if ($e.OriginalSource -eq $script:Ui.ProofOverlay) { Hide-Proof } }
    })
    $ui.HomeCards.AddHandler($click, [Windows.RoutedEventHandler] {
        param($s, $e)
        Invoke-Guarded { $context = $e.OriginalSource.DataContext; if ($context -and $context.Id) { Show-Page ([string]$context.Id) } }
    })
    $ui.HistoryRuns.AddHandler($click, [Windows.RoutedEventHandler] {
        param($s, $e)
        Invoke-Guarded {
            $button = $e.OriginalSource
            $context = $button.DataContext
            switch ([string]$button.Tag) {
                'undo'  { Show-UndoConfirm ([string]$context.Dir) }
                'open'  { Open-Path ([string]$context.Dir) }
                'store' { Start-Process ('ms-windows-store://pdp/?PFN=' + [string]$context.Family) }
            }
        }
    })
    $ui.PickMenu.AddHandler($click, [Windows.RoutedEventHandler] {
        param($s, $e)
        Invoke-Guarded {
            $button = $e.OriginalSource
            $context = $button.DataContext
            if (-not $context -or -not $context.Id) { return }
            switch ([string]$button.Tag) {
                'pick' { Invoke-Pick ([string]$context.Id) }
                'edit' { Hide-PickMenu; Show-SelectionEdit ([string]$context.Title) }
            }
        }
    })
    $ui.LangChoices.AddHandler($click, [Windows.RoutedEventHandler] {
        param($s, $e)
        Invoke-Guarded { $context = $e.OriginalSource.DataContext; if ($context -and $context.Id) { Set-UiLanguage ([string]$context.Id) } }
    })
    $ui.ThemeChoices.AddHandler($click, [Windows.RoutedEventHandler] {
        param($s, $e)
        Invoke-Guarded {
            $context = $e.OriginalSource.DataContext
            if (-not $context -or -not $context.Id) { return }
            Set-UiTheme ([string]$context.Id)
            Save-UiSettings
            Build-Settings
        }
    })

    # Title bar buttons (the window draws its own, so its colours can run to the top).
    $ui.BtnMin.Add_Click({ $script:Window.WindowState = 'Minimized' })
    $ui.BtnMax.Add_Click({
        if ($script:Window.WindowState -eq 'Maximized') { $script:Window.WindowState = 'Normal' } else { $script:Window.WindowState = 'Maximized' }
    })
    $ui.BtnClose.Add_Click({ $script:Window.Close() })
    $script:Window.Add_StateChanged({
        # A maximised window with custom chrome hangs over the screen edge by the resize border.
        if ($script:Window.WindowState -eq 'Maximized') {
            $script:Ui.Root.Margin = New-Object Windows.Thickness(7)
            $script:Ui.MaxGlyph.Text = Glyph 0xE923
        } else {
            $script:Ui.Root.Margin = New-Object Windows.Thickness(0)
            $script:Ui.MaxGlyph.Text = Glyph 0xE922
        }
    })
    $script:Window.Add_PreviewKeyDown({ param($s, $e) Invoke-Guarded { Invoke-KeyDown $e } })
    $script:Window.Add_SourceInitialized({ Set-WindowLook })
    $script:Window.Add_SizeChanged({ Invoke-Guarded { Hide-PickMenu; Update-Zoom } })
    $script:Window.Dispatcher.add_UnhandledException({
        param($s, $e)
        $e.Handled = $true
        Register-DebloaterFault $e.Exception
    })

    $script:Window.Add_ContentRendered({
        Invoke-Guarded {
            if ($script:Scanned) { return }
            $script:Scanned = $true
            Start-LoadingPulse
            Start-StateScan {
                Stop-LoadingPulse
                # A demo starts from a made-up PC, so this PC's real history has no place in it.
                Update-RunRecord
                Initialize-Selection
                $script:Mode = 'browse'
                Show-Page 'home'
                if ($script:SelfTestDir) { Invoke-DebloaterSelfTest }
                elseif (Test-UpdateDue) {
                    # Never a reason to bother anyone: no answer just means no pill.
                    try { Start-UpdateCheck $null } catch {}
                }
            }
        }
    })
    $script:Window.Add_Closing({ Invoke-Guarded { Save-UiSettings } })
    $script:Window.Add_Closed({
        if ($script:Timer) { $script:Timer.Stop() }
        if ($script:ScanJob) { $script:ScanJob.Timer.Stop() }
        if ($script:ProofJob) { $script:ProofJob.Timer.Stop() }
        if ($script:ProofCopyTimer) { $script:ProofCopyTimer.Stop() }
        if ($script:UpdateJob) { $script:UpdateJob.Timer.Stop() }
        if ($script:UpdateWork) { $script:UpdateWork.Timer.Stop() }
        [Debloater.Ui.ItemVm]::remove_AnySelectionChanged($script:SelectionHandler)
    })

    [void]$script:Window.ShowDialog()
}
