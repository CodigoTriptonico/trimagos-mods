# Actualizar-Trimagos.ps1
# Sincroniza automaticamente mods/ y configs compartidas desde GitHub (Completa o Light)
# antes de abrir Minecraft (TLauncher / Launcher oficial / SKLauncher).

param(
    [ValidateSet('full', 'light')]
    [string]$Edition = 'full',
    [switch]$ForcePreset
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$RepoRawBase = "https://raw.githubusercontent.com/CodigoTriptonico/trimagos-mods/main"
$McDir       = Join-Path $env:APPDATA ".minecraft"
$ProfileDir  = Join-Path $McDir "versions\Modsitos"
$ModsDir     = Join-Path $ProfileDir "mods"
$ConfigDir   = Join-Path $ProfileDir "config"

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ("   Trimagos - Actualizador ({0})   " -f $Edition.ToUpper()) -ForegroundColor Cyan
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

$spanish = [Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -eq 'es'
$ui = @{}
function Add-Text([string]$Key, [string]$Es, [string]$En) {
    $ui[$Key] = if ($spanish) { $Es } else { $En }
}
Add-Text App 'Actualizar Mods' 'Update Mods'
Add-Text FullTitle 'Completa' 'Full'
Add-Text LightTitle 'Light (PC lenta)' 'Light (Low-end PC)'
Add-Text Check 'Comprobando tus mods…' 'Checking your mods…'
Add-Text Connect 'Conectando con GitHub…' 'Connecting to GitHub…'
Add-Text Manifest 'Descargar el manifiesto' 'Download manifest'
Add-Text Invalid 'El manifiesto del pack no es válido.' 'The pack manifest is invalid.'
Add-Text Verify 'Verificando archivos…' 'Verifying files…'
Add-Text Compare 'Comparando archivos en {0} ({1})…' 'Comparing files in {0} ({1})…'
Add-Text Verified 'Archivos verificados: {0}' 'Files verified: {0}'
Add-Text Changes 'Hay una actualización disponible ({0})' 'An update is available ({0})'
Add-Text Languages 'Activar traducciones de Trimagos' 'Enable Trimagos translations'
Add-Text LightPreset 'Aplicar optimización Light (partículas, niebla, gráficos y RAM automática)' 'Apply Light optimization (particles, fog, graphics & automatic RAM)'
Add-Text LightDone 'Modo Light aplicado y optimizado' 'Light mode applied and optimized'
Add-Text RamApplied 'RAM y Java optimizados ({0}): {1} MB (PC de {2} GB)' 'RAM & Java optimized ({0}): {1} MB ({2} GB PC)'
Add-Text RamTLauncherOpen 'Aviso: TLauncher está abierto; ciérralo y vuelve a ejecutar con -ForcePreset para que guarde la RAM.' 'Note: TLauncher is open; close it and re-run with -ForcePreset so RAM is saved.'
Add-Text Counts 'Archivos por descargar: {0} · Mods por quitar: {1}' 'Files to download: {0} · Mods to remove: {1}'
Add-Text Warning 'Confirma que este perfil usa Minecraft 26.3 con Fabric.' 'Make sure this profile uses Minecraft 26.3 with Fabric.'
Add-Text Updating 'Actualizando…' 'Updating…'
Add-Text Downloading 'Descargando archivos…' 'Downloading files…'
Add-Text Download 'Descargados: {0} de {1}' 'Downloaded: {0} of {1}'
Add-Text Updated 'Actualizado' 'Updated'
Add-Text Removed 'Eliminado' 'Removed'
Add-Text BadHash 'SHA-256 incorrecto' 'SHA-256 mismatch'
Add-Text Last 'Último intento' 'Last attempt'
Add-Text CheckFail 'No se pudo comprobar el perfil' 'Could not check this profile'
Add-Text Failed 'No se pudo completar la actualización' 'Update failed'
Add-Text Incomplete 'La verificación final falló' 'Final verification failed'
Add-Text CloseGame 'Cierra Minecraft en este perfil antes de actualizar.' 'Close Minecraft in this profile before updating.'
Add-Text Restore 'Restaurando la versión anterior' 'Restoring previous version'

$syncWorker = {
        param($State, $RepoRawBase, $ProfileDir, $ModsDir)
        $ErrorActionPreference = "Stop"
        $t = $State.Ui
        $edition = if ($State.Edition -eq 'light') { 'light' } else { 'full' }
        $isLight = ($edition -eq 'light')
        $editionName = if ($isLight) { $t.LightTitle } else { $t.FullTitle }
        $forcePreset = [bool]$State.ForcePreset
        $phase = $t.Manifest

        function Get-PackHash([string]$Path) {
            $stream = [IO.File]::OpenRead($Path)
            try {
                $sha = [Security.Cryptography.SHA256]::Create()
                try { return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-', '').ToLowerInvariant() }
                finally { $sha.Dispose() }
            } finally { $stream.Dispose() }
        }
        function Format-PackJson([string]$Json) {
            $Json = [regex]::Replace($Json, '\[\s+\]', '[]')
            $Json = [regex]::Replace($Json, '\{\s+\}', '{}')
            $lines = $Json -split "`r?`n"
            $out = [Collections.Generic.List[string]]::new($lines.Count)
            $indent = 0
            foreach ($line in $lines) {
                $trim = $line.Trim()
                if ($trim.Length -eq 0) { continue }
                if ($trim.StartsWith('}') -or $trim.StartsWith(']')) { $indent = [Math]::Max(0, $indent - 1) }
                $fixed = [regex]::Replace($trim, '^("(?:[^"\\]|\\.)*"):\s+', '$1: ')
                $out.Add(('  ' * $indent) + $fixed)
                if ($trim.EndsWith('{') -or $trim.EndsWith('[')) { $indent++ }
            }
            return ($out -join "`r`n")
        }
        function Test-InstalledFile($Item) {
            $path = Join-Path $ProfileDir ($Item.path.Replace('/', '\'))
            if (![IO.File]::Exists($path)) { return $false }
            $expected = $Item.sha256.ToLowerInvariant()
            if ((Get-PackHash $path) -eq $expected) { return $true }
            if ($Item.path -notin @('config/jade/jade.json','config/litematica.json')) { return $false }
            try {
                $obj = [IO.File]::ReadAllText($path) | ConvertFrom-Json
                if ($Item.path -eq 'config/jade/jade.json') { $obj.PSObject.Properties.Remove('history') }
                $rawJson = $obj | ConvertTo-Json -Depth 60
                $normJson = Format-PackJson $rawJson
                $sha = [Security.Cryptography.SHA256]::Create()
                try {
                    foreach ($candidate in @($rawJson, $normJson, $normJson.Replace("`r`n", "`n"))) {
                        $candHash = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($candidate))).Replace('-','').ToLowerInvariant()
                        if ($candHash -eq $expected) { return $true }
                    }
                    return $false
                }
                finally { $sha.Dispose() }
            } catch { return $false }
        }
        function Assert-ProfileClosed {
            $base = [IO.Path]::GetFullPath($ProfileDir).TrimEnd('\')
            foreach ($proc in Get-CimInstance Win32_Process -Filter "Name='javaw.exe' OR Name='java.exe'") {
                $cmd = $proc.CommandLine
                if (!$cmd) { continue }
                $match = [regex]::Match($cmd,'(?i)--gameDir(?:\s+|=)(?:"([^"]+)"|(\S+))')
                if ($match.Success) {
                    $dir = ($match.Groups[1].Value+$match.Groups[2].Value).TrimEnd('\')
                    if ($dir -eq $base -or $cmd.IndexOf($base,[StringComparison]::OrdinalIgnoreCase) -ge 0) { throw $t.CloseGame }
                } elseif ($cmd -match 'KnotClient|net\.minecraft\.client\.main\.Main' -and $cmd.IndexOf($base,[StringComparison]::OrdinalIgnoreCase) -ge 0) { throw $t.CloseGame }
            }
        }
        function Confirm-Relative([string]$Rel) {
            $allowedPattern = '^(mods/[^/]+\.jar|config/(subtle_effects/[^/]+\.toml|jade/(jade|hide-entities)\.json|litematica\.json|xaerohud\.txt|healthbars-client\.toml|bettercombat/client\.json5|confee\.toml|sodium-options\.json|entityculling\.json|moreculling\.toml|immediatelyfast\.json|flywheel-client\.json|create/client\.json|wilderwild/(misc|block)\.json5|betterend/client\.json|betternether/client\.json|iceandfire-client\.toml|lootr-client\.jsonc|jeg-client\.toml|travelersbackpack-client\.toml|xaero/(minimap|world-map)/profiles/default\.cfg)|resourcepacks/Trimagos-Idiomas\.zip|options\.txt|\.trimagos-light-preset\.json)$'
            if ($Rel -notmatch $allowedPattern -or $Rel -match '(\.\.|[\\:*?"<>|])') { throw $t.Invalid }
            $p = $ProfileDir
            foreach ($part in $Rel.Split('/')) {
                $p = Join-Path $p $part
                if ((Test-Path -LiteralPath $p) -and ((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw $t.Invalid }
            }
        }
        function Confirm-SourcePath([string]$Src) {
            if ($Src -notmatch '^(mods/[^/]+\.jar|(light-config/)?config/[A-Za-z0-9_./-]+\.(json|json5|jsonc|toml|txt|cfg)|resourcepacks/Trimagos-Idiomas\.zip)$' -or $Src -match '(\.\.|[\\:*?"<>|])') {
                throw $t.Invalid
            }
        }
        function Restore-Trimagos {
            $rows = Get-Content -LiteralPath $journal -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($row in $rows) {
                Confirm-Relative $row.path
                $target = Join-Path $ProfileDir ($row.path.Replace('/', '\'))
                $old = Join-Path $backup ($row.path.Replace('/', '\'))
                if ([IO.File]::Exists($old)) {
                    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $target))
                    if ([IO.File]::Exists($target)) { [IO.File]::Replace($old,$target,($old+'.reverted')) }
                    else { [IO.File]::Move($old,$target) }
                } elseif (!$row.existed -and [IO.File]::Exists($target) -and !(Test-Path -LiteralPath (Join-Path $stage ($row.path.Replace('/', '\'))))) {
                    if ($row.hash -and ((Get-PackHash $target) -ne $row.hash.ToLowerInvariant())) { throw "$target / $($t.Incomplete)" }
                    [IO.File]::Delete($target)
                }
            }
            [IO.File]::Delete($journal)
        }
        $lease = $null
        $workspace = Join-Path $ProfileDir '.trimagos-sync-v2'
        $stage = Join-Path $workspace 'stage'
        $backup = Join-Path $workspace 'backup'
        $journal = Join-Path $workspace 'pending.json'
        $presetMarkerPath = Join-Path $ProfileDir '.trimagos-light-preset.json'
        function Clear-Transaction {
            foreach ($folder in $stage,$backup) {
                if ([IO.Directory]::Exists($folder)) { Remove-Item -LiteralPath $folder -Recurse -Force }
            }
        }
        $started = $false
        try {
            foreach ($p in $workspace,$stage,$backup) {
                if ((Test-Path -LiteralPath $p) -and ((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw $t.Invalid }
            }
            [void][IO.Directory]::CreateDirectory($workspace)
            $lease = [IO.File]::Open((Join-Path $workspace 'lock'), 'OpenOrCreate','ReadWrite','None')
            if ([IO.File]::Exists($journal)) {
                Assert-ProfileClosed
                $phase = $t.Restore
                Restore-Trimagos
            }
            Clear-Transaction
            if ($State.Apply) { Assert-ProfileClosed }
            $phase = $t.Manifest
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $State.Logs.Enqueue($t.Connect)
            $cacheBust = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()

            $manifestFile = if ($isLight) { 'manifest-light.json' } else { 'manifest.json' }
            $manifest = $null
            $lastManifestErr = $null
            $mSources = @(
                @{ u = "https://api.github.com/repos/CodigoTriptonico/trimagos-mods/contents/$manifestFile"; h = @{ Accept = "application/vnd.github.raw"; "User-Agent" = "TrimagosUpdater/2.0" } },
                @{ u = "$RepoRawBase/$manifestFile?t=$cacheBust"; h = @{ "User-Agent" = "TrimagosUpdater/2.0" } }
            )
            foreach ($ms in $mSources) {
                try {
                    $manifest = Invoke-RestMethod -Uri $ms.u -Headers $ms.h -TimeoutSec 20
                    if ($manifest -is [string]) { $manifest = $manifest | ConvertFrom-Json }
                    if ($null -ne $manifest -and $null -ne $manifest.files) { break }
                } catch {
                    $lastManifestErr = $_
                }
            }
            if (!$manifest.files -or $manifest.fileCount -ne $manifest.files.Count -or $manifest.mcVersion -ne '26.3') {
                if ($lastManifestErr) { throw $lastManifestErr }
                throw $t.Invalid
            }

            $presetAlreadyApplied = $false
            if ($isLight -and !$forcePreset -and $manifest.presetHash -and [IO.File]::Exists($presetMarkerPath)) {
                try {
                    $savedMarker = [IO.File]::ReadAllText($presetMarkerPath, [Text.UTF8Encoding]::new($false)) | ConvertFrom-Json
                    if ($savedMarker -and $savedMarker.edition -eq 'light' -and $savedMarker.presetHash -eq $manifest.presetHash) {
                        $presetAlreadyApplied = $true
                    }
                } catch {}
            }
            $applyLightPreset = $isLight -and (!$presetAlreadyApplied)

            $State.Title = $t.Verify
            $State.Detail = $t.Compare -f (Split-Path $ProfileDir -Leaf), $editionName
            $State.Logs.Enqueue($State.Detail)
            $checked = 0
            $expectedPaths = @{}
            $toDownload = New-Object System.Collections.Generic.List[object]

            foreach ($entry in $manifest.files) {
                $relPath = $entry.path
                $srcPath = if ($entry.sourcePath) { [string]$entry.sourcePath } else { $relPath }
                $isPresetEntry = ($entry.preset -eq $true)
                $phase = "$($t.Verify) $relPath"
                if ($entry.sha256 -notmatch '^[0-9a-fA-F]{64}$') { throw $t.Invalid }
                Confirm-Relative $relPath
                Confirm-SourcePath $srcPath
                $keyLower = $relPath.ToLowerInvariant()
                if ($expectedPaths.ContainsKey($keyLower)) { throw $t.Invalid }
                $expectedPaths[$keyLower] = $true
                $localPath = Join-Path $ProfileDir ($relPath.Replace('/', '\'))
                $needFile = $false
                if ($isPresetEntry -and $presetAlreadyApplied) {
                    if (![IO.File]::Exists($localPath)) { $needFile = $true }
                } else {
                    if (!(Test-InstalledFile $entry)) { $needFile = $true }
                }
                if ($needFile) {
                    $toDownload.Add([PSCustomObject]@{
                        path       = $relPath
                        sourcePath = $srcPath
                        sha256     = $entry.sha256.ToLowerInvariant()
                        preset     = $isPresetEntry
                    })
                }
                $checked++
            }

            function Sync-TrimagosOptions([string]$Root, [bool]$Apply, [bool]$EnableLangPack, [bool]$ApplyOverrides, $Overrides, $DisabledPacks) {
                $path = Join-Path $Root 'options.txt'
                $utf = [Text.UTF8Encoding]::new($false,$true)
                $exists = [IO.File]::Exists($path)
                $raw = if ($exists) { [IO.File]::ReadAllText($path,$utf) } else { '' }
                $id = 'file/Trimagos-Idiomas.zip'
                $old = 'file/Modsitos - Espa' + [char]241 + 'ol - Iris y encantamientos.zip'
                $disableSet = @{}
                if ($ApplyOverrides -and $DisabledPacks) {
                    foreach ($dp in $DisabledPacks) {
                        if ($dp) { $disableSet[[string]$dp] = $true }
                    }
                }
                $updated = $raw

                if ($EnableLangPack -or ($ApplyOverrides -and $disableSet.Count -gt 0)) {
                    foreach ($field in 'resourcePacks','incompatibleResourcePacks') {
                        $line = [regex]::Match($updated,"(?m)^" + $field + ':([^\r\n]*)')
                        if (!$line.Success -and $field -eq 'incompatibleResourcePacks') { continue }
                        $items = @()
                        if ($line.Success) {
                            $json = $line.Groups[1].Value.Trim()
                            if (!$json.StartsWith('[') -or !$json.EndsWith(']')) { throw "options.txt / $field" }
                            $items = @(ConvertFrom-Json -InputObject $json -ErrorAction Stop | ForEach-Object { $_ } | Where-Object { $null -ne $_ })
                        }
                        $kept = @($items | Where-Object {
                            $_ -cne $id -and $_ -cne $old -and (-not $disableSet.ContainsKey([string]$_))
                        })
                        if ($field -eq 'resourcePacks') {
                            if (!$line.Success -and !($kept -ccontains 'vanilla')) { $kept = @('vanilla') + $kept }
                            if ($EnableLangPack) {
                                if ($items -ccontains $id -and $items.Count -eq ($kept.Count + 1)) { continue }
                                $kept += $id
                            } elseif ($items.Count -eq $kept.Count) {
                                continue
                            }
                        } elseif ($items.Count -eq $kept.Count) {
                            continue
                        }
                        $replacement = $field + ':' + (ConvertTo-Json -InputObject $kept -Compress)
                        if ($line.Success) {
                            $updated = $updated.Remove($line.Index,$line.Length).Insert($line.Index,$replacement)
                        } else {
                            if ($updated.Length -and !$updated.EndsWith("`n")) { $updated += "`r`n" }
                            $updated += $replacement + "`r`n"
                        }
                    }
                }

                if ($ApplyOverrides -and $Overrides) {
                    foreach ($prop in $Overrides.PSObject.Properties) {
                        $k = [string]$prop.Name
                        $v = [string]$prop.Value
                        $escapedKey = [regex]::Escape($k)
                        $rx = [regex]::Match($updated, "(?m)^$escapedKey`:[^\r\n]*")
                        $newLine = "$k`:$v"
                        if ($rx.Success) {
                            if ($rx.Value -cne $newLine) {
                                $updated = $updated.Remove($rx.Index, $rx.Length).Insert($rx.Index, $newLine)
                            }
                        } else {
                            if ($updated.Length -and !$updated.EndsWith("`n")) { $updated += "`r`n" }
                            $updated += $newLine + "`r`n"
                        }
                    }
                }

                if ($updated -ceq $raw) { return $false }
                if ($Apply) {
                    $tmp = $path + '.' + [guid]::NewGuid().ToString('N')
                    try {
                        [IO.File]::WriteAllText($tmp,$updated,$utf)
                        if ($exists) {
                            if ([IO.File]::ReadAllText($path,$utf) -cne $raw) { throw "options.txt changed" }
                            [IO.File]::Replace($tmp,$path,($path+'.trimagos.bak'))
                        } else { [IO.File]::Move($tmp,$path) }
                    } finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
                }
                return $true
            }

            $hasLangPack = ($manifest.files.path -contains 'resourcepacks/Trimagos-Idiomas.zip')
            $needOptionsSync = Sync-TrimagosOptions $ProfileDir $false $hasLangPack $applyLightPreset $manifest.optionsOverrides $manifest.disabledResourcePacks
            $needRemoveLightMarker = (!$isLight) -and [IO.File]::Exists($presetMarkerPath)

            $obsolete = @()
            if (Test-Path -LiteralPath $ModsDir) {
                Get-ChildItem -LiteralPath $ModsDir -File -Filter *.jar | ForEach-Object {
                    $rel = ("mods/" + $_.Name).ToLowerInvariant()
                    if (-not $expectedPaths.ContainsKey($rel)) {
                        $obsolete += $_
                    }
                }
            }

            if ($toDownload.Count -gt 0) {
                $phase = $State.Title = $t.Downloading
                $initial = [System.Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
                $initial.Commands.Add([System.Management.Automation.Runspaces.SessionStateFunctionEntry]::new('Get-PackHash', ${function:Get-PackHash}.ToString()))
                $pool = [runspacefactory]::CreateRunspacePool(1, 3, $initial, $Host)
                $pool.Open()
                $jobs = @()
                foreach ($item in $toDownload) {
                    $subPs = [powershell]::Create()
                    $subPs.RunspacePool = $pool
                    [void]$subPs.AddScript({
                        param($BaseUrl, $SourceRelPath, $DestRelPath, $ExpectedSha, $TargetRoot, $Text)
                        $ErrorActionPreference = "Stop"
                        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                        $segments = $SourceRelPath.Split('/') | ForEach-Object { [System.Uri]::EscapeDataString($_) }
                        $fileUrl = "$BaseUrl/" + ($segments -join '/')
                        $destPath = Join-Path $TargetRoot ($DestRelPath.Replace('/', '\'))
                        $parentDir = Split-Path $destPath -Parent
                        [void][IO.Directory]::CreateDirectory($parentDir)
                        $tmpPath = "$destPath.tmp"
                        $lastErr = $null
                        $firstErr = $null
                        for ($attempt = 1; $attempt -le 5; $attempt++) {
                            try {
                                $wc = New-Object System.Net.WebClient
                                $wc.Headers.Add("User-Agent", "TrimagosUpdater/2.0")
                                $url = $fileUrl
                                if ($attempt -eq 3 -or $attempt -eq 5) {
                                    $wc.Headers.Add("Accept", "application/vnd.github.raw")
                                    $url = "https://api.github.com/repos/CodigoTriptonico/trimagos-mods/contents/" + ($segments -join '/')
                                } elseif ($attempt -gt 1) {
                                    $url = "$fileUrl?v=$ExpectedSha"
                                }
                                try { $wc.DownloadFile($url, $tmpPath) } finally { $wc.Dispose() }
                                $dlHash = Get-PackHash $tmpPath
                                if ($dlHash -ne $ExpectedSha) {
                                    Remove-Item -LiteralPath $tmpPath -Force -ErrorAction SilentlyContinue
                                    throw "$($Text.BadHash): $DestRelPath"
                                }
                                Move-Item -LiteralPath $tmpPath -Destination $destPath -Force
                                return $DestRelPath
                            } catch {
                                $lastErr = $_.Exception.GetBaseException().Message
                                if ($attempt -eq 1) { $firstErr = $lastErr }
                                Remove-Item -LiteralPath $tmpPath -Force -ErrorAction SilentlyContinue
                                if ($attempt -lt 5) { Start-Sleep -Milliseconds ($attempt * (Get-Random -Minimum 900 -Maximum 2000)) }
                            }
                        }
                        if ($firstErr -ne $lastErr) { throw "$firstErr | $($Text.Last): $lastErr" }
                        throw $lastErr
                    })
                    [void]$subPs.AddArgument($RepoRawBase)
                    [void]$subPs.AddArgument($item.sourcePath)
                    [void]$subPs.AddArgument($item.path)
                    [void]$subPs.AddArgument($item.sha256)
                    [void]$subPs.AddArgument($stage)
                    [void]$subPs.AddArgument($t)
                    $jobs += [PSCustomObject]@{ Pipe = $subPs; Handle = $subPs.BeginInvoke(); Path = $item.path }
                }

                $errs = @()
                foreach ($job in $jobs) {
                    try {
                        [void]$job.Pipe.EndInvoke($job.Handle)
                        $State.Logs.Enqueue("+ $($t.Updated): $($job.Path)")
                    } catch {
                        $errs += "$($job.Path): $($_.Exception.GetBaseException().Message)"
                        $State.Logs.Enqueue("ERROR $($job.Path): $($_.Exception.Message)")
                    } finally {
                        $job.Pipe.Dispose()
                    }
                }
                $pool.Close()
                $pool.Dispose()

                if ($errs.Count -gt 0) {
                    $State.Failures = $errs
                    return
                }
            }

            Assert-ProfileClosed
            $plan = @()
            $downloadedMap = @{}
            foreach ($item in $toDownload) {
                $rel = $item.path
                $downloadedMap[$rel.ToLowerInvariant()] = $true
                $phase = "$($t.Verify) $rel"
                $stagedFile = Join-Path $stage ($rel.Replace('/', '\'))
                if ((Get-PackHash $stagedFile) -ne $item.sha256) { throw $t.BadHash }
                $liveFile = Join-Path $ProfileDir ($rel.Replace('/', '\'))
                $hash = $item.sha256
                if ($rel -eq 'config/jade/jade.json' -and [IO.File]::Exists($liveFile)) {
                    $history = $null
                    try { $history = ([IO.File]::ReadAllText($liveFile) | ConvertFrom-Json).history } catch {}
                    if ($null -ne $history) {
                        $obj = [IO.File]::ReadAllText($stagedFile) | ConvertFrom-Json
                        Add-Member -InputObject $obj -NotePropertyName history -NotePropertyValue $history -Force
                        [IO.File]::WriteAllText($stagedFile,(Format-PackJson ($obj | ConvertTo-Json -Depth 60)),[Text.UTF8Encoding]::new($false))
                        $hash = Get-PackHash $stagedFile
                    }
                }
                $plan += @{ path = $rel; existed = [IO.File]::Exists($liveFile); hash = $hash }
            }
            foreach ($file in $obsolete) {
                $rel = 'mods/' + $file.Name
                Confirm-Relative $rel
                $plan += @{ path = $rel; existed = $true; hash = '' }
            }
            if ($needOptionsSync) {
                $phase = if ($applyLightPreset) { $t.LightPreset } else { $t.Languages }
                $opt = Join-Path $ProfileDir 'options.txt'
                if ($applyLightPreset -and [IO.File]::Exists($opt)) {
                    $preLightBak = Join-Path $ProfileDir 'options.txt.pre-light.bak'
                    if (![IO.File]::Exists($preLightBak)) {
                        [IO.File]::Copy($opt, $preLightBak)
                    }
                }
                $newOpt = Join-Path $stage 'options.txt'
                [void][IO.Directory]::CreateDirectory($stage)
                if ([IO.File]::Exists($opt)) { [IO.File]::Copy($opt, $newOpt, $true) }
                [void](Sync-TrimagosOptions $stage $true $hasLangPack $applyLightPreset $manifest.optionsOverrides $manifest.disabledResourcePacks)
                $plan += @{ path = 'options.txt'; existed = [IO.File]::Exists($opt); hash = (Get-PackHash $newOpt) }
            }
            if ($isLight -and $manifest.presetHash -and $applyLightPreset) {
                [void][IO.Directory]::CreateDirectory($stage)
                $markerStaged = Join-Path $stage '.trimagos-light-preset.json'
                $markerObj = [ordered]@{
                    edition    = 'light'
                    presetHash = $manifest.presetHash
                    appliedAt  = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss')
                }
                [IO.File]::WriteAllText($markerStaged, ($markerObj | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
                $plan += @{ path = '.trimagos-light-preset.json'; existed = [IO.File]::Exists($presetMarkerPath); hash = (Get-PackHash $markerStaged) }
            } elseif ($needRemoveLightMarker) {
                $plan += @{ path = '.trimagos-light-preset.json'; existed = $true; hash = '' }
            }

            if ($plan.Count) {
                $phase = $t.Updating
                Assert-ProfileClosed
                [IO.File]::WriteAllText(($journal+'.new'),(ConvertTo-Json -InputObject $plan -Compress),[Text.UTF8Encoding]::new($false))
                [IO.File]::Move(($journal+'.new'),$journal)
                $started = $true
                foreach ($row in $plan) {
                    $phase = "$($t.Updating) $($row.path)"
                    $target = Join-Path $ProfileDir ($row.path.Replace('/', '\'))
                    $old = Join-Path $backup ($row.path.Replace('/', '\'))
                    $new = Join-Path $stage ($row.path.Replace('/', '\'))
                    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $target))
                    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $old))
                    if (!$row.hash) {
                        [IO.File]::Move($target,$old)
                        if ($row.path -like 'mods/*') { $State.Logs.Enqueue("- $($t.Removed): $($row.path)") }
                    } elseif ($row.existed) { [IO.File]::Replace($new,$target,$old) }
                    else { [IO.File]::Move($new,$target) }
                }
            }

            foreach ($entry in $manifest.files) {
                $phase = "$($t.Verify) $($entry.path)"
                $isPresetEntry = ($entry.preset -eq $true)
                if ($isPresetEntry -and $presetAlreadyApplied -and (-not $downloadedMap.ContainsKey($entry.path.ToLowerInvariant()))) {
                    $lp = Join-Path $ProfileDir ($entry.path.Replace('/', '\'))
                    if (![IO.File]::Exists($lp)) { throw $t.Incomplete }
                } else {
                    if (!(Test-InstalledFile $entry)) { throw $t.Incomplete }
                }
            }
            if ($needOptionsSync -and (Sync-TrimagosOptions $ProfileDir $false $hasLangPack $applyLightPreset $manifest.optionsOverrides $manifest.disabledResourcePacks)) {
                throw $t.Incomplete
            }
            if ($started) { [IO.File]::Delete($journal); $started = $false }
            if ($applyLightPreset) {
                try {
                    $totalBytes = (Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory
                    $totalGB = [math]::Round($totalBytes / 1GB, 1)
                    if ($totalGB -le 4.5) { $maxMB = 2560; $minMB = 1024 }
                    elseif ($totalGB -le 6.5) { $maxMB = 3072; $minMB = 1024 }
                    elseif ($totalGB -le 9.0) { $maxMB = 4096; $minMB = 1024 }
                    elseif ($totalGB -le 13.0) { $maxMB = 5120; $minMB = 1536 }
                    else { $maxMB = 6144; $minMB = 2048 }
                    $g1Flags = '-XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=50 -XX:+UnlockExperimentalVMOptions -XX:G1NewSizePercent=20 -XX:G1ReservePercent=20 -XX:G1HeapRegionSize=16M -XX:+DisableExplicitGC -XX:+UseStringDeduplication'
                    $utf8NoBom = [Text.UTF8Encoding]::new($false)
                    $updatedLaunchers = New-Object System.Collections.Generic.List[string]

                    $tlProps = Join-Path $env:APPDATA '.tlauncher\tlauncher-2.0.properties'
                    if ([IO.File]::Exists($tlProps)) {
                        $tlBak = "$tlProps.pre-light.bak"
                        if (![IO.File]::Exists($tlBak)) { [IO.File]::Copy($tlProps, $tlBak) }
                        $tlText = [IO.File]::ReadAllText($tlProps, $utf8NoBom)
                        $escArgs = $g1Flags.Replace('\', '\\').Replace(':', '\:').Replace('=', '\=')
                        foreach ($kv in @(@('minecraft.memory.ram3', "$maxMB"), @('minecraft.javaargs', $escArgs))) {
                            $ek = [regex]::Escape($kv[0])
                            $m = [regex]::Match($tlText, "(?m)^$ek=[^\r\n]*")
                            $nl = "$($kv[0])=$($kv[1])"
                            if ($m.Success) { $tlText = $tlText.Remove($m.Index, $m.Length).Insert($m.Index, $nl) }
                            else {
                                if ($tlText.Length -and !$tlText.EndsWith("`n")) { $tlText += "`r`n" }
                                $tlText += "$nl`r`n"
                            }
                        }
                        [IO.File]::WriteAllText($tlProps, $tlText, $utf8NoBom)
                        $updatedLaunchers.Add('TLauncher')
                        $tlRunning = @(Get-CimInstance Win32_Process -Filter "Name='TLauncher.exe' OR Name='javaw.exe' OR Name='java.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.Name -ieq 'TLauncher.exe' -or ($_.CommandLine -and $_.CommandLine -match 'TLauncher') })
                        if ($tlRunning.Count -gt 0) { $State.Logs.Enqueue($t.RamTLauncherOpen) }
                    }

                    $profName = Split-Path $ProfileDir -Leaf
                    $profNorm = [IO.Path]::GetFullPath($ProfileDir).TrimEnd('\')
                    $lpCandidates = New-Object System.Collections.Generic.List[string]
                    $parent1 = Split-Path $ProfileDir -Parent
                    if ($parent1 -and (Split-Path $parent1 -Leaf) -ieq 'versions') {
                        $parentMc = Split-Path $parent1 -Parent
                        if ($parentMc) { $lpCandidates.Add((Join-Path $parentMc 'launcher_profiles.json')) }
                    }
                    $defaultLp = Join-Path $env:APPDATA '.minecraft\launcher_profiles.json'
                    if (!$lpCandidates.Contains($defaultLp)) { $lpCandidates.Add($defaultLp) }
                    $fullJvmArgs = "-Xmx${maxMB}M -Xms${minMB}M $g1Flags"
                    foreach ($lpPath in $lpCandidates) {
                        if (![IO.File]::Exists($lpPath)) { continue }
                        try {
                            $lpObj = [IO.File]::ReadAllText($lpPath, $utf8NoBom) | ConvertFrom-Json
                            if (!$lpObj -or !$lpObj.profiles) { continue }
                            $touched = $false
                            foreach ($pProp in $lpObj.profiles.PSObject.Properties) {
                                $pVal = $pProp.Value
                                $matchDir = ($pVal.gameDir -and ([IO.Path]::GetFullPath([string]$pVal.gameDir).TrimEnd('\') -ieq $profNorm))
                                $matchVer = ($pVal.lastVersionId -ieq $profName) -or ($pVal.name -ieq $profName)
                                if ($matchDir -or $matchVer) {
                                    Add-Member -InputObject $pVal -NotePropertyName javaArgs -NotePropertyValue $fullJvmArgs -Force
                                    $touched = $true
                                }
                            }
                            if ($touched) {
                                $lpBak = "$lpPath.pre-light.bak"
                                if (![IO.File]::Exists($lpBak)) { [IO.File]::Copy($lpPath, $lpBak) }
                                [IO.File]::WriteAllText($lpPath, (Format-PackJson ($lpObj | ConvertTo-Json -Depth 30)), $utf8NoBom)
                                if (!$updatedLaunchers.Contains('Minecraft Launcher')) { $updatedLaunchers.Add('Minecraft Launcher') }
                            }
                        } catch {}
                    }

                    foreach ($cfgCand in @((Join-Path $ProfileDir 'instance.cfg'), (Join-Path (Split-Path $ProfileDir -Parent) 'instance.cfg'))) {
                        if (![IO.File]::Exists($cfgCand)) { continue }
                        $cfgBak = "$cfgCand.pre-light.bak"
                        if (![IO.File]::Exists($cfgBak)) { [IO.File]::Copy($cfgCand, $cfgBak) }
                        $cfgText = [IO.File]::ReadAllText($cfgCand, $utf8NoBom)
                        foreach ($kv in @(
                            @('OverrideMemory', 'true'),
                            @('MinMemAlloc', "$minMB"),
                            @('MaxMemAlloc', "$maxMB"),
                            @('OverrideJavaArgs', 'true'),
                            @('JvmArgs', $g1Flags)
                        )) {
                            $ek = [regex]::Escape($kv[0])
                            $m = [regex]::Match($cfgText, "(?m)^$ek=[^\r\n]*")
                            $nl = "$($kv[0])=$($kv[1])"
                            if ($m.Success) { $cfgText = $cfgText.Remove($m.Index, $m.Length).Insert($m.Index, $nl) }
                            else {
                                if ($cfgText.Length -and !$cfgText.EndsWith("`n")) { $cfgText += "`r`n" }
                                $cfgText += "$nl`r`n"
                            }
                        }
                        [IO.File]::WriteAllText($cfgCand, $cfgText, $utf8NoBom)
                        if (!$updatedLaunchers.Contains('Prism/MultiMC')) { $updatedLaunchers.Add('Prism/MultiMC') }
                    }

                    if ($updatedLaunchers.Count -gt 0) {
                        $State.Logs.Enqueue("✓ " + ($t.RamApplied -f ($updatedLaunchers -join ', '), $maxMB, $totalGB))
                    }
                } catch {}
                $State.Logs.Enqueue("✓ " + $t.LightDone)
            }
            $State.Logs.Enqueue(($t.Verified -f $checked))
            $State.Success = $true
        } catch {
            $State.Failures = @("${phase}: $($_.Exception.Message)")
            $State.Logs.Enqueue("ERROR: $($_.Exception.Message)")
            $State.Success = $false
            if ($started) {
                try { Restore-Trimagos; $State.Logs.Enqueue($t.Restore) }
                catch { $State.Failures += "$($t.Restore) ($journal): $($_.Exception.Message)" }
            }
        } finally {
            if ($lease) {
                try { if (![IO.File]::Exists($journal)) { Clear-Transaction } }
                catch { $State.Logs.Enqueue($_.Exception.Message) }
                finally { $lease.Dispose() }
            }
            $State.Done = $true
        }
}

$state = @{
    Ui          = $ui
    Apply       = $true
    Edition     = $Edition
    ForcePreset = [bool]$ForcePreset
    Logs        = [System.Collections.Concurrent.ConcurrentQueue[string]]::new()
    Success     = $false
    Failures    = @()
}
& $syncWorker $state $RepoRawBase $ProfileDir $ModsDir
$msg = $null
while ($state.Logs.TryDequeue([ref]$msg)) { Write-Host $msg }
if (!$state.Success) { throw ($state.Failures -join [Environment]::NewLine) }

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
