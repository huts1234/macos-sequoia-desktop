#!/usr/bin/python3
"""Repair missing application icons after switching to a custom icon theme.

Some third-party apps install their icons into non-standard hicolor size
directories (for example ``hicolor/1024x1024/apps`` or
``hicolor/1104x1104/apps``) that are not listed in the system
``hicolor/index.theme``.  Other apps ship a per-user ``.desktop`` override
whose ``Icon=`` name does not exist, while the system-wide ``.desktop`` file
for the same application uses a valid icon name.

Both cases make GNOME Shell fall back to ``image-missing``.  This helper
finds the real icon file, copies it into the user's indexed hicolor theme
(``~/.local/share/icons/hicolor``) under the expected name, and refreshes the
user icon cache.  Everything happens in ``$HOME`` and is idempotent.

Usage:
    repair-app-icons.py [--theme ICON_THEME]

The script prints one line per repaired icon.  It exits 0 on success
(including when nothing needs repairing) and non-zero only on fatal errors.
"""
from __future__ import annotations

import glob
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

try:
    import gi

    gi.require_version("Gtk", "4.0")
    from gi.repository import Gtk
except Exception as exc:  # pragma: no cover - depends on system Python
    print(f"repair-app-icons: cannot import GTK4 via PyGObject: {exc}", file=sys.stderr)
    sys.exit(2)

HOME = Path.home()
USER_HICOLOR = HOME / ".local/share/icons/hicolor"
MANIFEST = HOME / ".local/share/macos-sequoia-desktop/repaired-app-icons.txt"

DESKTOP_DIRS = [
    HOME / ".local/share/applications",
    Path("/usr/share/applications"),
    Path("/var/lib/snapd/desktop/applications"),
    HOME / ".local/share/flatpak/exports/share/applications",
    Path("/var/lib/flatpak/exports/share/applications"),
]

ICON_SEARCH_ROOTS = [
    Path("/usr/share/icons/hicolor"),
    USER_HICOLOR,
    Path("/usr/share/icons"),
    Path("/usr/share/pixmaps"),
    HOME / ".local/share/pixmaps",
]


def current_icon_theme() -> str:
    if "--theme" in sys.argv:
        i = sys.argv.index("--theme")
        if i + 1 < len(sys.argv):
            return sys.argv[i + 1]
    try:
        out = subprocess.check_output(
            ["gsettings", "get", "org.gnome.desktop.interface", "icon-theme"],
            text=True,
        ).strip()
        if out:
            return out.strip("'\"")
    except Exception:
        pass
    return "WhiteSur-light"


def make_theme(name: str) -> Gtk.IconTheme:
    theme = Gtk.IconTheme.new()
    theme.set_theme_name(name)
    return theme


def strip_ext(name: str) -> str:
    for ext in (".png", ".svg", ".xpm", ".ico"):
        if name.lower().endswith(ext):
            return name[: -len(ext)]
    return name


def lookup(theme: Gtk.IconTheme, icon_name: str) -> str | None:
    """Return the resolved file path for icon_name, or None if missing."""
    if icon_name.startswith("/"):
        return icon_name if os.path.exists(icon_name) else None
    base = strip_ext(icon_name)
    try:
        paintable = theme.lookup_icon(base, None, 64, 1, Gtk.TextDirection.NONE, 0)
    except Exception:
        return None
    if paintable is None or paintable.get_file() is None:
        return None
    path = paintable.get_file().get_path()
    if not path or "image-missing" in path:
        return None
    return path


def read_desktop(path: Path) -> dict[str, str]:
    data: dict[str, str] = {}
    try:
        text = path.read_text(encoding="utf-8", errors="ignore")
    except OSError:
        return data
    for key in ("Name", "Icon", "StartupWMClass", "NoDisplay"):
        m = re.search(rf"^{key}=(.*)$", text, re.M)
        if m:
            data[key] = m.group(1).strip()
    return data


def collect_desktop_entries() -> list[tuple[Path, dict[str, str]]]:
    entries: list[tuple[Path, dict[str, str]]] = []
    seen_ids: set[str] = set()
    # User directory first so its overrides win over system entries.
    for d in DESKTOP_DIRS:
        if not d.is_dir():
            continue
        for p in sorted(d.glob("*.desktop")):
            if p.name in seen_ids:
                continue
            seen_ids.add(p.name)
            entries.append((p, read_desktop(p)))
    return entries


def find_icon_file(name: str) -> Path | None:
    """Find <name>.{png,svg,xpm} anywhere in the icon search roots."""
    candidates: list[Path] = []
    for root in ICON_SEARCH_ROOTS:
        if not root.is_dir():
            continue
        for ext in ("png", "svg", "xpm"):
            for p in root.rglob(f"{name}.{ext}"):
                if p.is_file():
                    candidates.append(p)
    if not candidates:
        return None

    def score(p: Path) -> tuple[int, int]:
        # Prefer scalable SVG, then larger raster sizes, then system hicolor.
        svg = 1 if p.suffix.lower() == ".svg" else 0
        size = 0
        for part in p.parts:
            m = re.match(r"^(\d+)x(\d+)", part)
            if m:
                size = max(size, int(m.group(1)))
        return (svg, size)

    candidates.sort(key=score, reverse=True)
    return candidates[0]


def fallback_icon_from_desktop(
    desktop_path: Path, entry: dict[str, str], theme: Gtk.IconTheme
) -> str | None:
    """Find a valid icon from a sibling/system .desktop entry for the same app."""
    wmclass = entry.get("StartupWMClass", "")

    def resolve_name(icon: str) -> str | None:
        if not icon.startswith("/"):
            src = find_icon_file(strip_ext(icon))
            if src is not None:
                return str(src)
        return lookup(theme, icon)

    # 1) Same filename in the system applications directory (user override case).
    for d in DESKTOP_DIRS:
        other = d / desktop_path.name
        if other == desktop_path or not other.is_file():
            continue
        other_entry = read_desktop(other)
        icon = other_entry.get("Icon")
        if icon and icon != entry.get("Icon"):
            resolved = resolve_name(icon)
            if resolved:
                return resolved
    # 2) Any desktop file sharing StartupWMClass.
    if wmclass:
        for d in DESKTOP_DIRS:
            if not d.is_dir():
                continue
            for other in sorted(d.glob("*.desktop")):
                if other == desktop_path:
                    continue
                other_entry = read_desktop(other)
                if other_entry.get("StartupWMClass") != wmclass:
                    continue
                icon = other_entry.get("Icon")
                if icon:
                    resolved = resolve_name(icon)
                    if resolved:
                        return resolved
    return None


def install_icon(name: str, source: Path) -> Path | None:
    """Copy/convert source into the user hicolor theme under icon name."""
    suffix = source.suffix.lower()
    if suffix == ".svg":
        dest_dir = USER_HICOLOR / "scalable/apps"
        dest = dest_dir / f"{name}.svg"
        dest_dir.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, dest)
        return dest
    if suffix == ".png":
        dest_dir = USER_HICOLOR / "512x512/apps"
        dest = dest_dir / f"{name}.png"
        dest_dir.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, dest)
        return dest
    # .ico or other GdkPixbuf-readable formats: convert to PNG.
    try:
        gi.require_version("GdkPixbuf", "2.0")
        from gi.repository import GdkPixbuf

        pixbuf = GdkPixbuf.Pixbuf.new_from_file(str(source))
        if pixbuf.get_width() > 512 or pixbuf.get_height() > 512:
            scale = 512 / max(pixbuf.get_width(), pixbuf.get_height())
            pixbuf = pixbuf.scale_simple(
                max(1, int(pixbuf.get_width() * scale)),
                max(1, int(pixbuf.get_height() * scale)),
                GdkPixbuf.InterpType.BILINEAR,
            )
        dest_dir = USER_HICOLOR / "512x512/apps"
        dest = dest_dir / f"{name}.png"
        dest_dir.mkdir(parents=True, exist_ok=True)
        pixbuf.savev(str(dest), "png", [], [])
        return dest
    except Exception:
        return None


def refresh_cache() -> None:
    if shutil.which("gtk4-update-icon-cache") and USER_HICOLOR.is_dir():
        subprocess.run(
            ["gtk4-update-icon-cache", "-f", "-t", str(USER_HICOLOR)],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            check=False,
        )


def main() -> int:
    theme_name = current_icon_theme()
    theme = make_theme(theme_name)
    entries = collect_desktop_entries()

    # Group desktop entries by icon name; only consider visible entries.
    missing: dict[str, list[tuple[Path, dict[str, str]]]] = {}
    for path, entry in entries:
        if entry.get("NoDisplay", "").lower() == "true":
            continue
        icon = entry.get("Icon")
        if not icon:
            continue
        if lookup(theme, icon) is not None:
            continue
        missing.setdefault(icon, []).append((path, entry))

    repaired: list[str] = []
    for icon, refs in sorted(missing.items()):
        name = strip_ext(icon)
        if icon.startswith("/"):
            # Absolute path missing; try to find a file with the same basename.
            src = find_icon_file(name)
            target_name = name
        else:
            target_name = name
            src = find_icon_file(name)
            if src is None:
                for path, entry in refs:
                    resolved = fallback_icon_from_desktop(path, entry, theme)
                    if resolved:
                        src = Path(resolved)
                        break
        if src is None:
            print(f"repair-app-icons: no source icon found for {icon}", file=sys.stderr)
            continue
        dest = install_icon(target_name, src)
        if dest is None:
            print(f"repair-app-icons: failed to install icon for {icon}", file=sys.stderr)
            continue
        repaired.append(f"{target_name}\t{dest}")
        print(f"repair-app-icons: repaired {icon} -> {dest} (from {src})")

    if repaired:
        refresh_cache()
        MANIFEST.parent.mkdir(parents=True, exist_ok=True)
        existing: set[str] = set()
        if MANIFEST.is_file():
            existing = {line.strip() for line in MANIFEST.read_text().splitlines() if line.strip()}
        for line in repaired:
            existing.add(line.split("\t", 1)[1])
        MANIFEST.write_text("\n".join(sorted(existing)) + "\n")
        # Verify with a fresh theme instance.
        verify = make_theme(theme_name)
        for icon in sorted(missing):
            if lookup(verify, icon) is None:
                print(f"repair-app-icons: still missing after repair: {icon}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
