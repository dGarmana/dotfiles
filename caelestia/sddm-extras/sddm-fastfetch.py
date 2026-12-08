#!/usr/bin/env python3
"""Replace the Caelestia SDDM theme's random quote with a small fastfetch-style system summary.

Runs as root at boot (sddm-fastfetch.service, before the display manager) and writes the theme's
config/quotes.json as a single entry: "text" = lines in Qt StyledText (OS/host are left out: the theme's
own caelestiafetch card already shows them),
"author" = user@host. Labels inherit the theme's text colour, so it matches any wallpaper.
Usage: sddm-fastfetch.py [OUTPUT]   (default: the installed theme's quotes.json)
"""
import html, json, os, re, socket, subprocess, sys, tempfile, time

OUT = sys.argv[1] if len(sys.argv) > 1 else "/usr/share/sddm/themes/caelestia/config/quotes.json"
USER = "coupdefri"

def fastfetch():
    raw = subprocess.run(
        ["fastfetch", "--format", "json", "-s", "os:kernel:host:cpu:gpu:memory:disk:packages"],
        capture_output=True, text=True, timeout=30).stdout
    return {m["type"]: m.get("result") for m in json.loads(raw)}

def gib(n):
    return f"{n / 1024**3:.0f} GB"

def last_update():
    # Date of the last full system upgrade, from pacman's log.
    last = None
    try:
        with open("/var/log/pacman.log", errors="replace") as f:
            for line in f:
                if "starting full system upgrade" in line:
                    last = line
    except OSError:
        return None
    m = last and re.match(r"\[(\d{4}-\d{2}-\d{2})", last)
    if not m:
        return None
    days = int((time.time() - time.mktime(time.strptime(m.group(1), "%Y-%m-%d"))) // 86400)
    return "today" if days <= 0 else ("yesterday" if days == 1 else f"{days} days ago")

def rows(d):
    r = []
    if d.get("Kernel"):
        r.append(("Kernel", d["Kernel"].get("release")))
    if d.get("CPU"):
        r.append(("CPU", re.sub(r"^(AMD|Intel\(R\)) ", "", d["CPU"].get("cpu", ""))))
    if d.get("GPU"):
        r.append(("GPU", re.sub(r"^(AMD|NVIDIA|Intel) | Graphics$", "", d["GPU"][0].get("name", ""))))
    if d.get("Memory"):
        r.append(("RAM", gib(d["Memory"]["total"])))
    if d.get("Disk"):
        root = next((x for x in d["Disk"] if x.get("mountpoint") == "/"), d["Disk"][0])
        b = root["bytes"]
        r.append(("Disk", f"{gib(b['total'] - b['free'])} / {gib(b['total'])}"))
    if d.get("Packages"):
        r.append(("Pkgs", str(d["Packages"].get("all"))))
    upd = last_update()
    if upd:
        r.append(("Updated", upd))
    return [(k, v) for k, v in r if v]

def main():
    # Qt "StyledText": only basic tags (<b>, <br>, <font>) work, no tables/CSS. The box centres each line.
    lines = "<br>".join(f"<b>{html.escape(k)}</b>&nbsp;&nbsp;{html.escape(str(v))}" for k, v in rows(fastfetch()))
    text = f"<font face='CaskaydiaCove NF' size='3'>{lines}</font>"
    data = [{"text": text, "author": f"{USER}@{socket.gethostname()}"}]
    d = os.path.dirname(OUT)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".quotes.")
    with os.fdopen(fd, "w") as f:
        json.dump(data, f, indent=2)
    os.chmod(tmp, 0o644)
    os.replace(tmp, OUT)

main()
