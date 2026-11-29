# ============================================================
#  Installe les curseurs Windows 11 (Dark) dans Roblox Player
#  A relancer apres chaque mise a jour de Roblox.
#  Utilisation : double-cliquer sur "Installer curseur Roblox.bat"
# ============================================================

param([switch]$Restore)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName System.Drawing

$srcDir = $PSScriptRoot
if ([string]::IsNullOrEmpty($srcDir)) { $srcDir = Split-Path -Parent $MyInvocation.MyCommand.Path }

$versionsDir = Join-Path $env:LOCALAPPDATA "Roblox\Versions"
$playerDir = Get-ChildItem -Path $versionsDir -Directory -ErrorAction SilentlyContinue |
    Where-Object { Test-Path (Join-Path $_.FullName "RobloxPlayerBeta.exe") } |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

if (-not $playerDir) {
    Write-Host ""
    Write-Host "ERREUR : Roblox Player n'est pas installe sur ce PC." -ForegroundColor Red
    Read-Host "Appuyez sur Entree pour fermer"
    exit 1
}

$ver       = $playerDir.FullName
$verName   = $playerDir.Name
$content   = Join-Path $ver "content\textures"
$backupRoot = Join-Path $env:USERPROFILE "Documents\RobloxCursorBackup"
$backup    = Join-Path $backupRoot $verName

Write-Host ""
Write-Host "Version de Roblox : $verName" -ForegroundColor Cyan

$robloxProcess = Get-Process -Name "RobloxPlayerBeta" -ErrorAction SilentlyContinue
if ($robloxProcess -and -not $Restore) {
    Write-Host ""
    Write-Host "ATTENTION : Roblox est ouvert. Fermez Roblox puis relancez ce script." -ForegroundColor Yellow
    Read-Host "Appuyez sur Entree pour fermer"
    exit 1
}

# Correspondance : fichier .cur du pack -> fichiers PNG utilises par Roblox
$mapping = @(
    @{ Cur = "arrow";     Targets = @("Cursors\KeyboardMouse\ArrowFarCursor.png", "ArrowFarCursor.png") },
    @{ Cur = "hand";      Targets = @("Cursors\KeyboardMouse\ArrowCursor.png") },
    @{ Cur = "ibeam";     Targets = @("Cursors\KeyboardMouse\IBeamCursor.png", "IBeamCursor.png") },
    @{ Cur = "crosshair"; Targets = @("Cursors\CrossMouseIcon.png") }
)

function Convert-CurToPng {
    param([string]$CurPath, [string]$PngPath)

    $bytes = [System.IO.File]::ReadAllBytes($CurPath)
    $hotspotX = [BitConverter]::ToUInt16($bytes, 10)
    $hotspotY = [BitConverter]::ToUInt16($bytes, 12)

    $stream = [System.IO.File]::OpenRead($CurPath)
    try {
        $decoder = [System.Windows.Media.Imaging.BitmapDecoder]::Create(
            $stream,
            [System.Windows.Media.Imaging.BitmapCreateOptions]::None,
            [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
        $frame = $decoder.Frames[0]

        $ms = New-Object System.IO.MemoryStream
        $encoder = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
        $encoder.Frames.Add($frame)
        $encoder.Save($ms)
        $ms.Position = 0

        $srcBmp = [System.Drawing.Image]::FromStream($ms)
        $canvas = New-Object System.Drawing.Bitmap(64, 64, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [System.Drawing.Graphics]::FromImage($canvas)
        $g.Clear([System.Drawing.Color]::Transparent)
        $g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
        $g.DrawImage($srcBmp, 32 - $hotspotX, 32 - $hotspotY, 32, 32)
        $g.Dispose()

        $canvas.Save($PngPath, [System.Drawing.Imaging.ImageFormat]::Png)

        $canvas.Dispose()
        $srcBmp.Dispose()
        $ms.Close()
    }
    finally {
        $stream.Close()
    }
}

if (-not $Restore) {

    # --- Sauvegarde des originaux (une seule fois par version) ---
    if (-not (Test-Path $backup)) {
        New-Item -ItemType Directory -Force -Path (Join-Path $backup "Cursors") | Out-Null
        Copy-Item -Path (Join-Path $content "Cursors\*") -Destination (Join-Path $backup "Cursors") -Recurse -Force
        foreach ($f in @("ArrowCursor.png", "ArrowFarCursor.png", "IBeamCursor.png")) {
            Copy-Item -Path (Join-Path $content $f) -Destination (Join-Path $backup $f) -Force -ErrorAction SilentlyContinue
        }
        Write-Host "Sauvegarde des curseurs originaux : $backup" -ForegroundColor Green
    }

    # --- Installation ---
    Write-Host ""
    $count = 0
    foreach ($m in $mapping) {
        $curPath = Join-Path $srcDir ($m.Cur + ".cur")
        if (-not (Test-Path $curPath)) {
            Write-Host "  Fichier manquant : $($m.Cur).cur" -ForegroundColor Yellow
            continue
        }
        foreach ($target in $m.Targets) {
            $pngPath = Join-Path $content $target
            $parent = Split-Path -Parent $pngPath
            if (-not (Test-Path $parent)) { continue }
            Convert-CurToPng -CurPath $curPath -PngPath $pngPath
            Write-Host "  OK : $target" -ForegroundColor Green
            $count++
        }
    }

    Write-Host ""
    if ($count -gt 0) {
        Write-Host "Termine ! $count fichier(s) remplace(s)." -ForegroundColor Green
        Write-Host "Lancez Roblox pour voir votre curseur." -ForegroundColor Green
    }
    else {
        Write-Host "Aucun fichier n'a ete remplace." -ForegroundColor Yellow
    }
}
else {

    # --- Restauration des curseurs d'origine ---
    if (-not (Test-Path $backup)) {
        Write-Host ""
        Write-Host "Aucune sauvegarde trouvee pour cette version de Roblox." -ForegroundColor Red
    }
    else {
        Copy-Item -Path (Join-Path $backup "Cursors\*") -Destination (Join-Path $content "Cursors") -Recurse -Force
        foreach ($f in @("ArrowCursor.png", "ArrowFarCursor.png", "IBeamCursor.png")) {
            $b = Join-Path $backup $f
            if (Test-Path $b) {
                Copy-Item -Path $b -Destination (Join-Path $content $f) -Force
            }
        }
        Write-Host ""
        Write-Host "Curseurs d'origine restaures." -ForegroundColor Green
    }
}

Write-Host ""
Read-Host "Appuyez sur Entree pour fermer"
