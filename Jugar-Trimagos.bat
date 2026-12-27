@echo off
title Trimagos - Actualizador de Mods
powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; $t = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds(); $u = 'https://raw.githubusercontent.com/CodigoTriptonico/trimagos-mods/main/Actualizar-Trimagos.ps1?t=' + $t; try { $code = (Invoke-WebRequest -Uri $u -UseBasicParsing -TimeoutSec 15).Content; Invoke-Expression $code } catch { Write-Host 'No se pudo descargar el actualizador desde GitHub:' $_.Exception.Message -ForegroundColor Red; pause }"
