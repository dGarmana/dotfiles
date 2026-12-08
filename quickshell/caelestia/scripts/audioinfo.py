#!/usr/bin/env python3
"""Print JSON describing the live audio path: source stream -> sink, plus file info for local tracks."""
import json, subprocess, sys, urllib.parse

def run(cmd):
    try: return subprocess.run(cmd, capture_output=True, text=True, timeout=3).stdout
    except Exception: return ""

out = {}
try: objs = json.loads(run(["pw-dump"]) or "[]")
except Exception: objs = []

nodes, links, quantum, rate = {}, [], None, None
for o in objs:
    t = o.get("type", "")
    if t.endswith(":Node"): nodes[o["id"]] = o
    elif t.endswith(":Link"): links.append(o.get("info", {}))
    elif t.endswith(":Metadata") and (o.get("props") or {}).get("metadata.name") == "settings":
        for m in o.get("metadata") or []:
            if m.get("key") == "clock.quantum": quantum = m.get("value")
            if m.get("key") == "clock.rate": rate = m.get("value")

def fmt(n):
    f = ((n.get("info", {}).get("params") or {}).get("Format") or [None])[-1]
    return f if isinstance(f, dict) else None

def props(n): return n.get("info", {}).get("props") or {}

streams = [n for n in nodes.values() if props(n).get("media.class") == "Stream/Output/Audio"
           and n["info"].get("state") == "running" and fmt(n)]
want = (sys.argv[1] if len(sys.argv) > 1 else "").lower()
streams.sort(key=lambda n: want and want not in json.dumps(props(n)).lower())
if streams:
    s = streams[0]; f = fmt(s)
    out["src"] = {"app": props(s).get("application.name") or props(s).get("node.name"),
                  "format": f.get("format"), "rate": f.get("rate"), "channels": f.get("channels")}
    sink = next((nodes.get(l.get("input-node-id")) for l in links if l.get("output-node-id") == s["id"]), None)
    if sink and fmt(sink):
        sf = fmt(sink)
        out["sink"] = {"name": props(sink).get("node.nick") or props(sink).get("node.description"),
                       "format": sf.get("format"), "rate": sf.get("rate")}
        if quantum and sf.get("rate"):
            out["latencyMs"] = round(int(quantum) / sf["rate"] * 1000, 1)

url = sys.argv[2] if len(sys.argv) > 2 else ""
if url.startswith("file://"):
    path = urllib.parse.unquote(url[7:])
    try:
        p = json.loads(run(["ffprobe", "-v", "quiet", "-print_format", "json", "-show_streams",
                            "-show_format", "-select_streams", "a:0", path]) or "{}")
        st = (p.get("streams") or [{}])[0]
        br = st.get("bit_rate") or (p.get("format") or {}).get("bit_rate")
        out["file"] = {"codec": st.get("codec_name"), "rate": int(st.get("sample_rate") or 0) or None,
                       "bits": int(st.get("bits_per_raw_sample") or 0) or None,
                       "kbps": round(int(br) / 1000) if br else None}
    except Exception: pass
print(json.dumps(out))
