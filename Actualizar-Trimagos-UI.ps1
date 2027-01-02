# Actualizar-Trimagos-UI.ps1
# Interfaz grafica (WPF) para que los amigos actualicen sus mods con un clic (Completa o Light).

# Use the Windows display language, independently of regional number formats.
$spanish = [Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -eq 'es'
$ui = @{}
function Add-Text([string]$Key, [string]$Es, [string]$En) {
    $ui[$Key] = if ($spanish) { $Es } else { $En }
}
Add-Text App 'Actualizar Mods' 'Update Mods'
Add-Text Pack 'Pack para Minecraft 26.3 Fabric' 'Minecraft 26.3 Fabric pack'
Add-Text Profile 'Versión o perfil de Minecraft' 'Minecraft version or profile'
Add-Text Edition 'Versión del pack' 'Pack edition'
Add-Text FullTitle 'Completa' 'Full'
Add-Text FullDesc 'Todos los mods y efectos visuales' 'All mods and visual effects'
Add-Text LightTitle 'Light (PC lenta)' 'Light (Low-end PC)'
Add-Text LightDesc 'Solo lo esencial + interfaz · Gráficos al mínimo' 'Essential + UI · Minimum graphics'
Add-Text ReapplyLight 'Reaplicar ajustes Light' 'Reapply Light settings'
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
Add-Text Compare 'Comparando archivos en {0} ({1})…' 'Comparing files in {0} ({1})…'
Add-Text Verified 'Archivos verificados: {0}' 'Files verified: {0}'
Add-Text Changes 'Hay una actualización disponible ({0})' 'An update is available ({0})'
Add-Text Languages 'Activar traducciones de Trimagos' 'Enable Trimagos translations'
Add-Text LightPreset 'Aplicar optimización Light (partículas, niebla, gráficos y RAM automática)' 'Apply Light optimization (particles, fog, graphics & automatic RAM)'
Add-Text LightDone 'Modo Light aplicado y optimizado' 'Light mode applied and optimized'
Add-Text RamApplied 'RAM y Java optimizados ({0}): {1} MB (PC de {2} GB)' 'RAM & Java optimized ({0}): {1} MB ({2} GB PC)'
Add-Text RamTLauncherOpen 'Aviso: TLauncher está abierto; ciérralo y pulsa Reaplicar ajustes Light para que guarde la RAM.' 'Note: TLauncher is open; close it and click Reapply Light settings so RAM is saved.'
Add-Text Counts 'Archivos por descargar: {0} · Mods por quitar: {1}' 'Files to download: {0} · Mods to remove: {1}'
Add-Text Warning 'Confirma que este perfil usa Minecraft 26.3 con Fabric.' 'Make sure this profile uses Minecraft 26.3 with Fabric.'
Add-Text Update 'Actualizar' 'Update'
Add-Text UpdateFull 'Actualizar · Versión Completa' 'Update · Full Edition'
Add-Text UpdateLight 'Instalar / Actualizar · Versión Light' 'Install / Update · Light Edition'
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
Add-Text PlayLight 'Versión Light lista y optimizada para PC lenta. ¡Ya puedes entrar!' 'Light edition ready and optimized for low-end PCs. You can play now!'
Add-Text Done 'Listo para jugar' 'Ready to play'
Add-Text Incomplete 'La verificación final falló' 'Final verification failed'
Add-Text CloseGame 'Cierra Minecraft en este perfil antes de actualizar.' 'Close Minecraft in this profile before updating.'
Add-Text Restore 'Restaurando la versión anterior' 'Restoring previous version'
Add-Text Internal 'Error interno' 'Internal error'

$syncWorker = {
        param($State, $RepoRawBase, $ProfileDir, $ModsDir)
        $ErrorActionPreference = "Stop"
        $t = $State.Ui
        $edition = if ($State.Edition -eq 'light') { 'light' } else { 'full' }
        $isLight = ($edition -eq 'light')
        $editionName = if ($isLight) { $t.LightTitle } else { $t.FullTitle }
        $forcePreset = [bool]$State.ForcePreset
        $phase = $t.Manifest

        # The standalone launcher may not have the Get-FileHash module on its search path.
        function Get-PackHash([string]$Path) {
            $stream = [IO.File]::OpenRead($Path)
            try {
                $sha = [Security.Cryptography.SHA256]::Create()
                try { return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-', '').ToLowerInvariant() }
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
                if (!$State.Apply) { $State.Percent = [int](100 * $checked / $manifest.fileCount) }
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

            if (!$State.Apply) {
                if ($toDownload.Count -or $obsolete.Count -or $needOptionsSync -or $applyLightPreset -or $needRemoveLightMarker) {
                    $State.Pending = $true
                    $State.Title = $t.Changes -f $editionName
                    $State.Detail = $t.Counts -f $toDownload.Count, $obsolete.Count
                    if ($applyLightPreset) {
                        $State.Detail += "`n" + $t.LightPreset
                    } elseif ($needOptionsSync) {
                        $State.Detail += "`n" + $t.Languages
                    }
                    if ($State.Unconfirmed) { $State.Detail += "`n" + $t.Warning }
                    $State.Logs.Enqueue($State.Detail)
                    foreach ($file in $obsolete) { $State.Logs.Enqueue("- " + $file.Name) }
                } else {
                    $State.Logs.Enqueue(($t.Verified -f $checked))
                }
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

            $State.Title = $t.Verify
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

                    # 1. TLauncher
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

                    # 2. Official Minecraft Launcher / SKLauncher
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

                    # 3. Prism Launcher / MultiMC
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
                try { if (![IO.File]::Exists($journal)) { Clear-Transaction } }
                catch { $State.Logs.Enqueue($_.Exception.Message) }
                finally { $lease.Dispose() }
            }
            $State.Done = $true
        }
}

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$RepoRawBase = "https://raw.githubusercontent.com/CodigoTriptonico/trimagos-mods/main"
$McDir       = Join-Path $env:APPDATA ".minecraft"
$VersionsDir = Join-Path $McDir "versions"
$AppCfgDir   = Join-Path $env:LOCALAPPDATA "TrimagosUpdater"
$AppCfgFile  = Join-Path $AppCfgDir "config.json"

$script:ProfileDir = $null
$script:Edition    = 'full'
$script:SavedEdition = $null
if (Test-Path $AppCfgFile) {
    try {
        $savedCfg = Get-Content $AppCfgFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($savedCfg -and -not [string]::IsNullOrWhiteSpace($savedCfg.profileDir)) {
            $script:ProfileDir = $savedCfg.profileDir
        }
        if ($savedCfg -and $savedCfg.edition -in @('full','light')) {
            $script:Edition = $savedCfg.edition
            $script:SavedEdition = $savedCfg.edition
        }
    } catch {}
}

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Trimagos · $($ui.App)"
        Height="640" Width="600"
        WindowStartupLocation="CenterScreen"
        ResizeMode="CanMinimize"
        Background="#0F172A" Foreground="#F8FAFC"
        FontFamily="Segoe UI">
    <Window.Resources>
        <Style x:Key="RoundedBtn" TargetType="Button">
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bg" Background="{TemplateBinding Background}" CornerRadius="8" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bg" Property="Opacity" Value="0.88"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="bg" Property="Opacity" Value="0.5"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style x:Key="EditionCardBtn" TargetType="Button">
            <Setter Property="Foreground" Value="#F8FAFC"/>
            <Setter Property="BorderThickness" Value="1.5"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="card" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="10" Padding="12,9">
                            <ContentPresenter HorizontalAlignment="Stretch" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="card" Property="Opacity" Value="0.92"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="card" Property="Opacity" Value="0.5"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>
    <Grid Margin="22">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <!-- Header -->
        <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="0,0,0,14">
            <Border Width="48" Height="48" CornerRadius="10" ClipToBounds="True" BorderBrush="#F472B6" BorderThickness="1.5" Margin="0,0,14,0">
                <Image x:Name="HeaderIcon" Stretch="UniformToFill" RenderOptions.BitmapScalingMode="NearestNeighbor"/>
            </Border>
            <StackPanel VerticalAlignment="Center">
                <TextBlock Text="Trimagos · $($ui.App)" FontSize="22" FontWeight="Bold" Foreground="#F8FAFC"/>
                <TextBlock Text="$($ui.Pack) · v2.0" FontSize="12" Foreground="#94A3B8" Margin="0,2,0,0"/>
            </StackPanel>
        </StackPanel>

        <!-- Profile, Edition & Status Card -->
        <StackPanel Grid.Row="1">
            <TextBlock Text="$($ui.Profile)" FontWeight="SemiBold" Margin="0,0,0,5"/>
            <DockPanel Margin="0,0,0,12">
                <Button DockPanel.Dock="Right" x:Name="RefreshBtn" Content="$($ui.Refresh)" Style="{StaticResource RoundedBtn}" Padding="10,5" Margin="8,0,0,0" Background="#334155"/>
                <ComboBox x:Name="ProfileList" DisplayMemberPath="Label" Foreground="#0F172A" Height="32" VerticalContentAlignment="Center" MaxDropDownHeight="240"/>
            </DockPanel>

            <TextBlock Text="$($ui.Edition)" FontWeight="SemiBold" Margin="0,0,0,6"/>
            <Grid Margin="0,0,0,12">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="10"/>
                    <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <Button x:Name="FullEditionBtn" Grid.Column="0" Style="{StaticResource EditionCardBtn}" Background="#1E293B" BorderBrush="#334155">
                    <StackPanel>
                        <TextBlock x:Name="FullEditionTitle" Text="$($ui.FullTitle)" FontSize="13.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                        <TextBlock Text="$($ui.FullDesc)" FontSize="11" Foreground="#CBD5E1" TextWrapping="Wrap" Margin="0,2,0,0"/>
                    </StackPanel>
                </Button>
                <Button x:Name="LightEditionBtn" Grid.Column="2" Style="{StaticResource EditionCardBtn}" Background="#1E293B" BorderBrush="#334155">
                    <StackPanel>
                        <TextBlock x:Name="LightEditionTitle" Text="$($ui.LightTitle)" FontSize="13.5" FontWeight="Bold" Foreground="#F8FAFC"/>
                        <TextBlock Text="$($ui.LightDesc)" FontSize="11" Foreground="#CBD5E1" TextWrapping="Wrap" Margin="0,2,0,0"/>
                    </StackPanel>
                </Button>
            </Grid>

            <Border Background="#1E293B" BorderBrush="#334155" BorderThickness="1" CornerRadius="10" Padding="14" Margin="0,0,0,14">
                <StackPanel>
                    <TextBlock x:Name="StatusTitle" Text="$($ui.Choose)" FontSize="14" FontWeight="SemiBold" Foreground="#E2E8F0"/>
                    <TextBlock x:Name="StatusDetail" TextWrapping="Wrap" MaxHeight="60" Text="$($ui.Hint)" FontSize="12" Foreground="#94A3B8" Margin="0,4,0,0"/>
                </StackPanel>
            </Border>
        </StackPanel>

        <!-- Button & Progress -->
        <Grid Grid.Row="2" Height="46" Margin="0,0,0,14">
            <Button x:Name="UpdateBtn" Style="{StaticResource RoundedBtn}" Content="$($ui.Update)" IsEnabled="False" FontSize="15" Background="#3B82F6"/>
            <Grid x:Name="BusyPanel" Visibility="Collapsed">
                <ProgressBar x:Name="Progress" Background="#1E293B" Foreground="#2563EB" BorderThickness="0" Maximum="100"/>
                <TextBlock x:Name="BusyText" VerticalAlignment="Center" HorizontalAlignment="Center" FontWeight="Bold" FontSize="15" Foreground="White"/>
            </Grid>
            <Border x:Name="ReadyPanel" Background="#064E3B" CornerRadius="8" Visibility="Collapsed">
                <TextBlock Text="✓  $($ui.Done)" Foreground="#A7F3D0" FontSize="15" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
        </Grid>

        <!-- Log Box -->
        <Border Grid.Row="3" Background="#020617" CornerRadius="10" Padding="10" BorderBrush="#334155" BorderThickness="1">
            <TextBox x:Name="LogBox" Background="Transparent" Foreground="#CBD5E1" BorderThickness="0"
                     IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"
                     FontFamily="Consolas" FontSize="11.5"/>
        </Border>

        <!-- Footer / Folder Picker -->
        <Grid Grid.Row="4" Margin="0,10,0,0">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <TextBlock x:Name="PathText" Grid.Column="0" Text="" FontSize="11" Foreground="#94A3B8" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" Margin="0,0,10,0"/>
            <StackPanel Grid.Column="1" Orientation="Horizontal">
                <Button x:Name="ReapplyLightBtn" Style="{StaticResource RoundedBtn}" Content="$($ui.ReapplyLight)" Visibility="Collapsed" Padding="10,5" Margin="0,0,8,0" FontSize="11" Background="#047857"/>
                <Button x:Name="CopyBtn" Style="{StaticResource RoundedBtn}" Content="$($ui.Copy)" Visibility="Collapsed" Padding="12,5" Margin="0,0,8,0" FontSize="12" Background="#BE185D"/>
                <Button x:Name="BrowseBtn" Style="{StaticResource RoundedBtn}" Content="$($ui.Browse)" Padding="10,5" FontSize="11" Background="#334155"/>
            </StackPanel>
        </Grid>
    </Grid>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)

$HeaderIcon = $window.FindName("HeaderIcon")
try {
    $iconCache = Join-Path $env:TEMP "trimagos-server-icon.png"
    $hasValidIcon = (Test-Path $iconCache) -and ((Get-Item $iconCache).Length -gt 100)
    if (-not $hasValidIcon) {
        $iconTmp = "$iconCache.tmp"
        $iconUrls = @(
            @{ u = "https://api.github.com/repos/CodigoTriptonico/trimagos-mods/contents/server-icon.png"; h = @{ Accept = "application/vnd.github.raw"; "User-Agent" = "TrimagosUpdater/2.0" } },
            @{ u = "$RepoRawBase/server-icon.png"; h = @{ "User-Agent" = "TrimagosUpdater/2.0" } }
        )
        foreach ($iu in $iconUrls) {
            try {
                Invoke-WebRequest -Uri $iu.u -Headers $iu.h -OutFile $iconTmp -UseBasicParsing -TimeoutSec 10
                if ((Test-Path $iconTmp) -and ((Get-Item $iconTmp).Length -gt 100)) {
                    Move-Item -Path $iconTmp -Destination $iconCache -Force
                    $hasValidIcon = $true
                    break
                }
            } catch {
                Remove-Item $iconTmp -Force -ErrorAction SilentlyContinue
            }
        }
    }
    if ($hasValidIcon) {
        $bmp = New-Object System.Windows.Media.Imaging.BitmapImage
        $bmp.BeginInit()
        $bmp.UriSource = [Uri]$iconCache
        $bmp.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $bmp.EndInit()
        $HeaderIcon.Source = $bmp
        $window.Icon = $bmp
    }
} catch {}

$StatusTitle      = $window.FindName("StatusTitle")
$StatusDetail     = $window.FindName("StatusDetail")
$UpdateBtn        = $window.FindName("UpdateBtn")
$Progress         = $window.FindName("Progress")
$BusyPanel        = $window.FindName("BusyPanel")
$BusyText         = $window.FindName("BusyText")
$ReadyPanel       = $window.FindName("ReadyPanel")
$LogBox           = $window.FindName("LogBox")
$PathText         = $window.FindName("PathText")
$BrowseBtn        = $window.FindName("BrowseBtn")
$ProfileList      = $window.FindName("ProfileList")
$RefreshBtn       = $window.FindName("RefreshBtn")
$FullEditionBtn   = $window.FindName("FullEditionBtn")
$LightEditionBtn  = $window.FindName("LightEditionBtn")
$FullEditionTitle = $window.FindName("FullEditionTitle")
$LightEditionTitle = $window.FindName("LightEditionTitle")
$ReapplyLightBtn  = $window.FindName("ReapplyLightBtn")
Add-Type -AssemblyName System.IO.Compression.FileSystem

$bc = New-Object System.Windows.Media.BrushConverter
function Update-EditionVisuals {
    if ($script:Edition -eq 'light') {
        $FullEditionBtn.Background  = $bc.ConvertFromString("#1E293B")
        $FullEditionBtn.BorderBrush = $bc.ConvertFromString("#334155")
        $FullEditionTitle.Text      = $ui.FullTitle
        $LightEditionBtn.Background  = $bc.ConvertFromString("#065F46")
        $LightEditionBtn.BorderBrush = $bc.ConvertFromString("#34D399")
        $LightEditionTitle.Text      = "✓  $($ui.LightTitle)"
        $UpdateBtn.Background        = $bc.ConvertFromString("#059669")
        $Progress.Foreground         = $bc.ConvertFromString("#10B981")
    } else {
        $FullEditionBtn.Background  = $bc.ConvertFromString("#1D4ED8")
        $FullEditionBtn.BorderBrush = $bc.ConvertFromString("#60A5FA")
        $FullEditionTitle.Text      = "✓  $($ui.FullTitle)"
        $LightEditionBtn.Background  = $bc.ConvertFromString("#1E293B")
        $LightEditionBtn.BorderBrush = $bc.ConvertFromString("#334155")
        $LightEditionTitle.Text      = $ui.LightTitle
        $UpdateBtn.Background        = $bc.ConvertFromString("#3B82F6")
        $Progress.Foreground         = $bc.ConvertFromString("#2563EB")
    }
}
Update-EditionVisuals

function Get-GameProfile([string]$Path) {
    $name = Split-Path $Path -Leaf
    $meta = $null
    $version = $null
    $loader = $null
    try {
        $meta = Get-Content -LiteralPath (Join-Path $Path "$name.json") -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    } catch {}
    $jar = Join-Path $Path "$name.jar"
    if (Test-Path -LiteralPath $jar -PathType Leaf) {
        try {
            $zip = [IO.Compression.ZipFile]::OpenRead($jar)
            try {
                $entry = $zip.GetEntry("version.json")
                if ($entry -and $entry.Length -lt 65536) {
                    $reader = [IO.StreamReader]::new($entry.Open())
                    try { $version = ($reader.ReadToEnd() | ConvertFrom-Json -ErrorAction Stop).id }
                    finally { $reader.Dispose() }
                }
            } finally { $zip.Dispose() }
        } catch {}
    }
    foreach ($id in @($meta.inheritsFrom, $meta.jar, $meta.id, $name)) {
        if (!$version -and $id -match '^(?:fabric-loader-[\d.]+-)?(\d+\.\d+(?:\.\d+)?)$') { $version = $Matches[1] }
    }
    foreach ($lib in $meta.libraries) {
        if ($lib.name -match '^net\.fabricmc:fabric-loader:([^:]+)') { $loader = "Fabric $($Matches[1])"; break }
        if ($lib.name -match '^net\.neoforged:neoforge:') { $loader = "NeoForge" }
        if ($lib.name -match '^net\.minecraftforge:forge:') { $loader = "Forge" }
    }
    if (!$loader -and $meta.mainClass -like 'net.fabricmc.*') { $loader = 'Fabric' }
    $label = if ($version) { "$name  ·  Minecraft $version" } else { "$name  ·  $($ui.Unknown)" }
    if ($loader) { $label += "  ·  $loader" }
    [pscustomobject]@{ Path=$Path; Label=$label; Version=$version; Loader=$loader }
}

function Select-GameProfile {
    $item = $ProfileList.SelectedItem
    if ($item.Path -ne $script:ProfileDir) {
        $LogBox.Clear()
        $Progress.Value = 0
        $window.FindName("CopyBtn").Visibility = "Collapsed"
    }
    $script:ProfileDir = $item.Path
    if ($item -and !$script:SavedEdition -and [IO.File]::Exists((Join-Path $item.Path '.trimagos-light-preset.json'))) {
        $script:Edition = 'light'
        Update-EditionVisuals
    }
    $script:canUpdate = $false
    $UpdateBtn.Visibility = "Visible"
    $ReadyPanel.Visibility = $BusyPanel.Visibility = $ReapplyLightBtn.Visibility = "Collapsed"
    $UpdateBtn.Content = if ($script:Edition -eq 'light') { $ui.UpdateLight } else { $ui.UpdateFull }
    $UpdateBtn.IsEnabled = $false
    $StatusTitle.Foreground = "#E2E8F0"
    $PathText.Text = $ui.NoFolder
    $PathText.ToolTip = $null
    $ProfileList.ToolTip = $null
    if (!$item) {
        $StatusTitle.Text = $ui.Choose
        $StatusDetail.Text = $ui.Hint
        return
    }
    $PathText.Text = "$($ui.Folder): $($item.Path)"
    $PathText.ToolTip = $item.Path
    $ProfileList.ToolTip = $item.Path
    if (($item.Version -and $item.Version -ne '26.3') -or $item.Loader -in @('Forge','NeoForge')) {
        $StatusTitle.Text = $ui.Incompatible
        $StatusDetail.Text = $ui.Requires
        return
    }
    Start-Sync -Apply $false
}

function Set-Edition([string]$NewEdition) {
    if ($script:isRunning -or $script:Edition -eq $NewEdition) { return }
    $script:Edition = $NewEdition
    $script:SavedEdition = $NewEdition
    Update-EditionVisuals
    if ($ProfileList.SelectedItem) {
        Select-GameProfile
    }
}
$FullEditionBtn.Add_Click({ Set-Edition 'full' })
$LightEditionBtn.Add_Click({ Set-Edition 'light' })

function Find-GameProfiles([string]$Preferred) {
    if ($Preferred -and (Split-Path $Preferred -Leaf) -eq 'versions') {
        if (Test-Path -LiteralPath $Preferred -PathType Container) { $script:VersionsDir = $Preferred }
        $Preferred = $null
    }
    $script:loadingProfiles = $true
    $ProfileList.Items.Clear()
    $folders = @(Get-ChildItem -LiteralPath $VersionsDir -Directory -ErrorAction SilentlyContinue | Sort-Object Name)
    $paths = @($folders.FullName)
    if ($Preferred -and $Preferred -notin $paths -and (Test-Path -LiteralPath $Preferred -PathType Container)) { $paths += $Preferred }
    foreach ($path in $paths) {
        if (!$path) { continue }
        $index = $ProfileList.Items.Add((Get-GameProfile $path))
        if ($path -eq $Preferred) { $ProfileList.SelectedIndex = $index }
    }
    if (!$Preferred -and $ProfileList.Items.Count -eq 1 -and $ProfileList.Items[0].Version -eq '26.3' -and $ProfileList.Items[0].Loader -like 'Fabric*') {
        $ProfileList.SelectedIndex = 0
    }
    $script:loadingProfiles = $false
    Select-GameProfile
}
$ProfileList.Add_SelectionChanged({ if (!$script:loadingProfiles) { Select-GameProfile } })
$RefreshBtn.Add_Click({ Find-GameProfiles $script:ProfileDir })

$CopyBtn = $window.FindName("CopyBtn")
function Show-UpdateErrors([string[]]$Messages) {
    $StatusTitle.Foreground = "#F87171"
    $StatusDetail.Text = $Messages[0]
    $script:errorReport = "Trimagos v2.0 ($($script:Edition)) | Minecraft 26.3 | $($StatusTitle.Text)`r`n" + ($Messages -join "`r`n")
    $script:errorReport = $script:errorReport.Replace($env:USERPROFILE, '%USERPROFILE%')
    $LogBox.Text = $script:errorReport + "`r`n`r`n" + $LogBox.Text
    $LogBox.ScrollToHome()
    $CopyBtn.Content = if ($Messages.Count -gt 1) { $ui.CopyAll } else { $ui.Copy }
    $CopyBtn.Visibility = "Visible"
}
$CopyBtn.Add_Click({
    try {
        [Windows.Forms.Clipboard]::SetDataObject($script:errorReport, $true, 5, 100)
        $CopyBtn.Content = $ui.Copied
    } catch {
        $LogBox.Focus()
        $LogBox.Select(0, $script:errorReport.Length)
        $CopyBtn.Content = $ui.Shortcut
    }
})

$BrowseBtn.Add_Click({
    if ($script:isRunning) { return }
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = $ui.Pick
    if ($script:ProfileDir -and (Test-Path -LiteralPath $script:ProfileDir)) {
        $dlg.SelectedPath = $script:ProfileDir
    } elseif (Test-Path $VersionsDir) {
        $dlg.SelectedPath = $VersionsDir
    } elseif (Test-Path $McDir) {
        $dlg.SelectedPath = $McDir
    }
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $chosen = $dlg.SelectedPath.TrimEnd('\')
        if ((Split-Path $chosen -Leaf) -ieq "mods" -and (Split-Path (Split-Path $chosen -Parent) -Leaf) -ine "versions") {
            $chosen = Split-Path $chosen -Parent
        }
        if ((Split-Path $chosen -Leaf) -ieq "versions") { $script:VersionsDir = $chosen; Find-GameProfiles $null; return }
        Find-GameProfiles $chosen
    }
})

function Save-ProfileChoice {
    try {
        if (-not (Test-Path $AppCfgDir)) { New-Item -ItemType Directory -Path $AppCfgDir -Force | Out-Null }
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        $cfgJson = ([ordered]@{ profileDir = $script:ProfileDir; edition = $script:Edition } | ConvertTo-Json)
        [System.IO.File]::WriteAllText($AppCfgFile, $cfgJson, $utf8NoBom)
    }
    catch { Append-Log "$($ui.SaveFail): $($_.Exception.Message)" }
}

function Append-Log([string]$msg) {
    $LogBox.AppendText("$msg`r`n")
    $LogBox.ScrollToEnd()
}

$script:isRunning = $false
function Start-Sync([bool]$Apply, [bool]$ForcePreset = $false) {
    if ($script:isRunning -or ($Apply -and !$script:canUpdate -and !$ForcePreset)) { return }
    if (!(Test-Path -LiteralPath $script:ProfileDir -PathType Container)) { Find-GameProfiles $script:ProfileDir; return }
    $script:isRunning = $true
    $ProfileList.IsEnabled = $RefreshBtn.IsEnabled = $BrowseBtn.IsEnabled = $FullEditionBtn.IsEnabled = $LightEditionBtn.IsEnabled = $false
    $UpdateBtn.IsEnabled = $false
    $Progress.Value = 0
    $Progress.IsIndeterminate = $true
    $LogBox.Clear()
    if ($Apply) { Save-ProfileChoice }
    $script:canUpdate = $false
    $UpdateBtn.Visibility = $ReadyPanel.Visibility = $ReapplyLightBtn.Visibility = "Collapsed"
    $BusyPanel.Visibility = "Visible"
    $BusyText.Text = if ($Apply) { $ui.Updating } else { $ui.Check }
    $CopyBtn.Visibility = "Collapsed"
    $script:errorReport = $null
    $StatusTitle.Text = $BusyText.Text
    $StatusTitle.Foreground = "#FBBF24"
    $StatusDetail.Text = $ui.Connect

    $script:syncState = [hashtable]::Synchronized(@{
        Logs        = New-Object System.Collections.Concurrent.ConcurrentQueue[string]
        Failures    = @()
        Done        = $false
        Success     = $false
        Percent     = 0
        Title       = $BusyText.Text
        Detail      = $ui.Connect
        Apply       = $Apply
        Edition     = $script:Edition
        ForcePreset = $ForcePreset
        Pending     = $false
        Ui          = $ui
        Unconfirmed = (!$ProfileList.SelectedItem.Version -or !$ProfileList.SelectedItem.Loader)
    })

    $script:syncRs = [runspacefactory]::CreateRunspace()
    $script:syncRs.Open()
    $script:syncPs = [powershell]::Create()
    $script:syncPs.Runspace = $script:syncRs
    [void]$script:syncPs.AddScript($syncWorker.ToString())
    $targetProfile = $script:ProfileDir
    $targetMods    = Join-Path $targetProfile "mods"
    [void]$script:syncPs.AddArgument($script:syncState)
    [void]$script:syncPs.AddArgument($RepoRawBase)
    [void]$script:syncPs.AddArgument($targetProfile)
    [void]$script:syncPs.AddArgument($targetMods)
    $script:syncHandle = $script:syncPs.BeginInvoke()

    $script:syncTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:syncTimer.Interval = [TimeSpan]::FromMilliseconds(120)
    $script:syncTimer.Add_Tick({
        try {
            $msg = $null
            while ($script:syncState.Logs.TryDequeue([ref]$msg)) {
                Append-Log $msg
            }
            $StatusTitle.Text = $script:syncState.Title
            $StatusDetail.Text = $script:syncState.Detail
            if ($script:syncState.Percent -gt 0) {
                $BusyText.Text = if ($script:syncState.Apply) { "$($ui.Updating) $($script:syncState.Percent)%" } else { "$($ui.Check) $($script:syncState.Percent)%" }
                $Progress.IsIndeterminate = $false
                $Progress.Value = $script:syncState.Percent
            }
            if ($script:syncState.Done -or $script:syncHandle.IsCompleted) {
                $script:syncTimer.Stop()
                [void]$script:syncPs.EndInvoke($script:syncHandle)
                $StatusTitle.Text = $script:syncState.Title
                $StatusDetail.Text = $script:syncState.Detail
                if (!$script:syncState.Success) {
                    $script:canUpdate = $script:syncState.Apply
                    Show-UpdateErrors $script:syncState.Failures
                    $UpdateBtn.Content = $ui.Retry
                    $UpdateBtn.Visibility = "Visible"
                    $UpdateBtn.IsEnabled = $true
                } elseif ($script:syncState.Pending) {
                    $script:canUpdate = $true
                    $UpdateBtn.Content = if ($script:Edition -eq 'light') { $ui.UpdateLight } else { $ui.UpdateFull }
                    $UpdateBtn.Visibility = "Visible"
                    $UpdateBtn.IsEnabled = $true
                    $StatusTitle.Foreground = if ($script:Edition -eq 'light') { "#6EE7B7" } else { "#93C5FD" }
                } else {
                    $StatusTitle.Foreground = "#34D399"
                    $StatusTitle.Text = $ui.Ready
                    $StatusDetail.Text = if ($script:Edition -eq 'light') { $ui.PlayLight } else { $ui.Play }
                    $ReadyPanel.Visibility = "Visible"
                    if ($script:Edition -eq 'light') { $ReapplyLightBtn.Visibility = "Visible" }
                }
            }
        } catch {
            $script:syncTimer.Stop()
            $StatusTitle.Text = $ui.Internal
            Show-UpdateErrors @($_.Exception.Message)
            $UpdateBtn.Content = $ui.Retry
            $UpdateBtn.Visibility = "Visible"
            $UpdateBtn.IsEnabled = $true
        } finally {
            if (!$script:syncTimer.IsEnabled) {
                $script:syncPs.Dispose()
                $script:syncRs.Dispose()
                $BusyPanel.Visibility = "Collapsed"
                $Progress.IsIndeterminate = $false
                $ProfileList.IsEnabled = $RefreshBtn.IsEnabled = $BrowseBtn.IsEnabled = $FullEditionBtn.IsEnabled = $LightEditionBtn.IsEnabled = $true
                $script:isRunning = $false
            }
        }
    })
    $script:syncTimer.Start()
}

$UpdateBtn.Add_Click({ if ($UpdateBtn.IsEnabled) { Start-Sync -Apply $script:canUpdate } })
$ReapplyLightBtn.Add_Click({ if (!$script:isRunning -and $script:Edition -eq 'light') { Start-Sync -Apply $true -ForcePreset $true } })
$window.Add_Loaded({ Find-GameProfiles $script:ProfileDir })

$window.Add_Closing({ param($sender,$evt)
    if ($script:syncHandle -and !$script:syncHandle.IsCompleted -and $script:syncState.Apply) { $evt.Cancel = $true }
})
[void]$window.ShowDialog()
