#!/usr/bin/env bash
set -euo pipefail

TMP_SCRIPT="${TMPDIR:-/tmp}/Actualizar-Trimagos-Linux.py"
API_URL="https://api.github.com/repos/CodigoTriptonico/trimagos-mods/contents/Actualizar-Trimagos-Linux.py"
RAW_URL="https://raw.githubusercontent.com/CodigoTriptonico/trimagos-mods/main/Actualizar-Trimagos-Linux.py?t=$(date +%s)"

show_err() {
    local msg="$1"
    echo "ERROR: $msg" >&2
    if command -v zenity >/dev/null 2>&1; then
        zenity --error --title="Trimagos - Error" --text="$msg" 2>/dev/null || true
    elif command -v kdialog >/dev/null 2>&1; then
        kdialog --error "$msg" --title "Trimagos - Error" 2>/dev/null || true
    fi
}

if ! command -v python3 >/dev/null 2>&1; then
    show_err "No se encontró python3. Instálalo con: sudo apt install python3 python3-tk"
    exit 1
fi

download_ok=0
if command -v curl >/dev/null 2>&1; then
    if curl -fsSL --connect-timeout 15 -H "Accept: application/vnd.github.raw" -H "User-Agent: TrimagosUpdaterLinux/2.0" "$API_URL" -o "$TMP_SCRIPT.tmp" 2>/dev/null; then
        download_ok=1
    elif curl -fsSL --connect-timeout 15 -H "User-Agent: TrimagosUpdaterLinux/2.0" "$RAW_URL" -o "$TMP_SCRIPT.tmp" 2>/dev/null; then
        download_ok=1
    fi
elif command -v wget >/dev/null 2>&1; then
    if wget -q --timeout=15 --header="Accept: application/vnd.github.raw" --header="User-Agent: TrimagosUpdaterLinux/2.0" "$API_URL" -O "$TMP_SCRIPT.tmp" 2>/dev/null; then
        download_ok=1
    elif wget -q --timeout=15 --header="User-Agent: TrimagosUpdaterLinux/2.0" "$RAW_URL" -O "$TMP_SCRIPT.tmp" 2>/dev/null; then
        download_ok=1
    fi
else
    if python3 - "$API_URL" "$RAW_URL" "$TMP_SCRIPT.tmp" <<'PYEOF'
import sys, urllib.request
api_url, raw_url, out = sys.argv[1:4]
for url, headers in [
    (api_url, {"Accept": "application/vnd.github.raw", "User-Agent": "TrimagosUpdaterLinux/2.0"}),
    (raw_url, {"User-Agent": "TrimagosUpdaterLinux/2.0"}),
]:
    try:
        req = urllib.request.Request(url, headers=headers)
        with urllib.request.urlopen(req, timeout=15) as r:
            data = r.read()
        with open(out, "wb") as f:
            f.write(data)
        sys.exit(0)
    except Exception:
        pass
sys.exit(1)
PYEOF
    then
        download_ok=1
    fi
fi

if [ "$download_ok" -ne 1 ] || [ ! -s "$TMP_SCRIPT.tmp" ]; then
    rm -f "$TMP_SCRIPT.tmp"
    show_err "No se pudo descargar el actualizador desde GitHub. Verifica tu conexión a internet."
    exit 1
fi

mv -f "$TMP_SCRIPT.tmp" "$TMP_SCRIPT"
exec python3 "$TMP_SCRIPT" "$@"
