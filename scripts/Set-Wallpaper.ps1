[CmdletBinding()]
param(
    # Carpeta con las subcarpetas de wallpapers (la deja Clone-PersonalRepos al clonar Juanma-Images).
    [string]$ImagesRoot = (Join-Path $env:USERPROFILE 'Juanma-Images\Images\Wallpapers'),
    [string]$DayFolder = 'Light Mode',
    [string]$NightFolder = 'Dark Mode',
    # Franja de dia: de DayStart a NightStart. El resto es noche (cruza medianoche).
    [string]$DayStart = '09:00',
    [string]$NightStart = '19:00',
    # auto = segun la hora; day/night fuerzan la franja (util para probar).
    [ValidateSet('auto', 'day', 'night')]
    [string]$Band = 'auto',
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

$scriptDirectory = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$repoRoot = Split-Path -Parent $scriptDirectory
Import-Module (Join-Path $repoRoot 'modules/SetupHelpers.psm1') -Force

$logPath = Join-Path $env:LOCALAPPDATA 'Win-Setup\wallpaper.log'

# La tarea programada corre oculta: lo que pasa tambien queda en el log.
function Write-WallpaperLog {
    param([string]$Message)
    try {
        $logDirectory = Split-Path -Parent $logPath
        if (-not (Test-Path -LiteralPath $logDirectory)) {
            New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null
        }
        Add-Content -LiteralPath $logPath -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $Message" -Encoding UTF8
    }
    catch { }
}

function ConvertTo-TimeOfDay {
    param([Parameter(Mandatory = $true)][string]$Value)
    return [TimeSpan]::Parse($Value, [System.Globalization.CultureInfo]::InvariantCulture)
}

function Get-WallpaperBand {
    param([TimeSpan]$Now, [TimeSpan]$DayStartSpan, [TimeSpan]$NightStartSpan)

    if ($DayStartSpan -lt $NightStartSpan) {
        if ($Now -ge $DayStartSpan -and $Now -lt $NightStartSpan) { return 'day' }
        return 'night'
    }
    # Franja de dia que cruza medianoche (por ejemplo 21:00 a 06:00).
    if ($Now -ge $DayStartSpan -or $Now -lt $NightStartSpan) { return 'day' }
    return 'night'
}

function Get-CurrentWallpaper {
    try {
        $desktop = Get-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name Wallpaper -ErrorAction SilentlyContinue
        if ($null -ne $desktop -and $desktop.Wallpaper) { return [string]$desktop.Wallpaper }
    }
    catch { }
    return ''
}

$dayStartSpan = ConvertTo-TimeOfDay $DayStart
$nightStartSpan = ConvertTo-TimeOfDay $NightStart
$now = Get-Date
$resolvedBand = if ($Band -eq 'auto') {
    Get-WallpaperBand -Now $now.TimeOfDay -DayStartSpan $dayStartSpan -NightStartSpan $nightStartSpan
}
else { $Band }
$folderName = if ($resolvedBand -eq 'day') { $DayFolder } else { $NightFolder }
$folder = Join-Path $ImagesRoot $folderName

Write-SetupStep "Fondo de pantalla ($resolvedBand)"

if (-not (Test-Path -LiteralPath $folder)) {
    $message = "No encontre la carpeta de wallpapers: $folder"
    Write-WallpaperLog $message
    Write-SetupWarning $message
    return
}

$extensions = @('.jpg', '.jpeg', '.png', '.bmp')
$files = @(Get-ChildItem -LiteralPath $folder -File -ErrorAction SilentlyContinue |
    Where-Object { $extensions -contains $_.Extension.ToLowerInvariant() })
if ($files.Count -eq 0) {
    $message = "No hay imagenes en $folder"
    Write-WallpaperLog $message
    Write-SetupWarning $message
    return
}

# No repetir el que ya esta puesto, salvo que sea la unica imagen de la carpeta.
$current = Get-CurrentWallpaper
$candidates = @($files | Where-Object { $_.FullName -ne $current })
if ($candidates.Count -eq 0) { $candidates = $files }
$chosen = $candidates[(Get-Random -Minimum 0 -Maximum $candidates.Count)]

if ($DryRun) {
    Write-SetupInfo "[dry run] franja: $resolvedBand (dia $DayStart-$NightStart, ahora $($now.ToString('HH:mm')))"
    Write-SetupInfo "[dry run] elegiria: $($chosen.FullName)"
    Write-WallpaperLog "[dry run] $resolvedBand -> $($chosen.FullName)"
    return
}

# WallpaperStyle 10 = Rellenar (un solo archivo para todos los monitores), TileWallpaper 0 = no mosaico.
New-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name WallpaperStyle -Value '10' -PropertyType String -Force | Out-Null
New-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name TileWallpaper -Value '0' -PropertyType String -Force | Out-Null

if (-not ('Wallpaper.NativeMethods' -as [type])) {
    Add-Type -Namespace 'Wallpaper' -Name 'NativeMethods' -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
public static extern bool SystemParametersInfo(uint uiAction, uint uiParam, string pvParam, uint fWinIni);
'@
}

$SPI_SETDESKWALLPAPER = [uint32]0x0014
$flags = [uint32](0x01 -bor 0x02)   # SPIF_UPDATEINIFILE | SPIF_SENDCHANGE
if ([Wallpaper.NativeMethods]::SystemParametersInfo($SPI_SETDESKWALLPAPER, 0, $chosen.FullName, $flags)) {
    Write-WallpaperLog "$resolvedBand -> $($chosen.FullName)"
    Write-SetupSuccess "Fondo aplicado ($resolvedBand): $($chosen.Name)"
}
else {
    $err = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
    Write-WallpaperLog "fallo SystemParametersInfo ($err): $($chosen.FullName)"
    Write-SetupWarning "No se pudo aplicar el fondo (error $err): $($chosen.FullName)"
}
