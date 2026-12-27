# Actualizar-Trimagos-UI.ps1
# Interfaz grafica (WPF) para que los amigos actualicen sus mods con un clic.

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$RepoRawBase = "https://raw.githubusercontent.com/CodigoTriptonico/trimagos-mods/main"
$McDir       = Join-Path $env:APPDATA ".minecraft"
$VersionsDir = Join-Path $McDir "versions"
$AppCfgDir   = Join-Path $env:LOCALAPPDATA "TrimagosUpdater"
$AppCfgFile  = Join-Path $AppCfgDir "config.json"

$script:ProfileDir = $null
if (Test-Path $AppCfgFile) {
    try {
        $savedCfg = Get-Content $AppCfgFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($savedCfg -and -not [string]::IsNullOrWhiteSpace($savedCfg.profileDir)) {
            $script:ProfileDir = $savedCfg.profileDir
        }
    } catch {}
}

[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Trimagos · Actualizar Mods"
        Height="544" Width="580"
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
        <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="0,0,0,16">
            <Border Width="48" Height="48" CornerRadius="10" ClipToBounds="True" BorderBrush="#F472B6" BorderThickness="1.5" Margin="0,0,14,0">
                <Image x:Name="HeaderIcon" Stretch="UniformToFill" RenderOptions.BitmapScalingMode="NearestNeighbor"/>
            </Border>
            <StackPanel VerticalAlignment="Center">
                <TextBlock Text="Trimagos · Actualizar Mods" FontSize="22" FontWeight="Bold" Foreground="#F8FAFC"/>
                <TextBlock Text="Pack para Minecraft 26.3 Fabric · Actualizador v1.4" FontSize="12" Foreground="#94A3B8" Margin="0,2,0,0"/>
            </StackPanel>
        </StackPanel>

        <!-- Status Card -->
        <StackPanel Grid.Row="1">
        <TextBlock Text="Versión o perfil de Minecraft" FontWeight="SemiBold" Margin="0,0,0,5"/>
        <DockPanel Margin="0,0,0,12">
            <Button DockPanel.Dock="Right" x:Name="RefreshBtn" Content="Volver a buscar" Style="{StaticResource RoundedBtn}" Padding="10,5" Margin="8,0,0,0" Background="#334155"/>
            <ComboBox x:Name="ProfileList" DisplayMemberPath="Label" Foreground="#0F172A" Height="32" VerticalContentAlignment="Center" MaxDropDownHeight="240"/>
        </DockPanel>
        <Border Background="#1E293B" BorderBrush="#334155" BorderThickness="1" CornerRadius="10" Padding="14" Margin="0,0,0,14">
            <StackPanel>
                <TextBlock x:Name="StatusTitle" Text="Presiona 'Actualizar Mods' para buscar cambios." FontSize="14" FontWeight="SemiBold" Foreground="#E2E8F0"/>
                <TextBlock x:Name="StatusDetail" TextWrapping="Wrap" MaxHeight="50" Text="Solo descarga los mods nuevos o modificados y respeta tus shaders y partidas." FontSize="12" Foreground="#94A3B8" Margin="0,4,0,0"/>
            </StackPanel>
        </Border>

        </StackPanel>
        <!-- Button & Progress -->
        <StackPanel Grid.Row="2" Margin="0,0,0,14">
            <Button x:Name="UpdateBtn" Style="{StaticResource RoundedBtn}" Content="Actualizar Mods" Height="46" FontSize="15" Background="#3B82F6"/>
            <ProgressBar x:Name="Progress" Height="10" Margin="0,10,0,0" Background="#1E293B" Foreground="#F472B6" BorderThickness="0" Minimum="0" Maximum="100" Value="0"/>
        </StackPanel>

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
                <Button x:Name="CopyBtn" Style="{StaticResource RoundedBtn}" Content="Copiar error" Visibility="Collapsed" Padding="12,5" Margin="0,0,8,0" FontSize="12" Background="#BE185D"/>
                <Button x:Name="BrowseBtn" Style="{StaticResource RoundedBtn}" Content="Cambiar carpeta" Padding="10,5" FontSize="11" Background="#334155"/>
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
            @{ u = "https://api.github.com/repos/CodigoTriptonico/trimagos-mods/contents/server-icon.png"; h = @{ Accept = "application/vnd.github.raw"; "User-Agent" = "TrimagosUpdater/1.0" } },
            @{ u = "$RepoRawBase/server-icon.png"; h = @{ "User-Agent" = "TrimagosUpdater/1.0" } }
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

$StatusTitle   = $window.FindName("StatusTitle")
$StatusDetail  = $window.FindName("StatusDetail")
$UpdateBtn     = $window.FindName("UpdateBtn")
$Progress      = $window.FindName("Progress")
$LogBox        = $window.FindName("LogBox")
$PathText      = $window.FindName("PathText")
$BrowseBtn     = $window.FindName("BrowseBtn")
$ProfileList = $window.FindName("ProfileList")
$RefreshBtn = $window.FindName("RefreshBtn")
Add-Type -AssemblyName System.IO.Compression.FileSystem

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
    $label = if ($version) { "$name  ·  Minecraft $version" } else { "$name  ·  Versión sin identificar" }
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
    $UpdateBtn.IsEnabled = $false
    $StatusTitle.Foreground = "#E2E8F0"
    $PathText.Text = "Sin carpeta seleccionada"
    $PathText.ToolTip = $null
    $ProfileList.ToolTip = $null
    if (!$item) {
        $StatusTitle.Text = "Elige el perfil donde juegas con Trimagos"
        $StatusDetail.Text = "Si no aparece en la lista, usa Cambiar carpeta."
        return
    }
    $PathText.Text = "Carpeta: $($item.Path)"
    $PathText.ToolTip = $item.Path
    $ProfileList.ToolTip = $item.Path
    if (($item.Version -and $item.Version -ne '26.3') -or $item.Loader -in @('Forge','NeoForge')) {
        $StatusTitle.Text = "Perfil incompatible con el pack"
        $StatusDetail.Text = "Elige un perfil de Minecraft 26.3 con Fabric."
        return
    }
    $UpdateBtn.IsEnabled = $true
    $StatusTitle.Text = "Destino: $([IO.Path]::GetFileName($item.Path))"
    $StatusDetail.Text = "Se actualizará este perfil y se quitarán los mods que no están en el pack."
    if (!$item.Version -or !$item.Loader) {
        $StatusDetail.Text = "No se pudo confirmar 26.3 con Fabric. Verifica el perfil antes de actualizar."
    }
}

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
Find-GameProfiles $script:ProfileDir

$CopyBtn = $window.FindName("CopyBtn")
function Show-UpdateErrors([string[]]$Messages) {
    $StatusTitle.Foreground = "#F87171"
    $StatusDetail.Text = $Messages[0]
    $script:errorReport = "Trimagos v1.4 | Minecraft 26.3 | $($StatusTitle.Text)`r`n" + ($Messages -join "`r`n")
    $script:errorReport = $script:errorReport.Replace($env:USERPROFILE, '%USERPROFILE%')
    $LogBox.Text = $script:errorReport + "`r`n`r`n" + $LogBox.Text
    $LogBox.ScrollToHome()
    $CopyBtn.Content = if ($Messages.Count -gt 1) { "Copiar errores" } else { "Copiar error" }
    $CopyBtn.Visibility = "Visible"
}
$CopyBtn.Add_Click({
    try {
        [Windows.Forms.Clipboard]::SetDataObject($script:errorReport, $true, 5, 100)
        $CopyBtn.Content = "¡Copiado!"
    } catch {
        $LogBox.Focus()
        $LogBox.Select(0, $script:errorReport.Length)
        $CopyBtn.Content = "Usa Ctrl+C"
    }
})

$BrowseBtn.Add_Click({
    if ($script:isRunning) { return }
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = "Selecciona tu carpeta del perfil (ej. .minecraft\versions\Modsitos o .minecraft)"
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
        $cfgJson = ([ordered]@{ profileDir = $script:ProfileDir } | ConvertTo-Json)
        [System.IO.File]::WriteAllText($AppCfgFile, $cfgJson, $utf8NoBom)
    }
    catch { Append-Log "No se pudo guardar el perfil seleccionado: $($_.Exception.Message)" }
}

function Append-Log([string]$msg) {
    $LogBox.AppendText("$msg`r`n")
    $LogBox.ScrollToEnd()
}

function Launch-Minecraft {
    $candidates = @(
        (Join-Path $McDir "TLauncher.exe"),
        (Join-Path $env:USERPROFILE "Desktop\TLauncher.exe"),
        "C:\XboxGames\Minecraft Launcher\Content\Minecraft.exe",
        "C:\Program Files (x86)\Minecraft Launcher\MinecraftLauncher.exe",
        (Join-Path $McDir "SKlauncher.exe")
    )
    $found = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($found) {
        Append-Log "Abriendo launcher: $found"
        Start-Process -FilePath $found
        return $true
    } else {
        Append-Log "No se encontro TLauncher.exe ni MinecraftLauncher.exe automaticamente. Abre tu launcher normal."
        return $false
    }
}

$script:isRunning = $false

function Start-Sync([bool]$launchAfter) {
    if ($script:isRunning -or !$UpdateBtn.IsEnabled) { return }
    if (!(Test-Path -LiteralPath $script:ProfileDir -PathType Container)) { Find-GameProfiles $script:ProfileDir; return }
    $script:isRunning = $true
    $ProfileList.IsEnabled = $RefreshBtn.IsEnabled = $BrowseBtn.IsEnabled = $false
    $UpdateBtn.IsEnabled = $false
    $Progress.Value = 0
    $Progress.IsIndeterminate = $true
    $LogBox.Clear()
    Save-ProfileChoice
    $CopyBtn.Visibility = "Collapsed"
    $script:errorReport = $null
    $StatusTitle.Text = "Revisando actualizaciones en GitHub..."
    $StatusTitle.Foreground = "#FBBF24"
    $StatusDetail.Text = "Conectando con el repositorio..."

    $script:syncState = [hashtable]::Synchronized(@{
        Logs        = New-Object System.Collections.Concurrent.ConcurrentQueue[string]
        Failures    = @()
        Done        = $false
        Success     = $false
        Percent     = 0
        Title       = "Revisando actualizaciones..."
        Detail      = "Conectando con GitHub..."
        LaunchAfter = $launchAfter
    })

    $script:syncRs = [runspacefactory]::CreateRunspace()
    $script:syncRs.Open()
    $script:syncPs = [powershell]::Create()
    $script:syncPs.Runspace = $script:syncRs
    [void]$script:syncPs.AddScript({
        param($State, $RepoRawBase, $ProfileDir, $ModsDir, $ConfigDir)
        $ErrorActionPreference = "Stop"
        $phase = "Preparar carpeta"
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            if (-not (Test-Path -LiteralPath $ProfileDir)) { New-Item -ItemType Directory -Path $ProfileDir -Force | Out-Null }
            if (-not (Test-Path -LiteralPath $ModsDir))    { New-Item -ItemType Directory -Path $ModsDir -Force | Out-Null }
            if (-not (Test-Path -LiteralPath $ConfigDir))  { New-Item -ItemType Directory -Path $ConfigDir -Force | Out-Null }

            $State.Logs.Enqueue("Conectando con GitHub...")
            $cacheBust = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
            $phase = "Descargar manifest.json"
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
            if ($null -eq $manifest -or $null -eq $manifest.files) { throw $lastManifestErr }

            $State.Title = "Verificando $($manifest.fileCount) archivos..."
            $State.Detail = "Comparando SHA-256 locales contra GitHub..."
            $State.Logs.Enqueue("Manifiesto v$($manifest.version) ($($manifest.fileCount) archivos)")
            $State.Logs.Enqueue("Comparando archivos locales...")
            $expectedPaths = @{}
            $toDownload = New-Object System.Collections.Generic.List[object]

            foreach ($entry in $manifest.files) {
                $relPath = $entry.path
                $phase = "Verificar $relPath"
                $expectedPaths[$relPath.ToLowerInvariant()] = $true
                $localPath = Join-Path $ProfileDir ($relPath.Replace('/', '\'))
                $needsDownload = $true
                if (Test-Path -LiteralPath $localPath) {
                    $localHash = (Get-FileHash -LiteralPath $localPath -Algorithm SHA256).Hash.ToLowerInvariant()
                    if ($localHash -eq $entry.sha256.ToLowerInvariant()) {
                        $needsDownload = $false
                    }
                }
                if ($needsDownload) { $toDownload.Add($entry) }
            }

            $removedCount = 0
            if (Test-Path -LiteralPath $ModsDir) {
                Get-ChildItem -LiteralPath $ModsDir -File -Filter *.jar | ForEach-Object {
                    $rel = ("mods/" + $_.Name).ToLowerInvariant()
                    if (-not $expectedPaths.ContainsKey($rel)) {
                        $phase = "Eliminar $rel"
                        Remove-Item -LiteralPath $_.FullName -Force
                        $removedCount++
                        $State.Logs.Enqueue("- Eliminado obsoleto: $($_.Name)")
                    }
                }
            }

            if ($toDownload.Count -eq 0 -and $removedCount -eq 0) {
                $State.Percent = 100
                $State.Title = "Todo esta al dia!"
                $State.Detail = "$($manifest.fileCount) archivos verificados por SHA-256."
                $State.Logs.Enqueue("Sin cambios pendientes. Todo coincide con GitHub.")
                $State.Success = $true
            } else {
                $State.Title = "Descargando $($toDownload.Count) archivo(s)..."
                $State.Detail = "Eliminados: $removedCount | Por bajar: $($toDownload.Count)"

                if ($toDownload.Count -gt 0) {
                    $phase = "Descargar archivos"
                    $pool = [runspacefactory]::CreateRunspacePool(1, 3)
                    $pool.Open()
                    $jobs = @()
                    foreach ($item in $toDownload) {
                        $subPs = [powershell]::Create()
                        $subPs.RunspacePool = $pool
                        [void]$subPs.AddScript({
                            param($BaseUrl, $RelPath, $ExpectedSha, $TargetRoot)
                            $ErrorActionPreference = "Stop"
                            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                            $segments = $RelPath.Split('/') | ForEach-Object { [System.Uri]::EscapeDataString($_) }
                            $fileUrl = "$BaseUrl/" + ($segments -join '/')
                            $destPath = Join-Path $TargetRoot ($RelPath.Replace('/', '\'))
                            $parentDir = Split-Path $destPath -Parent
                            if (-not (Test-Path -LiteralPath $parentDir)) { New-Item -ItemType Directory -Path $parentDir -Force | Out-Null }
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
                                    $dlHash = (Get-FileHash -LiteralPath $tmpPath -Algorithm SHA256).Hash.ToLowerInvariant()
                                    if ($dlHash -ne $ExpectedSha.ToLowerInvariant()) {
                                        Remove-Item -LiteralPath $tmpPath -Force -ErrorAction SilentlyContinue
                                        throw "SHA-256 invalido para $RelPath"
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
                            if ($firstErr -ne $lastErr) { throw "$firstErr | Último intento: $lastErr" }
                            throw $lastErr
                        })
                        [void]$subPs.AddArgument($RepoRawBase)
                        [void]$subPs.AddArgument($item.path)
                        [void]$subPs.AddArgument($item.sha256)
                        [void]$subPs.AddArgument($ProfileDir)
                        $jobs += [PSCustomObject]@{ Pipe = $subPs; Handle = $subPs.BeginInvoke(); Path = $item.path }
                    }

                    $doneCount = 0
                    $totalCount = $jobs.Count
                    $errs = @()
                    foreach ($job in $jobs) {
                        try {
                            [void]$job.Pipe.EndInvoke($job.Handle)
                            $doneCount++
                            $State.Percent = [int][math]::Round(($doneCount / $totalCount) * 100)
                            $State.Detail = "Descargado $doneCount de $totalCount..."
                            $State.Logs.Enqueue("+ Actualizado: $($job.Path)")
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
                        $State.Title = "Actualizacion con errores ($($errs.Count))"
                        $State.Failures = $errs
                        $State.Detail = $errs[0]
                        $State.Success = $false
                    } else {
                        $State.Percent = 100
                        $State.Title = "Mods actualizados!"
                        $State.Detail = "Descargados: $doneCount | Eliminados: $removedCount"
                        $State.Success = $true
                    }
                } else {
                    $State.Percent = 100
                    $State.Title = "Mods actualizados!"
                    $State.Detail = "Se eliminaron $removedCount mod(s) obsoletos."
                    $State.Success = $true
                }
            }
        } catch {
            $State.Title = "Error al actualizar"
            $State.Failures = @("${phase}: $($_.Exception.Message)")
            $State.Detail = $_.Exception.Message
            $State.Logs.Enqueue("ERROR: $($_.Exception.Message)")
            $State.Success = $false
        } finally {
            $State.Done = $true
        }
    })
    $targetProfile = $script:ProfileDir
    $targetMods    = Join-Path $targetProfile "mods"
    $targetConfig  = Join-Path $targetProfile "config"
    [void]$script:syncPs.AddArgument($script:syncState)
    [void]$script:syncPs.AddArgument($RepoRawBase)
    [void]$script:syncPs.AddArgument($targetProfile)
    [void]$script:syncPs.AddArgument($targetMods)
    [void]$script:syncPs.AddArgument($targetConfig)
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
                $Progress.IsIndeterminate = $false
                $Progress.Value = $script:syncState.Percent
            }
            if ($script:syncState.Done) {
                $script:syncTimer.Stop()
                [void]$script:syncPs.EndInvoke($script:syncHandle)
                $script:syncPs.Dispose()
                $script:syncRs.Close()
                $script:syncRs.Dispose()
                $Progress.IsIndeterminate = $false
                if ($script:syncState.Success) {
                    $StatusTitle.Foreground = "#34D399"
                } else {
                    Show-UpdateErrors $script:syncState.Failures
                }
                $ProfileList.IsEnabled = $RefreshBtn.IsEnabled = $BrowseBtn.IsEnabled = $true
                $UpdateBtn.IsEnabled = $true
                $script:isRunning = $false
            }
        } catch {
            if ($script:syncTimer) { $script:syncTimer.Stop() }
            $Progress.IsIndeterminate = $false
            $StatusTitle.Text = "Error interno"
            Show-UpdateErrors @($_.Exception.Message)
            $ProfileList.IsEnabled = $RefreshBtn.IsEnabled = $BrowseBtn.IsEnabled = $true
            $UpdateBtn.IsEnabled = $true
            $script:isRunning = $false
        }
    })
    $script:syncTimer.Start()
}

$UpdateBtn.Add_Click({ Start-Sync -launchAfter $false })

[void]$window.ShowDialog()
