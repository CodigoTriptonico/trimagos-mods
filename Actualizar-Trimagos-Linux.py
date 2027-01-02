#!/usr/bin/env python3
# Actualizar-Trimagos-Linux.py
# Actualizador grafico (Tkinter) y de consola para Linux (Debian/Ubuntu/Arch/etc.)
# Soporta version Completa y version Light (PC lenta) con configuracion automatica de graficos, niebla, particulas y RAM/JVM.

from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import datetime
import hashlib
import json
import locale
import os
from pathlib import Path
import queue
import random
import re
import shutil
import subprocess
import sys
import threading
import time
import urllib.parse
import urllib.request
import zipfile

REPO_API_BASE = "https://api.github.com/repos/CodigoTriptonico/trimagos-mods/contents"
REPO_RAW_BASE = "https://raw.githubusercontent.com/CodigoTriptonico/trimagos-mods/main"
USER_AGENT = "TrimagosUpdaterLinux/2.0"

G1_FLAGS = (
    "-XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=50 "
    "-XX:+UnlockExperimentalVMOptions -XX:G1NewSizePercent=20 "
    "-XX:G1ReservePercent=20 -XX:G1HeapRegionSize=16M "
    "-XX:+DisableExplicitGC -XX:+UseStringDeduplication"
)

ALLOWED_REL_RE = re.compile(
    r"^(mods/[^/]+\.jar|"
    r"config/(subtle_effects/[^/]+\.toml|"
    r"jade/(jade|hide-entities)\.json|"
    r"litematica\.json|"
    r"xaerohud\.txt|"
    r"healthbars-client\.toml|"
    r"bettercombat/client\.json5|"
    r"confee\.toml|"
    r"sodium-options\.json|"
    r"entityculling\.json|"
    r"moreculling\.toml|"
    r"immediatelyfast\.json|"
    r"flywheel-client\.json|"
    r"create/client\.json|"
    r"wilderwild/(misc|block)\.json5|"
    r"betterend/client\.json|"
    r"betternether/client\.json|"
    r"iceandfire-client\.toml|"
    r"lootr-client\.jsonc|"
    r"jeg-client\.toml|"
    r"travelersbackpack-client\.toml|"
    r"xaero/(minimap|world-map)/profiles/default\.cfg)|"
    r"resourcepacks/Trimagos-Idiomas\.zip|"
    r"options\.txt|"
    r"\.trimagos-light-preset\.json)$"
)

ALLOWED_SRC_RE = re.compile(
    r"^(mods/[^/]+\.jar|"
    r"(light-config/)?config/[A-Za-z0-9_./-]+\.(json|json5|jsonc|toml|txt|cfg)|"
    r"resourcepacks/Trimagos-Idiomas\.zip)$"
)


def is_spanish() -> bool:
    for env_key in ("LC_ALL", "LC_MESSAGES", "LANG", "LANGUAGE"):
        val = os.environ.get(env_key, "")
        if val:
            return val.lower().startswith("es")
    try:
        loc = locale.getlocale()[0] or ""
        return loc.lower().startswith("es")
    except Exception:
        return True


SPANISH = is_spanish()


def tr(es: str, en: str) -> str:
    return es if SPANISH else en


UI = {
    "app": tr("Actualizar Mods", "Update Mods"),
    "pack": tr("Pack para Minecraft 26.3 Fabric · Linux v2.0", "Minecraft 26.3 Fabric pack · Linux v2.0"),
    "profile": tr("Versión o perfil de Minecraft", "Minecraft version or profile"),
    "edition": tr("Versión del pack", "Pack edition"),
    "full_title": tr("Completa", "Full"),
    "full_desc": tr("Todos los mods y efectos visuales", "All mods & visual effects"),
    "light_title": tr("Light (PC lenta)", "Light (Low-end PC)"),
    "light_desc": tr("Solo lo esencial + interfaz · Gráficos y RAM optimizados", "Essential + UI · Minimum graphics & auto RAM"),
    "reapply_light": tr("Reaplicar ajustes Light", "Reapply Light settings"),
    "refresh": tr("Volver a buscar", "Refresh"),
    "browse": tr("Cambiar carpeta", "Change folder"),
    "unknown": tr("Versión sin identificar", "Unknown version"),
    "no_folder": tr("Sin carpeta seleccionada", "No folder selected"),
    "choose": tr("Elige el perfil donde juegas con Trimagos", "Choose your Trimagos profile"),
    "hint": tr("Si no aparece en la lista, usa Cambiar carpeta.", "If your profile is missing, select Change folder."),
    "folder": tr("Carpeta", "Folder"),
    "incompatible": tr("Perfil incompatible con el pack", "Incompatible profile"),
    "requires": tr("Elige un perfil de Minecraft 26.3 con Fabric.", "Choose a Minecraft 26.3 profile with Fabric."),
    "check": tr("Comprobando tus mods…", "Checking your mods…"),
    "connect": tr("Conectando con GitHub…", "Connecting to GitHub…"),
    "manifest": tr("Descargar el manifiesto", "Download manifest"),
    "invalid": tr("El manifiesto del pack no es válido.", "The pack manifest is invalid."),
    "verify": tr("Verificando archivos…", "Verifying files…"),
    "compare": tr("Comparando archivos en {0} ({1})…", "Comparing files in {0} ({1})…"),
    "verified": tr("Archivos verificados: {0}", "Files verified: {0}"),
    "changes": tr("Hay una actualización disponible ({0})", "An update is available ({0})"),
    "languages": tr("Activar traducciones de Trimagos", "Enable Trimagos translations"),
    "light_preset": tr(
        "Aplicar optimización Light (partículas, niebla, gráficos y RAM automática)",
        "Apply Light optimization (particles, fog, graphics & automatic RAM)",
    ),
    "light_done": tr("Modo Light aplicado y optimizado", "Light mode applied and optimized"),
    "ram_applied": tr("RAM y Java optimizados ({0}): {1} MB (PC de {2} GB)", "RAM & Java optimized ({0}): {1} MB ({2} GB PC)"),
    "ram_tl_open": tr(
        "Aviso: TLauncher está abierto; ciérralo y pulsa Reaplicar ajustes Light para que guarde la RAM.",
        "Note: TLauncher is open; close it and click Reapply Light settings so RAM is saved.",
    ),
    "ram_none": tr(
        "No se detectó config de launcher para la RAM. Asigna manualmente {0} MB (PC de {1} GB).",
        "No launcher config detected for RAM. Set {0} MB manually ({1} GB PC).",
    ),
    "low_disk": tr(
        "Aviso: poco espacio libre en disco ({0:.2f} GB en {1}). Si puedes, mueve Minecraft a una partición con más espacio.",
        "Warning: low free disk space ({0:.2f} GB on {1}). Consider moving Minecraft to a partition with more space.",
    ),
    "counts": tr("Archivos por descargar: {0} · Mods por quitar: {1}", "Files to download: {0} · Mods to remove: {1}"),
    "warning": tr("Confirma que este perfil usa Minecraft 26.3 con Fabric.", "Make sure this profile uses Minecraft 26.3 with Fabric."),
    "update_full": tr("Actualizar · Versión Completa", "Update · Full Edition"),
    "update_light": tr("Instalar / Actualizar · Versión Light", "Install / Update · Light Edition"),
    "updating": tr("Actualizando…", "Updating…"),
    "downloading": tr("Descargando archivos…", "Downloading files…"),
    "download": tr("Descargados: {0} de {1}", "Downloaded: {0} of {1}"),
    "updated": tr("Actualizado", "Updated"),
    "removed": tr("Eliminado", "Removed"),
    "bad_hash": tr("SHA-256 incorrecto", "SHA-256 mismatch"),
    "check_fail": tr("No se pudo comprobar el perfil", "Could not check this profile"),
    "failed": tr("No se pudo completar la actualización", "Update failed"),
    "retry": tr("Reintentar", "Retry"),
    "ready": tr("¡Ya estás al día!", "You're up to date!"),
    "play": tr("Puedes cerrar esta ventana y entrar al juego.", "You can close this window and start playing."),
    "play_light": tr(
        "Versión Light lista y optimizada para PC lenta. ¡Ya puedes entrar!",
        "Light edition ready and optimized for low-end PCs. You can play now!",
    ),
    "done": tr("Listo para jugar", "Ready to play"),
    "incomplete": tr("La verificación final falló", "Final verification failed"),
    "close_game": tr("Cierra Minecraft en este perfil antes de actualizar.", "Close Minecraft in this profile before updating."),
    "restore": tr("Restaurando la versión anterior", "Restoring previous version"),
}


def app_config_path() -> Path:
    base = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
    return base / "trimagos-updater" / "config.json"


def load_saved_config() -> dict:
    p = app_config_path()
    if p.is_file():
        try:
            return json.loads(p.read_text(encoding="utf-8"))
        except Exception:
            pass
    return {}


def save_config(profile_dir: str, edition: str) -> None:
    p = app_config_path()
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps({"profileDir": profile_dir, "edition": edition}, indent=2) + "\n", encoding="utf-8")


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        while True:
            chunk = f.read(1024 * 1024)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest().lower()


def confirm_relative(profile_dir: Path, rel: str) -> None:
    if not ALLOWED_REL_RE.match(rel) or ".." in rel or "\\" in rel or ":" in rel:
        raise ValueError(f"{UI['invalid']} ({rel})")
    cur = profile_dir
    for part in rel.split("/"):
        cur = cur / part
        if cur.is_symlink():
            raise ValueError(f"{UI['invalid']} (symlink: {rel})")


def confirm_source_path(src: str) -> None:
    if not ALLOWED_SRC_RE.match(src) or ".." in src or "\\" in src or ":" in src:
        raise ValueError(f"{UI['invalid']} (source: {src})")


def test_installed_file(profile_dir: Path, item: dict) -> bool:
    path = profile_dir / item["path"]
    if not path.is_file():
        return False
    expected = item["sha256"].lower()
    if sha256_file(path) == expected:
        return True
    if item["path"] not in ("config/jade/jade.json", "config/litematica.json"):
        return False
    try:
        obj = json.loads(path.read_text(encoding="utf-8"))
        if item["path"] == "config/jade/jade.json" and isinstance(obj, dict):
            obj.pop("history", None)
        for indent, sep, eol in [
            (2, (",", ": "), "\n"),
            (2, (",", ": "), "\r\n"),
            (4, (",", ": "), "\r\n"),
            (4, (",", ": "), "\n"),
        ]:
            cand = json.dumps(obj, indent=indent, separators=sep, ensure_ascii=False).replace("\n", eol)
            if hashlib.sha256(cand.encode("utf-8")).hexdigest().lower() == expected:
                return True
            if hashlib.sha256((cand + eol).encode("utf-8")).hexdigest().lower() == expected:
                return True
        return False
    except Exception:
        return False


def assert_profile_closed(profile_dir: Path) -> None:
    base = str(profile_dir.resolve()).rstrip("/")
    proc_root = Path("/proc")
    if proc_root.is_dir():
        for entry in proc_root.iterdir():
            if not entry.name.isdigit():
                continue
            try:
                raw = (entry / "cmdline").read_bytes()
                if not raw:
                    continue
                cmd = raw.replace(b"\x00", b" ").decode("utf-8", errors="ignore")
                if "java" not in cmd.lower():
                    continue
                if base in cmd and ("KnotClient" in cmd or "--gameDir" in cmd or "net.minecraft" in cmd):
                    raise RuntimeError(UI["close_game"])
            except RuntimeError:
                raise
            except Exception:
                continue


def is_tlauncher_running() -> bool:
    proc_root = Path("/proc")
    if not proc_root.is_dir():
        return False
    for entry in proc_root.iterdir():
        if not entry.name.isdigit():
            continue
        try:
            cmd = (entry / "cmdline").read_bytes().replace(b"\x00", b" ").decode("utf-8", errors="ignore")
            if "tlauncher" in cmd.lower() and "actualizar-trimagos" not in cmd.lower():
                return True
        except Exception:
            continue
    return False


def get_total_ram_gb() -> float:
    meminfo = Path("/proc/meminfo")
    if meminfo.is_file():
        for line in meminfo.read_text(encoding="utf-8", errors="ignore").splitlines():
            if line.startswith("MemTotal:"):
                kb = int(line.split()[1])
                return round(kb / (1024 * 1024), 1)
    try:
        pages = os.sysconf("SC_PHYS_PAGES")
        page_size = os.sysconf("SC_PAGE_SIZE")
        return round((pages * page_size) / (1024**3), 1)
    except Exception:
        return 8.0


def compute_recommended_ram(total_gb: float) -> tuple[int, int]:
    if total_gb <= 4.5:
        return 2560, 1024
    if total_gb <= 6.5:
        return 3072, 1024
    if total_gb <= 9.0:
        return 4096, 768
    if total_gb <= 13.0:
        return 5120, 1536
    return 6144, 2048


def _upsert_kv_line(text: str, key: str, value: str) -> str:
    pattern = re.compile(rf"(?m)^{re.escape(key)}=[^\r\n]*")
    newline = f"{key}={value}"
    if pattern.search(text):
        return pattern.sub(lambda _m: newline, text, count=1)
    if text and not text.endswith("\n"):
        text += "\n"
    return text + newline + "\n"


# Avoid forcing 16 MiB regions and a fixed young generation on a 4 GiB heap.
COMPACT_G1_FLAGS = (
    "-XX:+UseG1GC -XX:+ParallelRefProcEnabled -XX:MaxGCPauseMillis=50 "
    "-XX:MinHeapFreeRatio=15 -XX:MaxHeapFreeRatio=35 "
    "-XX:+DisableExplicitGC -XX:+UseStringDeduplication"
)


def optimize_launcher_memory(profile_dir: Path, log_fn, *, upgrade_only=False) -> None:
    total_gb = get_total_ram_gb()
    max_mb, min_mb = compute_recommended_ram(total_gb)
    if upgrade_only and max_mb != 4096:
        return
    flags = COMPACT_G1_FLAGS if max_mb == 4096 else G1_FLAGS
    updated_launchers: list[str] = []
    home = Path.home()

    # 1. TLauncher (~/.tlauncher/tlauncher-2.0.properties)
    tl_props = home / ".tlauncher" / "tlauncher-2.0.properties"
    def previous_tlauncher():
        properties = tl_props.read_text(encoding="utf-8", errors="replace").replace("\\:", ":").replace("\\=", "=")
        return ("minecraft.javaargs=" + G1_FLAGS in properties.splitlines()
                and "minecraft.memory.ram3=4096" in properties.splitlines())
    if tl_props.is_file() and (not upgrade_only or previous_tlauncher()):
        bak = tl_props.with_name(tl_props.name + ".pre-light.bak")
        if not bak.exists():
            shutil.copy2(tl_props, bak)
        txt = tl_props.read_text(encoding="utf-8", errors="replace")
        esc_args = flags.replace("\\", "\\\\").replace(":", "\\:").replace("=", "\\=")
        txt = _upsert_kv_line(txt, "minecraft.memory.ram3", str(max_mb))
        txt = _upsert_kv_line(txt, "minecraft.javaargs", esc_args)
        tl_props.write_text(txt, encoding="utf-8")
        updated_launchers.append("TLauncher")
        if is_tlauncher_running():
            log_fn(UI["ram_tl_open"])

    # 2. Official Minecraft Launcher / SKLauncher (launcher_profiles.json)
    prof_name = profile_dir.name
    prof_norm = str(profile_dir.resolve()).rstrip("/")
    lp_candidates: list[Path] = []
    if profile_dir.parent.name == "versions":
        lp_candidates.append(profile_dir.parent.parent / "launcher_profiles.json")
    for default_lp in [
        home / ".minecraft" / "launcher_profiles.json",
        home / ".var/app/com.mojang.Minecraft/.minecraft/launcher_profiles.json",
    ]:
        if default_lp not in lp_candidates:
            lp_candidates.append(default_lp)

    full_jvm_args = f"-Xmx{max_mb}M -Xms{min_mb}M {flags}"
    for lp_path in lp_candidates:
        if not lp_path.is_file():
            continue
        try:
            lp_obj = json.loads(lp_path.read_text(encoding="utf-8"))
            profiles = lp_obj.get("profiles")
            if not isinstance(profiles, dict):
                continue
            touched = False
            for _pid, pval in profiles.items():
                if not isinstance(pval, dict):
                    continue
                gdir = pval.get("gameDir")
                match_dir = bool(gdir) and str(Path(gdir).expanduser().resolve()).rstrip("/") == prof_norm
                match_ver = str(pval.get("lastVersionId", "")).lower() == prof_name.lower() or str(pval.get("name", "")).lower() == prof_name.lower()
                if upgrade_only and pval.get("javaArgs") != "-Xmx4096M -Xms1024M " + G1_FLAGS:
                    continue
                if match_dir or (not gdir and match_ver):
                    pval["javaArgs"] = full_jvm_args
                    touched = True
            if touched:
                bak = lp_path.with_name(lp_path.name + ".pre-light.bak")
                if not bak.exists():
                    shutil.copy2(lp_path, bak)
                lp_path.write_text(json.dumps(lp_obj, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
                if "Minecraft Launcher" not in updated_launchers:
                    updated_launchers.append("Minecraft Launcher")
        except Exception:
            pass

    # 3. Prism Launcher / MultiMC (instance.cfg)
    for cfg_path in (profile_dir / "instance.cfg", profile_dir.parent / "instance.cfg"):
        if not cfg_path.is_file():
            continue
        if upgrade_only:
            lines = cfg_path.read_text(encoding="utf-8", errors="replace").splitlines()
            if not all(v in lines for v in ("MinMemAlloc=1024", "MaxMemAlloc=4096", "JvmArgs=" + G1_FLAGS,
                                            "OverrideMemory=true", "OverrideJavaArgs=true")):
                continue
        bak = cfg_path.with_name(cfg_path.name + ".pre-light.bak")
        if not bak.exists():
            shutil.copy2(cfg_path, bak)
        txt = cfg_path.read_text(encoding="utf-8", errors="replace")
        for k, v in [
            ("OverrideMemory", "true"),
            ("MinMemAlloc", str(min_mb)),
            ("MaxMemAlloc", str(max_mb)),
            ("OverrideJavaArgs", "true"),
            ("JvmArgs", flags),
        ]:
            txt = _upsert_kv_line(txt, k, v)
        cfg_path.write_text(txt, encoding="utf-8")
        if "Prism/MultiMC" not in updated_launchers:
            updated_launchers.append("Prism/MultiMC")

    # 4. Modrinth App (profile.json)
    mr_profile = profile_dir / "profile.json"
    if mr_profile.is_file():
        try:
            mr_obj = json.loads(mr_profile.read_text(encoding="utf-8"))
            if isinstance(mr_obj, dict) and ("loader" in mr_obj or "game_version" in mr_obj):
                if upgrade_only and (mr_obj.get("memory") != {"maximum": 4096}
                                     or (mr_obj.get("java") or {}).get("extra_arguments") != G1_FLAGS.split()):
                    return
                bak = mr_profile.with_name(mr_profile.name + ".pre-light.bak")
                if not bak.exists():
                    shutil.copy2(mr_profile, bak)
                mr_obj["memory"] = {"maximum": max_mb}
                mr_obj["java"] = mr_obj.get("java") or {}
                mr_obj["java"]["extra_arguments"] = flags.split()
                mr_profile.write_text(json.dumps(mr_obj, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
                if "Modrinth App" not in updated_launchers:
                    updated_launchers.append("Modrinth App")
        except Exception:
            pass

    if updated_launchers:
        log_fn("✓ " + UI["ram_applied"].format(", ".join(updated_launchers), max_mb, total_gb))
    elif not upgrade_only:
        log_fn("• " + UI["ram_none"].format(max_mb, total_gb))


def sync_options_txt(
    root_dir: Path,
    apply: bool,
    enable_lang_pack: bool,
    apply_overrides: bool,
    overrides: dict | None,
    disabled_packs: list[str] | None,
) -> bool:
    path = root_dir / "options.txt"
    exists = path.is_file()
    raw = path.read_text(encoding="utf-8", errors="replace") if exists else ""
    pack_id = "file/Trimagos-Idiomas.zip"
    old_id = "file/Modsitos - Español - Iris y encantamientos.zip"
    disable_set = set(disabled_packs or []) if apply_overrides else set()
    updated = raw

    if enable_lang_pack or (apply_overrides and disable_set):
        for field in ("resourcePacks", "incompatibleResourcePacks"):
            m = re.search(rf"(?m)^{field}:([^\r\n]*)", updated)
            if not m and field == "incompatibleResourcePacks":
                continue
            items: list[str] = []
            if m:
                jtxt = m.group(1).strip()
                if not (jtxt.startswith("[") and jtxt.endswith("]")):
                    raise ValueError(f"options.txt / {field}")
                items = [x for x in json.loads(jtxt) if x is not None]
            kept = [x for x in items if x != pack_id and x != old_id and x not in disable_set]
            if field == "resourcePacks":
                if not m and "vanilla" not in kept:
                    kept = ["vanilla"] + kept
                if enable_lang_pack:
                    if pack_id in items and len(items) == len(kept) + 1:
                        continue
                    kept.append(pack_id)
                elif len(items) == len(kept):
                    continue
            elif len(items) == len(kept):
                continue
            replacement = f"{field}:" + json.dumps(kept, separators=(",", ":"), ensure_ascii=False)
            if m:
                updated = updated[: m.start()] + replacement + updated[m.end() :]
            else:
                if updated and not updated.endswith("\n"):
                    updated += "\n"
                updated += replacement + "\n"

    if apply_overrides and overrides:
        for k, v in overrides.items():
            pattern = re.compile(rf"(?m)^{re.escape(k)}:[^\r\n]*")
            newline = f"{k}:{v}"
            m = pattern.search(updated)
            if m:
                if m.group(0) != newline:
                    updated = updated[: m.start()] + newline + updated[m.end() :]
            else:
                if updated and not updated.endswith("\n"):
                    updated += "\n"
                updated += newline + "\n"

    if updated == raw:
        return False
    if apply:
        tmp = path.with_name(f"options.txt.{os.getpid()}.tmp")
        tmp.write_text(updated, encoding="utf-8")
        if exists:
            shutil.copy2(path, path.with_name("options.txt.trimagos.bak"))
        os.replace(tmp, path)
    return True


def fetch_json(manifest_file: str, raw_base: str = REPO_RAW_BASE, api_base: str = REPO_API_BASE) -> dict:
    ts = int(time.time())
    sources = [
        (f"{api_base}/{manifest_file}", {"Accept": "application/vnd.github.raw", "User-Agent": USER_AGENT}),
        (f"{raw_base}/{manifest_file}?t={ts}", {"User-Agent": USER_AGENT}),
    ]
    last_err: Exception | None = None
    for url, headers in sources:
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=20) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except Exception as exc:
            last_err = exc
    raise RuntimeError(str(last_err) if last_err else UI["invalid"])


def download_entry(
    raw_base: str,
    api_base: str,
    source_rel: str,
    dest_rel: str,
    expected_sha: str,
    stage_dir: Path,
) -> str:
    quoted = "/".join(urllib.parse.quote(seg) for seg in source_rel.split("/"))
    raw_url = f"{raw_base}/{quoted}"
    api_url = f"{api_base}/{quoted}"
    dest = stage_dir / dest_rel
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_name(dest.name + ".tmp")
    last_err: str = ""
    first_err: str = ""
    for attempt in range(1, 6):
        try:
            if attempt in (3, 5):
                url = api_url
                headers = {"Accept": "application/vnd.github.raw", "User-Agent": USER_AGENT}
            elif attempt > 1:
                url = f"{raw_url}?v={expected_sha}"
                headers = {"User-Agent": USER_AGENT}
            else:
                url = raw_url
                headers = {"User-Agent": USER_AGENT}
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=30) as resp, tmp.open("wb") as out:
                shutil.copyfileobj(resp, out)
            got = sha256_file(tmp)
            if got != expected_sha:
                tmp.unlink(missing_ok=True)
                raise RuntimeError(f"{UI['bad_hash']}: {dest_rel}")
            os.replace(tmp, dest)
            return dest_rel
        except Exception as exc:
            last_err = str(exc)
            if attempt == 1:
                first_err = last_err
            tmp.unlink(missing_ok=True)
            if attempt < 5:
                time.sleep(attempt * random.uniform(0.8, 1.8))
    if first_err and first_err != last_err:
        raise RuntimeError(f"{first_err} | {last_err}")
    raise RuntimeError(last_err)


def inspect_profile(path: Path) -> dict:
    name = path.name
    version = None
    loader = None
    # Standard TLauncher / Official profile (<name>.json)
    meta_file = path / f"{name}.json"
    meta = None
    if meta_file.is_file():
        try:
            meta = json.loads(meta_file.read_text(encoding="utf-8"))
        except Exception:
            meta = None
    jar_file = path / f"{name}.jar"
    if jar_file.is_file():
        try:
            with zipfile.ZipFile(jar_file) as zf:
                if "version.json" in zf.namelist():
                    version = json.loads(zf.read("version.json")).get("id")
        except Exception:
            pass
    if isinstance(meta, dict):
        for cand in (meta.get("inheritsFrom"), meta.get("jar"), meta.get("id"), name):
            if not version and isinstance(cand, str):
                m = re.match(r"^(?:fabric-loader-[\d.]+-)?(\d+\.\d+(?:\.\d+)?)$", cand)
                if m:
                    version = m.group(1)
        for lib in meta.get("libraries", []):
            lname = str(lib.get("name", "")) if isinstance(lib, dict) else ""
            m_fab = re.match(r"^net\.fabricmc:fabric-loader:([^:]+)", lname)
            if m_fab:
                loader = f"Fabric {m_fab.group(1)}"
                break
            if lname.startswith("net.neoforged:neoforge:"):
                loader = "NeoForge"
            elif lname.startswith("net.minecraftforge:forge:"):
                loader = "Forge"
        if not loader and str(meta.get("mainClass", "")).startswith("net.fabricmc."):
            loader = "Fabric"

    # Prism / MultiMC instance (mmc-pack.json in parent)
    mmc_pack = path.parent / "mmc-pack.json"
    if mmc_pack.is_file():
        try:
            mmc = json.loads(mmc_pack.read_text(encoding="utf-8"))
            for comp in mmc.get("components", []):
                uid = comp.get("uid", "")
                if uid == "net.minecraft" and not version:
                    version = comp.get("version")
                elif uid == "net.fabricmc.fabric-loader" and not loader:
                    loader = f"Fabric {comp.get('version', '')}".strip()
                elif uid in ("net.minecraftforge", "net.neoforged") and not loader:
                    loader = "NeoForge" if "neo" in uid else "Forge"
            inst_cfg = path.parent / "instance.cfg"
            if inst_cfg.is_file():
                for line in inst_cfg.read_text(encoding="utf-8", errors="ignore").splitlines():
                    if line.startswith("name="):
                        name = line.split("=", 1)[1].strip() or path.parent.name
                        break
        except Exception:
            pass

    # Modrinth App (profile.json)
    mr_file = path / "profile.json"
    if mr_file.is_file():
        try:
            mr = json.loads(mr_file.read_text(encoding="utf-8"))
            if not version and mr.get("game_version"):
                version = str(mr["game_version"])
            if not loader and mr.get("loader"):
                ldr = str(mr["loader"]).lower()
                if ldr == "fabric":
                    loader = f"Fabric {mr.get('loader_version', '')}".strip()
                elif ldr in ("forge", "neoforge"):
                    loader = ldr.title()
            if mr.get("name"):
                name = str(mr["name"])
        except Exception:
            pass

    label = f"{name}  ·  Minecraft {version}" if version else f"{name}  ·  {UI['unknown']}"
    if loader:
        label += f"  ·  {loader}"
    return {"path": str(path), "label": label, "version": version, "loader": loader}


def discover_profiles(preferred: str | None = None) -> list[dict]:
    home = Path.home()
    found_paths: list[Path] = []
    seen: set[str] = set()

    def add_path(p: Path) -> None:
        if not p.is_dir():
            return
        key = str(p.resolve())
        if key not in seen:
            seen.add(key)
            found_paths.append(p)

    # Standard versions folders (TLauncher / Official / SKLauncher / Flatpak)
    for vdir in [
        home / ".minecraft" / "versions",
        home / ".var/app/com.mojang.Minecraft/.minecraft/versions",
    ]:
        if vdir.is_dir():
            for child in sorted(vdir.iterdir(), key=lambda x: x.name.lower()):
                if child.is_dir():
                    add_path(child)

    # Prism Launcher / MultiMC instances
    for idir in [
        home / ".local/share/PrismLauncher/instances",
        home / ".var/app/org.prismlauncher.PrismLauncher/data/PrismLauncher/instances",
        home / ".local/share/multimc/instances",
    ]:
        if idir.is_dir():
            for child in sorted(idir.iterdir(), key=lambda x: x.name.lower()):
                if not child.is_dir():
                    continue
                for sub in ("minecraft", ".minecraft"):
                    if (child / sub).is_dir():
                        add_path(child / sub)
                        break

    # Modrinth App
    mr_dir = home / ".config/ModrinthApp/profiles"
    if mr_dir.is_dir():
        for child in sorted(mr_dir.iterdir(), key=lambda x: x.name.lower()):
            if child.is_dir():
                add_path(child)

    if preferred:
        pp = Path(preferred).expanduser()
        if pp.is_dir():
            add_path(pp)

    return [inspect_profile(p) for p in found_paths]


def run_sync(
    profile_dir: Path,
    edition: str,
    apply: bool,
    force_preset: bool = False,
    unconfirmed: bool = False,
    on_log=None,
    on_status=None,
    on_progress=None,
    raw_base: str = REPO_RAW_BASE,
    api_base: str = REPO_API_BASE,
) -> dict:
    is_light = edition == "light"
    edition_name = UI["light_title"] if is_light else UI["full_title"]
    mods_dir = profile_dir / "mods"
    workspace = profile_dir / ".trimagos-sync-v2"
    stage = workspace / "stage"
    backup = workspace / "backup"
    journal = workspace / "pending.json"
    preset_marker = profile_dir / ".trimagos-light-preset.json"

    logs: list[str] = []

    def log(msg: str) -> None:
        logs.append(msg)
        if on_log:
            on_log(msg)

    def status(title: str, detail: str) -> None:
        if on_status:
            on_status(title, detail)

    def progress(pct: int) -> None:
        if on_progress:
            on_progress(pct)

    def clear_tx() -> None:
        for folder in (stage, backup):
            if folder.exists():
                shutil.rmtree(folder, ignore_errors=True)

    def restore_from_journal() -> None:
        rows = json.loads(journal.read_text(encoding="utf-8"))
        for row in rows:
            rel = row["path"]
            confirm_relative(profile_dir, rel)
            target = profile_dir / rel
            old = backup / rel
            if old.is_file():
                target.parent.mkdir(parents=True, exist_ok=True)
                os.replace(old, target)
            elif not row.get("existed") and target.is_file() and not (stage / rel).exists():
                if not row.get("hash") or sha256_file(target) == row["hash"]:
                    target.unlink(missing_ok=True)
        journal.unlink(missing_ok=True)

    phase = UI["manifest"]
    started = False
    result = {"success": False, "pending": False, "title": "", "detail": "", "failures": [], "logs": logs}

    try:
        for p in (workspace, stage, backup):
            if p.is_symlink():
                raise ValueError(UI["invalid"])
        workspace.mkdir(parents=True, exist_ok=True)
        if journal.is_file():
            assert_profile_closed(profile_dir)
            phase = UI["restore"]
            restore_from_journal()
        clear_tx()

        if apply:
            assert_profile_closed(profile_dir)
            try:
                free_gb = shutil.disk_usage(profile_dir).free / (1024**3)
                if free_gb < 1.5:
                    log(UI["low_disk"].format(free_gb, profile_dir))
            except Exception:
                pass

        log(UI["connect"])
        status(UI["updating"] if apply else UI["check"], UI["connect"])
        manifest_file = "manifest-light.json" if is_light else "manifest.json"
        manifest = fetch_json(manifest_file, raw_base=raw_base, api_base=api_base)
        files_list = manifest.get("files")
        if not isinstance(files_list, list) or manifest.get("fileCount") != len(files_list) or manifest.get("mcVersion") != "26.3":
            raise ValueError(UI["invalid"])

        preset_already_applied = False
        if is_light and not force_preset and manifest.get("presetHash") and preset_marker.is_file():
            try:
                saved = json.loads(preset_marker.read_text(encoding="utf-8"))
                if saved.get("edition") == "light" and saved.get("presetHash") == manifest.get("presetHash"):
                    preset_already_applied = True
            except Exception:
                pass
        apply_light_preset = is_light and (not preset_already_applied)

        detail_cmp = UI["compare"].format(profile_dir.name, edition_name)
        status(UI["verify"], detail_cmp)
        log(detail_cmp)

        checked = 0
        expected_paths: set[str] = set()
        to_download: list[dict] = []
        for entry in files_list:
            rel = entry["path"]
            src = entry.get("sourcePath") or rel
            is_preset = bool(entry.get("preset"))
            sha_exp = str(entry.get("sha256", "")).lower()
            phase = f"{UI['verify']} {rel}"
            if not re.match(r"^[0-9a-f]{64}$", sha_exp):
                raise ValueError(UI["invalid"])
            confirm_relative(profile_dir, rel)
            confirm_source_path(src)
            low = rel.lower()
            if low in expected_paths:
                raise ValueError(UI["invalid"])
            expected_paths.add(low)
            local_path = profile_dir / rel
            need = (not local_path.is_file()) if (is_preset and preset_already_applied) else (not test_installed_file(profile_dir, entry))
            if need:
                to_download.append({"path": rel, "sourcePath": src, "sha256": sha_exp, "preset": is_preset})
            checked += 1
            if not apply:
                progress(int(100 * checked / len(files_list)))

        has_lang_pack = any(e["path"] == "resourcepacks/Trimagos-Idiomas.zip" for e in files_list)
        need_options_sync = sync_options_txt(
            profile_dir,
            apply=False,
            enable_lang_pack=has_lang_pack,
            apply_overrides=apply_light_preset,
            overrides=manifest.get("optionsOverrides"),
            disabled_packs=manifest.get("disabledResourcePacks"),
        )
        need_remove_light_marker = (not is_light) and preset_marker.is_file()

        obsolete: list[Path] = []
        if mods_dir.is_dir():
            for f in sorted(mods_dir.glob("*.jar"), key=lambda x: x.name.lower()):
                if f"mods/{f.name}".lower() not in expected_paths:
                    obsolete.append(f)

        if not apply:
            if to_download or obsolete or need_options_sync or apply_light_preset or need_remove_light_marker:
                result["pending"] = True
                result["title"] = UI["changes"].format(edition_name)
                det = UI["counts"].format(len(to_download), len(obsolete))
                if apply_light_preset:
                    det += "\n" + UI["light_preset"]
                elif need_options_sync:
                    det += "\n" + UI["languages"]
                if unconfirmed:
                    det += "\n" + UI["warning"]
                result["detail"] = det
                log(det)
                for f in obsolete:
                    log("- " + f.name)
            else:
                result["title"] = UI["ready"]
                result["detail"] = UI["play_light"] if is_light else UI["play"]
                log(UI["verified"].format(checked))
            result["success"] = True
            return result

        # Apply mode: download in parallel
        if to_download:
            phase = UI["downloading"]
            status(UI["downloading"], UI["download"].format(0, len(to_download)))
            errs: list[str] = []
            done_count = 0
            with ThreadPoolExecutor(max_workers=3) as pool:
                futs = {
                    pool.submit(
                        download_entry, raw_base, api_base, item["sourcePath"], item["path"], item["sha256"], stage
                    ): item["path"]
                    for item in to_download
                }
                for fut in as_completed(futs):
                    rel_p = futs[fut]
                    try:
                        fut.result()
                        done_count += 1
                        pct = int(round((done_count / len(to_download)) * 95))
                        progress(pct)
                        status(UI["downloading"], UI["download"].format(done_count, len(to_download)))
                        log(f"+ {UI['updated']}: {rel_p}")
                    except Exception as exc:
                        errs.append(f"{rel_p}: {exc}")
                        log(f"ERROR {rel_p}: {exc}")
            if errs:
                result["title"] = f"{UI['failed']} ({len(errs)})"
                result["detail"] = errs[0]
                result["failures"] = errs
                return result

        assert_profile_closed(profile_dir)
        plan: list[dict] = []
        downloaded_set: set[str] = set()
        for item in to_download:
            rel = item["path"]
            downloaded_set.add(rel.lower())
            phase = f"{UI['verify']} {rel}"
            staged_file = stage / rel
            if sha256_file(staged_file) != item["sha256"]:
                raise RuntimeError(UI["bad_hash"])
            live_file = profile_dir / rel
            fhash = item["sha256"]
            if rel == "config/jade/jade.json" and live_file.is_file():
                try:
                    history = json.loads(live_file.read_text(encoding="utf-8")).get("history")
                    if history is not None:
                        obj = json.loads(staged_file.read_text(encoding="utf-8"))
                        obj["history"] = history
                        staged_file.write_text(json.dumps(obj, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
                        fhash = sha256_file(staged_file)
                except Exception:
                    pass
            plan.append({"path": rel, "existed": live_file.is_file(), "hash": fhash})

        for f in obsolete:
            rel = f"mods/{f.name}"
            confirm_relative(profile_dir, rel)
            plan.append({"path": rel, "existed": True, "hash": ""})

        if need_options_sync:
            phase = UI["light_preset"] if apply_light_preset else UI["languages"]
            opt = profile_dir / "options.txt"
            if apply_light_preset and opt.is_file():
                pre_bak = profile_dir / "options.txt.pre-light.bak"
                if not pre_bak.exists():
                    shutil.copy2(opt, pre_bak)
            stage.mkdir(parents=True, exist_ok=True)
            new_opt = stage / "options.txt"
            if opt.is_file():
                shutil.copy2(opt, new_opt)
            sync_options_txt(
                stage,
                apply=True,
                enable_lang_pack=has_lang_pack,
                apply_overrides=apply_light_preset,
                overrides=manifest.get("optionsOverrides"),
                disabled_packs=manifest.get("disabledResourcePacks"),
            )
            plan.append({"path": "options.txt", "existed": opt.is_file(), "hash": sha256_file(new_opt)})

        if is_light and manifest.get("presetHash") and apply_light_preset:
            stage.mkdir(parents=True, exist_ok=True)
            m_staged = stage / ".trimagos-light-preset.json"
            m_staged.write_text(
                json.dumps(
                    {
                        "edition": "light",
                        "presetHash": manifest["presetHash"],
                        "appliedAt": datetime.datetime.now().strftime("%Y-%m-%dT%H:%M:%S"),
                    },
                    indent=2,
                )
                + "\n",
                encoding="utf-8",
            )
            plan.append({"path": ".trimagos-light-preset.json", "existed": preset_marker.is_file(), "hash": sha256_file(m_staged)})
        elif need_remove_light_marker:
            plan.append({"path": ".trimagos-light-preset.json", "existed": True, "hash": ""})

        if plan:
            phase = UI["updating"]
            assert_profile_closed(profile_dir)
            jnew = journal.with_name("pending.json.new")
            jnew.write_text(json.dumps(plan), encoding="utf-8")
            os.replace(jnew, journal)
            started = True
            for row in plan:
                rel = row["path"]
                phase = f"{UI['updating']} {rel}"
                target = profile_dir / rel
                old = backup / rel
                new = stage / rel
                target.parent.mkdir(parents=True, exist_ok=True)
                old.parent.mkdir(parents=True, exist_ok=True)
                if not row["hash"]:
                    os.replace(target, old)
                    if rel.startswith("mods/"):
                        log(f"- {UI['removed']}: {rel}")
                else:
                    if row["existed"] and target.is_file():
                        os.replace(target, old)
                    os.replace(new, target)

        status(UI["verify"], detail_cmp)
        for entry in files_list:
            rel = entry["path"]
            phase = f"{UI['verify']} {rel}"
            is_preset = bool(entry.get("preset"))
            if is_preset and preset_already_applied and rel.lower() not in downloaded_set:
                if not (profile_dir / rel).is_file():
                    raise RuntimeError(UI["incomplete"])
            else:
                if not test_installed_file(profile_dir, entry):
                    raise RuntimeError(UI["incomplete"])
        if need_options_sync and sync_options_txt(
            profile_dir,
            apply=False,
            enable_lang_pack=has_lang_pack,
            apply_overrides=apply_light_preset,
            overrides=manifest.get("optionsOverrides"),
            disabled_packs=manifest.get("disabledResourcePacks"),
        ):
            raise RuntimeError(UI["incomplete"])

        if started:
            journal.unlink(missing_ok=True)
            started = False

        upgrade_memory = preset_already_applied and "mods/rendimiento-trimagos-26.3.jar" in downloaded_set
        if apply_light_preset or upgrade_memory:
            try:
                optimize_launcher_memory(profile_dir, log, upgrade_only=upgrade_memory)
            except Exception as exc:
                log(f"Aviso RAM: {exc}")
            if apply_light_preset:
                log("✓ " + UI["light_done"])

        log(UI["verified"].format(checked))
        progress(100)
        result["success"] = True
        result["title"] = UI["ready"]
        result["detail"] = UI["play_light"] if is_light else UI["play"]
        return result
    except Exception as exc:
        result["title"] = UI["failed"] if apply else UI["check_fail"]
        result["detail"] = str(exc)
        result["failures"] = [f"{phase}: {exc}"]
        log(f"ERROR: {exc}")
        if started:
            try:
                restore_from_journal()
                log(UI["restore"])
            except Exception as rexc:
                result["failures"].append(f"{UI['restore']}: {rexc}")
        return result
    finally:
        if not journal.is_file():
            clear_tx()


def run_gui() -> int:
    import tkinter as tk
    from tkinter import filedialog, ttk

    saved = load_saved_config()
    root = tk.Tk()
    root.title(f"Trimagos · {UI['app']}")
    root.geometry("620x660")
    root.resizable(False, False)
    root.configure(bg="#0F172A")

    style = ttk.Style(root)
    try:
        style.theme_use("clam")
    except Exception:
        pass
    style.configure("TCombobox", fieldbackground="#F8FAFC", background="#E2E8F0", foreground="#0F172A", padding=4)
    style.configure("Blue.Horizontal.TProgressbar", troughcolor="#1E293B", background="#2563EB", bordercolor="#1E293B")
    style.configure("Green.Horizontal.TProgressbar", troughcolor="#1E293B", background="#10B981", bordercolor="#1E293B")

    state = {
        "profiles": [],
        "profile_dir": saved.get("profileDir"),
        "edition": saved.get("edition") if saved.get("edition") in ("full", "light") else "full",
        "saved_edition": saved.get("edition") if saved.get("edition") in ("full", "light") else None,
        "running": False,
        "can_update": False,
    }
    ev_q: queue.Queue = queue.Queue()

    container = tk.Frame(root, bg="#0F172A", padx=20, pady=18)
    container.pack(fill="both", expand=True)

    # Header
    hdr = tk.Frame(container, bg="#0F172A")
    hdr.pack(fill="x", pady=(0, 14))
    tk.Label(hdr, text=f"Trimagos · {UI['app']}", font=("DejaVu Sans", 17, "bold"), bg="#0F172A", fg="#F8FAFC").pack(anchor="w")
    tk.Label(hdr, text=UI["pack"], font=("DejaVu Sans", 9), bg="#0F172A", fg="#94A3B8").pack(anchor="w", pady=(2, 0))

    # Profile selector
    tk.Label(container, text=UI["profile"], font=("DejaVu Sans", 10, "bold"), bg="#0F172A", fg="#E2E8F0").pack(anchor="w", pady=(0, 4))
    prof_row = tk.Frame(container, bg="#0F172A")
    prof_row.pack(fill="x", pady=(0, 12))
    profile_var = tk.StringVar()
    profile_cb = ttk.Combobox(prof_row, textvariable=profile_var, state="readonly", font=("DejaVu Sans", 9))
    profile_cb.pack(side="left", fill="x", expand=True)
    refresh_btn = tk.Button(
        prof_row,
        text=UI["refresh"],
        bg="#334155",
        fg="#FFFFFF",
        activebackground="#475569",
        activeforeground="#FFFFFF",
        relief="flat",
        font=("DejaVu Sans", 9, "bold"),
        padx=10,
        pady=4,
        cursor="hand2",
    )
    refresh_btn.pack(side="right", padx=(8, 0))

    # Edition cards
    tk.Label(container, text=UI["edition"], font=("DejaVu Sans", 10, "bold"), bg="#0F172A", fg="#E2E8F0").pack(anchor="w", pady=(0, 6))
    ed_row = tk.Frame(container, bg="#0F172A")
    ed_row.pack(fill="x", pady=(0, 12))
    ed_row.columnconfigure(0, weight=1, uniform="ed")
    ed_row.columnconfigure(1, weight=1, uniform="ed")

    full_card = tk.Frame(ed_row, bg="#1E293B", highlightbackground="#334155", highlightthickness=2, padx=12, pady=10, cursor="hand2")
    full_card.grid(row=0, column=0, sticky="nsew", padx=(0, 5))
    full_title_lbl = tk.Label(full_card, text=UI["full_title"], font=("DejaVu Sans", 11, "bold"), bg="#1E293B", fg="#F8FAFC", anchor="w")
    full_title_lbl.pack(fill="x")
    full_desc_lbl = tk.Label(full_card, text=UI["full_desc"], font=("DejaVu Sans", 8), bg="#1E293B", fg="#CBD5E1", anchor="w", justify="left", wraplength=245)
    full_desc_lbl.pack(fill="x", pady=(2, 0))

    light_card = tk.Frame(ed_row, bg="#1E293B", highlightbackground="#334155", highlightthickness=2, padx=12, pady=10, cursor="hand2")
    light_card.grid(row=0, column=1, sticky="nsew", padx=(5, 0))
    light_title_lbl = tk.Label(light_card, text=UI["light_title"], font=("DejaVu Sans", 11, "bold"), bg="#1E293B", fg="#F8FAFC", anchor="w")
    light_title_lbl.pack(fill="x")
    light_desc_lbl = tk.Label(light_card, text=UI["light_desc"], font=("DejaVu Sans", 8), bg="#1E293B", fg="#CBD5E1", anchor="w", justify="left", wraplength=245)
    light_desc_lbl.pack(fill="x", pady=(2, 0))

    # Status card
    st_card = tk.Frame(container, bg="#1E293B", highlightbackground="#334155", highlightthickness=1, padx=14, pady=12)
    st_card.pack(fill="x", pady=(0, 12))
    st_title = tk.Label(st_card, text=UI["choose"], font=("DejaVu Sans", 11, "bold"), bg="#1E293B", fg="#E2E8F0", anchor="w")
    st_title.pack(fill="x")
    st_detail = tk.Label(st_card, text=UI["hint"], font=("DejaVu Sans", 9), bg="#1E293B", fg="#94A3B8", anchor="w", justify="left", wraplength=540)
    st_detail.pack(fill="x", pady=(4, 0))

    # Action / Progress area
    act_frame = tk.Frame(container, bg="#0F172A")
    act_frame.pack(fill="x", pady=(0, 12))
    update_btn = tk.Button(
        act_frame,
        text=UI["update_full"],
        bg="#3B82F6",
        fg="#FFFFFF",
        activebackground="#2563EB",
        activeforeground="#FFFFFF",
        disabledforeground="#CBD5E1",
        relief="flat",
        font=("DejaVu Sans", 11, "bold"),
        pady=10,
        state="disabled",
        cursor="hand2",
    )
    update_btn.pack(fill="x")
    progress_bar = ttk.Progressbar(act_frame, mode="determinate", maximum=100, style="Blue.Horizontal.TProgressbar")

    # Log box
    log_frame = tk.Frame(container, bg="#020617", highlightbackground="#334155", highlightthickness=1, padx=8, pady=8)
    log_frame.pack(fill="both", expand=True)
    log_text = tk.Text(log_frame, bg="#020617", fg="#CBD5E1", relief="flat", font=("DejaVu Sans Mono", 9), state="disabled", wrap="word")
    log_scroll = tk.Scrollbar(log_frame, command=log_text.yview)
    log_text.configure(yscrollcommand=log_scroll.set)
    log_scroll.pack(side="right", fill="y")
    log_text.pack(side="left", fill="both", expand=True)

    # Footer
    foot = tk.Frame(container, bg="#0F172A")
    foot.pack(fill="x", pady=(10, 0))
    path_lbl = tk.Label(foot, text=UI["no_folder"], font=("DejaVu Sans", 8), bg="#0F172A", fg="#94A3B8", anchor="w")
    path_lbl.pack(side="left", fill="x", expand=True)
    browse_btn = tk.Button(
        foot, text=UI["browse"], bg="#334155", fg="#FFFFFF", relief="flat", font=("DejaVu Sans", 8, "bold"), padx=10, pady=5, cursor="hand2"
    )
    browse_btn.pack(side="right")
    reapply_btn = tk.Button(
        foot, text=UI["reapply_light"], bg="#047857", fg="#FFFFFF", relief="flat", font=("DejaVu Sans", 8, "bold"), padx=10, pady=5, cursor="hand2"
    )

    def append_log(msg: str) -> None:
        log_text.configure(state="normal")
        log_text.insert("end", msg + "\n")
        log_text.see("end")
        log_text.configure(state="disabled")

    def clear_log() -> None:
        log_text.configure(state="normal")
        log_text.delete("1.0", "end")
        log_text.configure(state="disabled")

    def update_edition_visuals() -> None:
        if state["edition"] == "light":
            full_card.configure(bg="#1E293B", highlightbackground="#334155")
            full_title_lbl.configure(bg="#1E293B", text=UI["full_title"])
            full_desc_lbl.configure(bg="#1E293B")
            light_card.configure(bg="#065F46", highlightbackground="#34D399")
            light_title_lbl.configure(bg="#065F46", text="✓  " + UI["light_title"])
            light_desc_lbl.configure(bg="#065F46")
            update_btn.configure(bg="#059669", activebackground="#047857")
            progress_bar.configure(style="Green.Horizontal.TProgressbar")
        else:
            full_card.configure(bg="#1D4ED8", highlightbackground="#60A5FA")
            full_title_lbl.configure(bg="#1D4ED8", text="✓  " + UI["full_title"])
            full_desc_lbl.configure(bg="#1D4ED8")
            light_card.configure(bg="#1E293B", highlightbackground="#334155")
            light_title_lbl.configure(bg="#1E293B", text=UI["light_title"])
            light_desc_lbl.configure(bg="#1E293B")
            update_btn.configure(bg="#3B82F6", activebackground="#2563EB")
            progress_bar.configure(style="Blue.Horizontal.TProgressbar")

    def selected_profile() -> dict | None:
        idx = profile_cb.current()
        if 0 <= idx < len(state["profiles"]):
            return state["profiles"][idx]
        return None

    def set_controls_enabled(enabled: bool) -> None:
        st_str = "readonly" if enabled else "disabled"
        btn_str = "normal" if enabled else "disabled"
        profile_cb.configure(state=st_str)
        refresh_btn.configure(state=btn_str)
        browse_btn.configure(state=btn_str)
        reapply_btn.configure(state=btn_str)

    def start_sync(apply: bool, force_preset: bool = False) -> None:
        if state["running"] or (apply and not state["can_update"] and not force_preset):
            return
        prof = selected_profile()
        if not prof:
            return
        pdir = Path(prof["path"])
        if not pdir.is_dir():
            return
        state["running"] = True
        state["can_update"] = False
        set_controls_enabled(False)
        reapply_btn.pack_forget()
        update_btn.pack_forget()
        progress_bar.configure(value=0)
        progress_bar.pack(fill="x", ipady=8)
        clear_log()
        if apply:
            save_config(str(pdir), state["edition"])
        st_title.configure(text=UI["updating"] if apply else UI["check"], fg="#FBBF24")
        st_detail.configure(text=UI["connect"])
        unconf = not prof["version"] or not prof["loader"]

        def worker():
            res = run_sync(
                pdir,
                edition=state["edition"],
                apply=apply,
                force_preset=force_preset,
                unconfirmed=unconf,
                on_log=lambda m: ev_q.put(("log", m)),
                on_status=lambda t, d: ev_q.put(("status", t, d)),
                on_progress=lambda p: ev_q.put(("progress", p)),
            )
            ev_q.put(("done", apply, res))

        threading.Thread(target=worker, daemon=True).start()

    def poll_queue() -> None:
        try:
            while True:
                item = ev_q.get_nowait()
                kind = item[0]
                if kind == "log":
                    append_log(item[1])
                elif kind == "status":
                    st_title.configure(text=item[1])
                    st_detail.configure(text=item[2])
                elif kind == "progress":
                    progress_bar.configure(value=item[1])
                elif kind == "done":
                    apply_flag, res = item[1], item[2]
                    progress_bar.pack_forget()
                    update_btn.pack(fill="x")
                    set_controls_enabled(True)
                    state["running"] = False
                    st_title.configure(text=res["title"])
                    st_detail.configure(text=res["detail"])
                    if not res["success"]:
                        state["can_update"] = apply_flag
                        st_title.configure(fg="#F87171")
                        update_btn.configure(text=UI["retry"], state="normal")
                    elif res["pending"]:
                        state["can_update"] = True
                        st_title.configure(fg="#6EE7B7" if state["edition"] == "light" else "#93C5FD")
                        update_btn.configure(
                            text=UI["update_light"] if state["edition"] == "light" else UI["update_full"],
                            state="normal",
                        )
                    else:
                        state["can_update"] = False
                        st_title.configure(fg="#34D399", text=UI["ready"])
                        st_detail.configure(text=UI["play_light"] if state["edition"] == "light" else UI["play"])
                        update_btn.configure(text="✓  " + UI["done"], state="disabled", bg="#064E3B")
                        if state["edition"] == "light":
                            reapply_btn.pack(side="right", padx=(0, 8))
        except queue.Empty:
            pass
        root.after(100, poll_queue)

    def on_select_profile(_evt=None) -> None:
        if state["running"]:
            return
        prof = selected_profile()
        reapply_btn.pack_forget()
        update_edition_visuals()
        if not prof:
            path_lbl.configure(text=UI["no_folder"])
            st_title.configure(text=UI["choose"], fg="#E2E8F0")
            st_detail.configure(text=UI["hint"])
            update_btn.configure(state="disabled")
            return
        pdir = Path(prof["path"])
        if not state["saved_edition"] and (pdir / ".trimagos-light-preset.json").is_file():
            state["edition"] = "light"
            update_edition_visuals()
        state["profile_dir"] = str(pdir)
        path_lbl.configure(text=f"{UI['folder']}: {pdir}")
        if (prof["version"] and prof["version"] != "26.3") or prof["loader"] in ("Forge", "NeoForge"):
            st_title.configure(text=UI["incompatible"], fg="#F87171")
            st_detail.configure(text=UI["requires"])
            update_btn.configure(state="disabled")
            return
        start_sync(apply=False)

    def set_edition(new_ed: str) -> None:
        if state["running"] or state["edition"] == new_ed:
            return
        state["edition"] = new_ed
        state["saved_edition"] = new_ed
        update_edition_visuals()
        if selected_profile():
            on_select_profile()

    def load_profiles(preferred: str | None = None) -> None:
        profs = discover_profiles(preferred)
        state["profiles"] = profs
        profile_cb["values"] = [p["label"] for p in profs]
        sel_idx = -1
        if preferred:
            for idx, p in enumerate(profs):
                if Path(p["path"]).resolve() == Path(preferred).resolve():
                    sel_idx = idx
                    break
        if sel_idx < 0 and len(profs) == 1 and profs[0]["version"] == "26.3" and str(profs[0]["loader"] or "").startswith("Fabric"):
            sel_idx = 0
        if sel_idx >= 0:
            profile_cb.current(sel_idx)
        else:
            profile_var.set("")
        on_select_profile()

    def on_browse() -> None:
        if state["running"]:
            return
        init_dir = state["profile_dir"] if state["profile_dir"] and Path(state["profile_dir"]).is_dir() else str(Path.home())
        chosen = filedialog.askdirectory(title=UI["choose"], initialdir=init_dir)
        if not chosen:
            return
        p = Path(chosen)
        if p.name.lower() == "mods" and p.parent.name.lower() != "versions":
            p = p.parent
        load_profiles(str(p))

    for w in (full_card, full_title_lbl, full_desc_lbl):
        w.bind("<Button-1>", lambda _e: set_edition("full"))
    for w in (light_card, light_title_lbl, light_desc_lbl):
        w.bind("<Button-1>", lambda _e: set_edition("light"))
    profile_cb.bind("<<ComboboxSelected>>", on_select_profile)
    refresh_btn.configure(command=lambda: load_profiles(state["profile_dir"]))
    browse_btn.configure(command=on_browse)
    update_btn.configure(command=lambda: start_sync(apply=state["can_update"]))
    reapply_btn.configure(command=lambda: start_sync(apply=True, force_preset=True))

    update_edition_visuals()
    root.after(150, lambda: load_profiles(state["profile_dir"]))
    root.after(100, poll_queue)
    root.mainloop()
    return 0


def run_cli(args) -> int:
    saved = load_saved_config()
    print("=" * 50)
    print(f"  Trimagos · {UI['app']} (Linux v2.0)")
    print("=" * 50)

    profile_dir: Path | None = Path(args.profile).expanduser() if args.profile else None
    if not profile_dir:
        profs = discover_profiles(saved.get("profileDir"))
        if profs:
            print(f"\n{UI['profile']}:")
            for idx, p in enumerate(profs, 1):
                print(f"  [{idx}] {p['label']}  ({p['path']})")
            print(f"  [0] {UI['browse']} (escribir ruta manual)")
            choice = input("\nElige un número [1]: ").strip() or "1"
            if choice == "0":
                raw_p = input("Ruta de la carpeta del perfil de Minecraft: ").strip()
                profile_dir = Path(raw_p).expanduser()
            else:
                idx = int(choice) - 1
                profile_dir = Path(profs[idx]["path"])
        else:
            raw_p = input("Ruta de la carpeta del perfil de Minecraft (ej. ~/.minecraft/versions/Modsitos): ").strip()
            profile_dir = Path(raw_p).expanduser()

    if not profile_dir.is_dir():
        print(f"ERROR: No existe la carpeta {profile_dir}", file=sys.stderr)
        return 1

    edition = args.edition
    if not edition:
        default_ed = saved.get("edition") or ("light" if (profile_dir / ".trimagos-light-preset.json").is_file() else "light")
        print(f"\n{UI['edition']}:")
        print(f"  [1] {UI['full_title']} — {UI['full_desc']}")
        print(f"  [2] {UI['light_title']} — {UI['light_desc']}")
        prompt_def = "2" if default_ed == "light" else "1"
        ed_in = input(f"\nElige versión [{prompt_def}]: ").strip() or prompt_def
        edition = "light" if ed_in == "2" else "full"

    save_config(str(profile_dir), edition)
    res = run_sync(
        profile_dir,
        edition=edition,
        apply=True,
        force_preset=args.force_preset,
        on_log=lambda m: print(m),
    )
    print("\n" + res["title"])
    print(res["detail"])
    return 0 if res["success"] else 1


def main() -> int:
    parser = argparse.ArgumentParser(description="Trimagos Mod Updater (Linux)")
    parser.add_argument("--cli", action="store_true", help="Forzar modo terminal")
    parser.add_argument("--edition", choices=("full", "light"), default=None, help="Versión del pack")
    parser.add_argument("--profile", default=None, help="Ruta de la carpeta del perfil de Minecraft")
    parser.add_argument("--force-preset", action="store_true", help="Reaplicar ajustes Light")
    args = parser.parse_args()

    use_gui = (not args.cli) and (args.edition is None) and (args.profile is None) and bool(os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY"))
    if use_gui:
        try:
            import tkinter  # noqa: F401
            return run_gui()
        except Exception:
            print("(Interfaz gráfica tkinter no disponible; usando modo terminal)\n")
    return run_cli(args)


if __name__ == "__main__":
    sys.exit(main())
