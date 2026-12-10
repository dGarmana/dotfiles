#!/usr/bin/env python3
"""Write a btop theme from Lucid's palette (~/.cache/lucid/colours.json) to $XDG_RUNTIME_DIR/btop-lucid.theme
and make running btops reload. Run by rice-showcase.sh, and by ai-usage.py whenever the palette changes."""
import json, os, subprocess
rt = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
c = {k: v["default"]["color"] for k, v in json.load(open(os.path.expanduser("~/.cache/lucid/colours.json")))["colors"].items()}
P, S, T, E = c["primary"], c["secondary"], c["tertiary"], c["error"]
t = {"main_bg": "", "main_fg": c["on_surface"], "title": c["on_surface"], "hi_fg": P,
     "selected_bg": c["surface_container_highest"], "selected_fg": P, "inactive_fg": c["outline"],
     "graph_text": c["on_surface_variant"], "meter_bg": c["outline_variant"], "proc_misc": S,
     "cpu_box": P, "mem_box": S, "net_box": T, "proc_box": c["primary_fixed_dim"], "div_line": c["outline_variant"]}
for name, g in {"temp": (T, P, E), "cpu": (P, S, E), "free": (T, T, P), "cached": (P, P, S), "available": (T, P, S),
                "used": (P, S, E), "download": (P, S, E), "upload": (T, P, S), "process": (P, S, E)}.items():
    t.update({f"{name}_start": g[0], f"{name}_mid": g[1], f"{name}_end": g[2]})
out = os.path.join(rt, "btop-lucid.theme")
with open(out + ".tmp", "w") as f:
    f.writelines(f"theme[{k}]={v}\n" for k, v in t.items())
os.replace(out + ".tmp", out)
subprocess.run(["pkill", "-USR2", "-x", "btop"])  # btop 1.4+: reload config and theme
