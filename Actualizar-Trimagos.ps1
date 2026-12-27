# Actualizar-Trimagos.ps1
# Sincroniza automaticamente mods/ y configs compartidas desde GitHub
# antes de abrir Minecraft (TLauncher / Launcher oficial / SKLauncher).

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$RepoRawBase = "https://raw.githubusercontent.com/CodigoTriptonico/trimagos-mods/main"
$McDir       = Join-Path $env:APPDATA ".minecraft"
$ProfileDir  = Join-Path $McDir "versions\Modsitos"
$ModsDir     = Join-Path $ProfileDir "mods"
$ConfigDir   = Join-Path $ProfileDir "config"

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "   Trimagos - Actualizador Automatico   " -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

if (-not (Test-Path $ProfileDir)) {
    New-Item -ItemType Directory -Path $ProfileDir -Force | Out-Null
}
if (-not (Test-Path $ModsDir)) {
    New-Item -ItemType Directory -Path $ModsDir -Force | Out-Null
}
if (-not (Test-Path $ConfigDir)) {
    New-Item -ItemType Directory -Path $ConfigDir -Force | Out-Null
}

# 1. Descargar manifest.json (evitando cache con timestamp)
$cacheBust = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$manifestUrl = "$RepoRawBase/manifest.json?t=$cacheBust"
Write-Host "[1/3] Revisando actualizaciones en GitHub..." -ForegroundColor Yellow

$manifest = $null
for ($mTry = 1; $mTry -le 3; $mTry++) {
    try {
        $manifest = Invoke-RestMethod -Uri $manifestUrl -TimeoutSec 20
        break
    } catch {
        if ($mTry -lt 3) {
            Start-Sleep -Seconds 2
        } else {
            Write-Host "No se pudo conectar a GitHub para revisar actualizaciones." -ForegroundColor Red
            Write-Host "Detalle: $($_.Exception.Message)" -ForegroundColor DarkGray
            Write-Host "Se abrira el launcher con los mods actuales..." -ForegroundColor Yellow
        }
    }
}

if ($null -ne $manifest -and $null -ne $manifest.files) {
    $expectedPaths = @{}
    $toDownload = New-Object System.Collections.Generic.List[object]

    # 2. Comparar SHA-256 local contra el manifiesto
    foreach ($entry in $manifest.files) {
        $relPath = $entry.path
        $expectedPaths[$relPath.ToLowerInvariant()] = $true
        $localPath = Join-Path $ProfileDir ($relPath.Replace('/', '\'))

        $needsDownload = $true
        if (Test-Path $localPath) {
            $localHash = (Get-FileHash -Path $localPath -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($localHash -eq $entry.sha256.ToLowerInvariant()) {
                $needsDownload = $false
            }
        }

        if ($needsDownload) {
            $toDownload.Add($entry)
        }
    }

    # Borrar mods viejos que ya no estan en el manifiesto (solo dentro de mods/)
    $removedCount = 0
    if (Test-Path $ModsDir) {
        Get-ChildItem -Path $ModsDir -File | ForEach-Object {
            $rel = ("mods/" + $_.Name).ToLowerInvariant()
            if (-not $expectedPaths.ContainsKey($rel)) {
                Remove-Item -Path $_.FullName -Force
                $removedCount++
            }
        }
    }

    if ($toDownload.Count -eq 0 -and $removedCount -eq 0) {
        Write-Host "[2/3] Todo esta al dia ($($manifest.fileCount) archivos verificados)." -ForegroundColor Green
    } else {
        Write-Host "[2/3] Cambios detectados: $($toDownload.Count) por descargar, $removedCount viejos eliminados." -ForegroundColor Cyan

        if ($toDownload.Count -gt 0) {
            # Descarga en paralelo con hasta 3 hilos y reintentos ante 503
            $pool = [runspacefactory]::CreateRunspacePool(1, 3)
            $pool.Open()
            $jobs = @()

            foreach ($item in $toDownload) {
                $ps = [powershell]::Create()
                $ps.RunspacePool = $pool
                [void]$ps.AddScript({
                    param($BaseUrl, $RelPath, $ExpectedSha, $TargetRoot)
                    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

                    $segments = $RelPath.Split('/') | ForEach-Object { [System.Uri]::EscapeDataString($_) }
                    $fileUrl = "$BaseUrl/" + ($segments -join '/')
                    $destPath = Join-Path $TargetRoot ($RelPath.Replace('/', '\'))
                    $parentDir = Split-Path $destPath -Parent
                    if (-not (Test-Path $parentDir)) {
                        New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
                    }

                    $tmpPath = "$destPath.tmp"
                    $maxRetries = 5
                    $lastErr = $null
                    for ($attempt = 1; $attempt -le $maxRetries; $attempt++) {
                        try {
                            $wc = New-Object System.Net.WebClient
                            $wc.Headers.Add("User-Agent", "TrimagosUpdater/1.0")
                            $wc.DownloadFile($fileUrl, $tmpPath)

                            $dlHash = (Get-FileHash -Path $tmpPath -Algorithm SHA256).Hash.ToLowerInvariant()
                            if ($dlHash -ne $ExpectedSha.ToLowerInvariant()) {
                                Remove-Item $tmpPath -Force -ErrorAction SilentlyContinue
                                throw "SHA-256 no coincide para $RelPath"
                            }
                            Move-Item -Path $tmpPath -Destination $destPath -Force
                            return $RelPath
                        } catch {
                            $lastErr = $_
                            Remove-Item $tmpPath -Force -ErrorAction SilentlyContinue
                            if ($attempt -lt $maxRetries) {
                                $waitMs = $attempt * (Get-Random -Minimum 900 -Maximum 2000)
                                Start-Sleep -Milliseconds $waitMs
                            }
                        }
                    }
                    throw $lastErr
                })
                [void]$ps.AddArgument($RepoRawBase)
                [void]$ps.AddArgument($item.path)
                [void]$ps.AddArgument($item.sha256)
                [void]$ps.AddArgument($ProfileDir)

                $jobs += [PSCustomObject]@{
                    Pipe   = $ps
                    Handle = $ps.BeginInvoke()
                    Path   = $item.path
                }
            }

            $done = 0
            $total = $jobs.Count
            $errors = @()
            foreach ($job in $jobs) {
                try {
                    [void]$job.Pipe.EndInvoke($job.Handle)
                    $done++
                    Write-Host ("  [{0}/{1}] {2}" -f $done, $total, $job.Path) -ForegroundColor Gray
                } catch {
                    $errors += "$($job.Path): $($_.Exception.Message)"
                } finally {
                    $job.Pipe.Dispose()
                }
            }
            $pool.Close()
            $pool.Dispose()

            if ($errors.Count -gt 0) {
                Write-Host "Hubo errores descargando algunos archivos:" -ForegroundColor Red
                $errors | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
                Read-Host "Presiona Enter para continuar de todos modos"
            } else {
                Write-Host "Actualizacion completada!" -ForegroundColor Green
            }
        }
    }
}

# 3. Abrir el Launcher de Minecraft
Write-Host "[3/3] Abriendo Minecraft Launcher..." -ForegroundColor Yellow

$launcherCandidates = @(
    (Join-Path $McDir "TLauncher.exe"),
    (Join-Path $env:USERPROFILE "Desktop\TLauncher.exe"),
    "C:\XboxGames\Minecraft Launcher\Content\Minecraft.exe",
    "C:\Program Files (x86)\Minecraft Launcher\MinecraftLauncher.exe",
    (Join-Path $McDir "SKlauncher.exe")
)

$foundLauncher = $launcherCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1

if ($foundLauncher) {
    Start-Process -FilePath $foundLauncher
    Start-Sleep -Seconds 2
} else {
    Write-Host "No encontre TLauncher.exe ni MinecraftLauncher.exe automaticamente." -ForegroundColor Yellow
    Write-Host "Tus mods ya estan actualizados en: $ProfileDir" -ForegroundColor Green
    Write-Host "Abre tu launcher manualmente para jugar." -ForegroundColor Cyan
    Read-Host "Presiona Enter para cerrar"
}
