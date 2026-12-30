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

$spanish = [Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -eq 'es'
$ui = @{}
function Add-Text([string]$Key, [string]$Es, [string]$En) {
    $ui[$Key] = if ($spanish) { $Es } else { $En }
}
Add-Text App 'Actualizar Mods' 'Update Mods'
Add-Text Pack 'Pack para Minecraft 26.3 Fabric' 'Minecraft 26.3 Fabric pack'
Add-Text Profile 'Versión o perfil de Minecraft' 'Minecraft version or profile'
Add-Text Refresh 'Volver a buscar' 'Refresh'
Add-Text Browse 'Cambiar carpeta' 'Change folder'
Add-Text Unknown 'Versión sin identificar' 'Unknown version'
Add-Text NoFolder 'Sin carpeta seleccionada' 'No folder selected'
Add-Text Choose 'Elige el perfil donde juegas con Trimagos' 'Choose your Trimagos profile'
Add-Text Hint 'Si no aparece en la lista, usa Cambiar carpeta.' 'If your profile is missing, select Change folder.'
Add-Text Folder 'Carpeta' 'Folder'
Add-Text Incompatible 'Perfil incompatible con el pack' 'Incompatible profile'
Add-Text Requires 'Elige un perfil de Minecraft 26.3 con Fabric.' 'Choose a Minecraft 26.3 profile with Fabric.'
Add-Text Copy 'Copiar error' 'Copy error'
Add-Text CopyAll 'Copiar errores' 'Copy errors'
Add-Text Copied '¡Copiado!' 'Copied!'
Add-Text Shortcut 'Usa Ctrl+C' 'Press Ctrl+C'
Add-Text Pick 'Selecciona la carpeta de tu perfil de Minecraft.' 'Select your Minecraft profile folder.'
Add-Text SaveFail 'No se pudo guardar el perfil seleccionado' 'Could not save the selected profile'
Add-Text Check 'Comprobando tus mods…' 'Checking your mods…'
Add-Text Connect 'Conectando con GitHub…' 'Connecting to GitHub…'
Add-Text Manifest 'Descargar el manifiesto' 'Download manifest'
Add-Text Invalid 'El manifiesto del pack no es válido.' 'The pack manifest is invalid.'
Add-Text Verify 'Verificando archivos…' 'Verifying files…'
Add-Text Compare 'Comparando archivos en {0}…' 'Comparing files in {0}…'
Add-Text Verified 'Archivos verificados: {0}' 'Files verified: {0}'
Add-Text Changes 'Hay una actualización disponible' 'An update is available'
Add-Text Languages 'Activar traducciones de Trimagos' 'Enable Trimagos translations'
Add-Text Counts 'Archivos por descargar: {0} · Mods por quitar: {1}' 'Files to download: {0} · Mods to remove: {1}'
Add-Text Warning 'Confirma que este perfil usa Minecraft 26.3 con Fabric.' 'Make sure this profile uses Minecraft 26.3 with Fabric.'
Add-Text Update 'Actualizar' 'Update'
Add-Text Updating 'Actualizando…' 'Updating…'
Add-Text Downloading 'Descargando archivos…' 'Downloading files…'
Add-Text Download 'Descargados: {0} de {1}' 'Downloaded: {0} of {1}'
Add-Text Updated 'Actualizado' 'Updated'
Add-Text Removed 'Eliminado' 'Removed'
Add-Text Removing 'Quitando mods obsoletos…' 'Removing outdated mods…'
Add-Text BadHash 'SHA-256 incorrecto' 'SHA-256 mismatch'
Add-Text Last 'Último intento' 'Last attempt'
Add-Text CheckFail 'No se pudo comprobar el perfil' 'Could not check this profile'
Add-Text Failed 'No se pudo completar la actualización' 'Update failed'
Add-Text Retry 'Reintentar' 'Retry'
Add-Text Ready '¡Ya estás al día!' 'You''re up to date!'
Add-Text Play 'Puedes cerrar esta ventana y entrar al juego.' 'You can close this window and start playing.'
Add-Text Done 'Listo para jugar' 'Ready to play'
Add-Text Incomplete 'La verificación final falló' 'Final verification failed'
Add-Text CloseGame 'Cierra Minecraft en este perfil antes de actualizar.' 'Close Minecraft in this profile before updating.'
Add-Text Restore 'Restaurando la versión anterior' 'Restoring previous version'
Add-Text Internal 'Error interno' 'Internal error'

$syncWorker = {
        param($State, $RepoRawBase, $ProfileDir, $ModsDir)
        $ErrorActionPreference = "Stop"
        $t = $State.Ui
        $phase = $t.Manifest
        # The standalone launcher may not have the Get-FileHash module on its search path.
        function Get-PackHash([string]$Path) {
            $stream = [IO.File]::OpenRead($Path)
            try {
                $sha = [Security.Cryptography.SHA256]::Create()
                try { return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-', '') }
                finally { $sha.Dispose() }
            } finally { $stream.Dispose() }
        }
        # Keep one writer per profile. A pending journal is replayed before comparing files.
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
        # Match the publisher's JSON representation without sending Jade history to friends.
        function Test-InstalledFile($Item) {
            $path=Join-Path $ProfileDir $Item.path
            if (![IO.File]::Exists($path)) {return $false}
            if ((Get-PackHash $path) -eq $Item.sha256) {return $true}
            if ($Item.path -notin @('config/jade/jade.json','config/litematica.json')) {return $false}
            try {
                $obj = [IO.File]::ReadAllText($path) | ConvertFrom-Json
                if ($Item.path -eq 'config/jade/jade.json') { $obj.PSObject.Properties.Remove('history') }
                $rawJson = $obj | ConvertTo-Json -Depth 60
                $normJson = Format-PackJson $rawJson
                $sha=[Security.Cryptography.SHA256]::Create()
                try {
                    foreach ($candidate in @($rawJson, $normJson, $normJson.Replace("`r`n", "`n"))) {
                        if ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($candidate))).Replace('-','') -eq $Item.sha256) { return $true }
                    }
                    return $false
                }
                finally {$sha.Dispose()}
            } catch {return $false}
        }
        function Assert-ProfileClosed {
            $base = [IO.Path]::GetFullPath($ProfileDir).TrimEnd('\')
            foreach ($proc in Get-CimInstance Win32_Process -Filter "Name='javaw.exe' OR Name='java.exe'") {
                $cmd = $proc.CommandLine
                if (!$cmd) { continue }
                $match = [regex]::Match($cmd,'(?i)--gameDir(?:\s+|=)(?:"([^"]+)"|(\S+))')
                if ($match.Success) {
                    $dir = ($match.Groups[1].Value+$match.Groups[2].Value).TrimEnd('\')
                    if ($dir -eq $base -or $cmd.IndexOf($base,[StringComparison]::OrdinalIgnoreCase) -ge 0) {throw $t.CloseGame}
                } elseif ($cmd -match 'KnotClient|net\.minecraft\.client\.main\.Main' -and $cmd.IndexOf($base,[StringComparison]::OrdinalIgnoreCase) -ge 0) { throw $t.CloseGame }
            }
        }
        function Confirm-Relative([string]$Rel) {
            if ($Rel -notmatch '^(mods/[^/]+\.jar|config/(subtle_effects/[^/]+\.toml|jade/(jade|hide-entities)\.json|litematica\.json|xaerohud\.txt|healthbars-client\.toml|bettercombat/client\.json5)|resourcepacks/Trimagos-Idiomas\.zip|options\.txt)$' -or $Rel -match '(\.\.|[\\:*?"<>|])') { throw $t.Invalid }
            $p = $ProfileDir
            foreach ($part in $Rel.Split('/')) {
                $p=Join-Path $p $part
                if ((Test-Path -LiteralPath $p) -and ((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw $t.Invalid }
            }
        }
        function Restore-Trimagos {
            $rows = Get-Content -LiteralPath $journal -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($row in $rows) {
                Confirm-Relative $row.path
                $target = Join-Path $ProfileDir $row.path
                $old = Join-Path $backup $row.path
                if ([IO.File]::Exists($old)) {
                    if ([IO.File]::Exists($target)) { [IO.File]::Replace($old,$target,($old+'.reverted')) }
                    else { [IO.File]::Move($old,$target) }
                } elseif (!$row.existed -and [IO.File]::Exists($target) -and !(Test-Path -LiteralPath (Join-Path $stage $row.path))) {
                    if ((Get-PackHash $target) -ne $row.hash) { throw "$target / $($t.Incomplete)" }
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
        function Clear-Transaction {
            foreach ($folder in $stage,$backup) {
                if ([IO.Directory]::Exists($folder)) { Remove-Item -LiteralPath $folder -Recurse -Force }
            }
        }
        try {
            foreach ($p in $workspace,$stage,$backup) {
                if ((Test-Path -LiteralPath $p) -and ((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {throw $t.Invalid}
            }
            [void][IO.Directory]::CreateDirectory($workspace)
            $lease=[IO.File]::Open((Join-Path $workspace 'lock'), 'OpenOrCreate','ReadWrite','None')
            if ([IO.File]::Exists($journal)) {
                Assert-ProfileClosed
                $phase=$t.Restore
                Restore-Trimagos
            }
            Clear-Transaction
            if ($State.Apply) {Assert-ProfileClosed}
            $phase=$t.Manifest
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $State.Logs.Enqueue($t.Connect)
            $cacheBust = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()

            $manifest = $null
            $mSources = @(
                @{ u = "https://api.github.com/repos/CodigoTriptonico/trimagos-mods/contents/manifest.json"; h = @{ Accept = "application/vnd.github.raw"; "User-Agent" = "TrimagosUpdater/1.0" } },
                @{ u = "$RepoRawBase/manifest.json?t=$cacheBust"; h = @{ "User-Agent" = "TrimagosUpdater/1.0" } }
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
            $State.Title = $t.Verify
            $State.Detail = $t.Compare -f (Split-Path $ProfileDir -Leaf)
            $State.Logs.Enqueue($State.Detail)
            $checked = 0
            $expectedPaths = @{}
            $toDownload = New-Object System.Collections.Generic.List[object]

            foreach ($entry in $manifest.files) {
                $relPath = $entry.path
                $phase = "$($t.Verify) $relPath"
                if ($relPath -notmatch '^(mods/[^/]+\.jar|config/.+|resourcepacks/Trimagos-Idiomas\.zip)$' -or $relPath -match '(\.\.|[\\:])' -or $entry.sha256 -notmatch '^[0-9a-f]{64}$') { throw $t.Invalid }
                Confirm-Relative $relPath
                if ($expectedPaths.ContainsKey($relPath)) {throw $t.Invalid}
                $expectedPaths[$relPath.ToLowerInvariant()] = $true
                $localPath = Join-Path $ProfileDir ($relPath.Replace('/', '\'))
                if (!(Test-InstalledFile $entry)) { $toDownload.Add($entry) }
                $checked++
                if (!$State.Apply) { $State.Percent = [int](100 * $checked / $manifest.fileCount) }
            }
            function Sync-TrimagosLanguagePack([string]$Root, [bool]$Apply) {
                $path = Join-Path $Root 'options.txt'
                $utf = [Text.UTF8Encoding]::new($false,$true)
                $exists = [IO.File]::Exists($path)
                $raw = if ($exists) { [IO.File]::ReadAllText($path,$utf) } else { '' }
                $id = 'file/Trimagos-Idiomas.zip'
                $old = 'file/Modsitos - Espa' + [char]241 + 'ol - Iris y encantamientos.zip'
                $updated = $raw
                foreach ($field in 'resourcePacks','incompatibleResourcePacks') {
                    $line = [regex]::Match($updated,"(?m)^" + $field + ':([^\r\n]*)')
                    if (!$line.Success -and $field -eq 'incompatibleResourcePacks') {continue}
                    $items = @()
                    if ($line.Success) {
                        $json = $line.Groups[1].Value.Trim()
                        if (!$json.StartsWith('[') -or !$json.EndsWith(']')) {throw "options.txt / $field"}
                        $items = @(ConvertFrom-Json -InputObject $json -ErrorAction Stop | ForEach-Object { $_ } | Where-Object { $null -ne $_ })
                    }
                    $kept = @($items | Where-Object { $_ -cne $id -and $_ -cne $old })
                    if ($field -eq 'resourcePacks') {
                        if ($items -ccontains $id -and $items.Count -eq ($kept.Count+1)) {continue}
                        $kept += $id
                    } elseif ($items.Count -eq $kept.Count) {continue}
                    $replacement = $field + ':' + (ConvertTo-Json -InputObject $kept -Compress)
                    if ($line.Success) {
                        $updated = $updated.Remove($line.Index,$line.Length).Insert($line.Index,$replacement)
                    } else {
                        if ($updated.Length -and !$updated.EndsWith("`n")) { $updated += "`r`n" }
                        $updated += $replacement + "`r`n"
                    }
                }
                if ($updated -ceq $raw) {return $false}
                if ($Apply) {
                    $tmp = $path + '.' + [guid]::NewGuid().ToString('N')
                    try {
                        [IO.File]::WriteAllText($tmp,$updated,$utf)
                        if ($exists) {
                            if ([IO.File]::ReadAllText($path,$utf) -cne $raw) {throw "options.txt changed"}
                            [IO.File]::Replace($tmp,$path,($path+'.trimagos.bak'))
                        } else { [IO.File]::Move($tmp,$path) }
                    } finally { if ([IO.File]::Exists($tmp)) {[IO.File]::Delete($tmp)} }
                }
                return $true
            }
            $activatePack = ($manifest.files.path -contains 'resourcepacks/Trimagos-Idiomas.zip') -and (Sync-TrimagosLanguagePack $ProfileDir $false)
            $obsolete = @()
            if (Test-Path -LiteralPath $ModsDir) {
                Get-ChildItem -LiteralPath $ModsDir -File -Filter *.jar | ForEach-Object {
                    $rel = ("mods/" + $_.Name).ToLowerInvariant()
                    if (-not $expectedPaths.ContainsKey($rel)) {
                        $obsolete += $_
                    }
                }
            }

            if (!$State.Apply) {
                if ($toDownload.Count -or $obsolete.Count -or $activatePack) {
                    $State.Pending = $true
                    $State.Title = $t.Changes
                    $State.Detail = $t.Counts -f $toDownload.Count, $obsolete.Count
                    if ($activatePack) { $State.Detail += "`n" + $t.Languages }
                    if ($State.Unconfirmed) { $State.Detail += "`n" + $t.Warning }
                    $State.Logs.Enqueue($State.Detail)
                    foreach ($file in $obsolete) { $State.Logs.Enqueue("- " + $file.Name) }
                } else { $State.Logs.Enqueue(($t.Verified -f $checked)) }
                $State.Success = $true
                return
            }

            if ($toDownload.Count -gt 0) {
                    $phase = $State.Title = $t.Downloading
                    $State.Detail = $t.Download -f 0, $toDownload.Count
                    $initial = [System.Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
                    $initial.Commands.Add([System.Management.Automation.Runspaces.SessionStateFunctionEntry]::new('Get-PackHash', ${function:Get-PackHash}.ToString()))
                    $pool = [runspacefactory]::CreateRunspacePool(1, 3, $initial, $Host)
                    $pool.Open()
                    $jobs = @()
                    foreach ($item in $toDownload) {
                        $subPs = [powershell]::Create()
                        $subPs.RunspacePool = $pool
                        [void]$subPs.AddScript({
                            param($BaseUrl, $RelPath, $ExpectedSha, $TargetRoot, $Text)
                            $ErrorActionPreference = "Stop"
                            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                            $segments = $RelPath.Split('/') | ForEach-Object { [System.Uri]::EscapeDataString($_) }
                            $fileUrl = "$BaseUrl/" + ($segments -join '/')
                            $destPath = Join-Path $TargetRoot ($RelPath.Replace('/', '\'))
                            $parentDir = Split-Path $destPath -Parent
                            [void][IO.Directory]::CreateDirectory($parentDir)
                            $tmpPath = "$destPath.tmp"
                            $lastErr = $null
                            for ($attempt = 1; $attempt -le 5; $attempt++) {
                                try {
                                    $wc = New-Object System.Net.WebClient
                                    $wc.Headers.Add("User-Agent", "TrimagosUpdater/1.0")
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
                                        throw "$($Text.BadHash): $RelPath"
                                    }
                                    Move-Item -LiteralPath $tmpPath -Destination $destPath -Force
                                    return $RelPath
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
                        [void]$subPs.AddArgument($item.path)
                        [void]$subPs.AddArgument($item.sha256)
                        [void]$subPs.AddArgument($stage)
                        [void]$subPs.AddArgument($t)
                        $jobs += [PSCustomObject]@{ Pipe = $subPs; Handle = $subPs.BeginInvoke(); Path = $item.path }
                    }

                    $doneCount = 0
                    $totalCount = $jobs.Count
                    $errs = @()
                    foreach ($job in $jobs) {
                        try {
                            [void]$job.Pipe.EndInvoke($job.Handle)
                            $doneCount++
                            $State.Percent = [int][math]::Round(($doneCount / $totalCount) * 95)
                            $State.Detail = $t.Download -f $doneCount, $totalCount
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
                        $State.Title = "$($t.Failed) ($($errs.Count))"
                        $State.Failures = $errs
                        return
                    }
            }
            # No live file is touched until the complete batch has passed verification.
            Assert-ProfileClosed
            $plan = @()
            foreach ($item in $toDownload) {
                $rel = $item.path
                $phase = "$($t.Verify) $rel"
                if ((Get-PackHash (Join-Path $stage $rel)) -ne $item.sha256) {throw $t.BadHash}
                $liveFile=Join-Path $ProfileDir $rel
                $hash=$item.sha256
                if ($rel -eq 'config/jade/jade.json' -and [IO.File]::Exists($liveFile)) {
                    $history=$null
                    try { $history=([IO.File]::ReadAllText($liveFile) | ConvertFrom-Json).history } catch {}
                    if ($null -ne $history) {
                        $fresh=Join-Path $stage $rel
                        $obj=[IO.File]::ReadAllText($fresh) | ConvertFrom-Json
                        Add-Member -InputObject $obj -NotePropertyName history -NotePropertyValue $history -Force
                        [IO.File]::WriteAllText($fresh,(Format-PackJson ($obj | ConvertTo-Json -Depth 60)),[Text.UTF8Encoding]::new($false))
                        $hash=Get-PackHash $fresh
                    }
                }
                $plan += @{path=$rel;existed=[IO.File]::Exists($liveFile);hash=$hash}
            }
            foreach ($file in $obsolete) {
                $rel='mods/'+$file.Name
                Confirm-Relative $rel
                $plan += @{path=$rel;existed=$true;hash=''}
            }
            if ($activatePack) {
                $phase=$t.Languages
                $opt=Join-Path $ProfileDir 'options.txt'
                $newOpt=Join-Path $stage 'options.txt'
                [void][IO.Directory]::CreateDirectory($stage)
                if ([IO.File]::Exists($opt)) {[IO.File]::Copy($opt,$newOpt)}
                [void](Sync-TrimagosLanguagePack $stage $true)
                $plan += @{path='options.txt';existed=[IO.File]::Exists($opt);hash=(Get-PackHash $newOpt)}
            }
            if ($plan.Count) {
                $phase=$t.Updating
                Assert-ProfileClosed
                [IO.File]::WriteAllText(($journal+'.new'),(ConvertTo-Json -InputObject $plan -Compress),[Text.UTF8Encoding]::new($false))
                [IO.File]::Move(($journal+'.new'),$journal)
                $started=$true
                foreach ($row in $plan) {
                    $phase = "$($t.Updating) $($row.path)"
                    $target=Join-Path $ProfileDir $row.path
                    $old=Join-Path $backup $row.path
                    $new=Join-Path $stage $row.path
                    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $target))
                    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $old))
                    if (!$row.hash) {
                        [IO.File]::Move($target,$old)
                        $State.Logs.Enqueue("- $($t.Removed): $($row.path)")
                    } elseif ($row.existed) { [IO.File]::Replace($new,$target,$old) }
                    else { [IO.File]::Move($new,$target) }
                }
            }
            $State.Title=$t.Verify
            foreach ($entry in $manifest.files) {
                $phase = "$($t.Verify) $($entry.path)"
                if (!(Test-InstalledFile $entry)) {throw $t.Incomplete}
            }
            if ($activatePack -and (Sync-TrimagosLanguagePack $ProfileDir $false)) {throw $t.Incomplete}
            if ($started) { [IO.File]::Delete($journal); $started=$false }
            $State.Logs.Enqueue(($t.Verified -f $checked))
            $State.Success = $true
        } catch {
            $State.Title = if ($State.Apply) { $t.Failed } else { $t.CheckFail }
            $State.Failures = @("${phase}: $($_.Exception.Message)")
            $State.Detail = $_.Exception.Message
            $State.Logs.Enqueue("ERROR: $($_.Exception.Message)")
            $State.Success = $false
            if ($started) {
                try { Restore-Trimagos; $State.Logs.Enqueue($t.Restore) }
                catch { $State.Failures += "$($t.Restore) ($journal): $($_.Exception.Message)" }
            }
        } finally {
            if ($lease) {
                try { if (![IO.File]::Exists($journal)) {Clear-Transaction} }
                catch { $State.Logs.Enqueue($_.Exception.Message) }
                finally { $lease.Dispose() }
            }
            $State.Done = $true
        }
}

$state=@{Ui=$ui;Apply=$true;Logs=[System.Collections.Concurrent.ConcurrentQueue[string]]::new();Success=$false}
& $syncWorker $state $RepoRawBase $ProfileDir $ModsDir
$msg=$null
while ($state.Logs.TryDequeue([ref]$msg)) {Write-Host $msg}
if (!$state.Success) {throw ($state.Failures -join [Environment]::NewLine)}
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
