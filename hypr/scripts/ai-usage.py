#!/usr/bin/env python3
"""AI usage dashboard for the rice showcase (special workspace), styled like btop next to it.

Look: the btop theme made from Lucid's palette ($XDG_RUNTIME_DIR/btop-lucid.theme, btop-lucid-theme.py; re-made
here when the palette changes), so boxes, gradients and text match btop exactly: per-box border colours, "¹title" box headers,
■ gradient meters (start→mid→end by position), braille graph with a vertical gradient.
Data: tokscale (github.com/junhoyeo/tokscale), a PINNED local install (not npx @latest: it reads local AI logins):
  npm i --prefix ~/.local/share/tokscale --save-exact tokscale@4.25.0    # bump the version only after reviewing a release
JSON only:
  `usage --json` plan limits (Claude, Codex, Antigravity) · `--today --json` · `hourly --json`
"""
import json, os, re, subprocess, time
from datetime import datetime, timezone, timedelta

from rich.console import Console, Group
from rich.live import Live
from rich.text import Text

REFRESH = 60
TOKSCALE = os.path.expanduser("~/.local/share/tokscale/node_modules/.bin/tokscale")
THEME = os.path.join(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}", "btop-lucid.theme")
THEME_MAKER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "btop-lucid-theme.py")
PALETTE = os.path.expanduser("~/.cache/lucid/colours.json")
SUP = "⁰¹²³⁴⁵⁶⁷⁸⁹"


# ── theme ────────────────────────────────────────────────────────────────────
def theme():
    t = {"main_fg": "#f9e0d9", "title": "#f9e0d9", "hi_fg": "#f9b7a2", "inactive_fg": "#84716c",
         "graph_text": "#ffebcb", "meter_bg": "#84716c", "div_line": "#55443f",
         "cpu_box": "#ffaaa8", "mem_box": "#ffd8bc", "net_box": "#faab99", "proc_box": "#ffa2bd"}
    for k in ("cpu", "used", "download", "process", "available", "cached"):
        t.update({f"{k}_start": "#ffdb94", f"{k}_mid": "#f2b2f2", f"{k}_end": "#ffbbc0"})
    # Antigravity in Google blues (light → Google blue; Google's dark-theme shades, readable on the dark scheme)
    t.update(google_start="#aecbfa", google_mid="#8ab4f8", google_end="#4285f4", google_box="#8ab4f8")
    # Claude in Anthropic orange (light → brand orange → deep clay)
    t.update(claude_start="#f2b49a", claude_mid="#d97757", claude_end="#b4482a", claude_box="#d97757")
    # ChatGPT's monochrome look, kept light enough for the dark terminal background.
    t.update(codex_start="#ffffff", codex_mid="#dedede", codex_end="#aaaaaa", codex_box="#eeeeee")
    try:
        for line in open(THEME):
            if line.startswith("theme["):
                k, v = line.split("]=", 1)
                t[k[6:]] = v.strip().strip('"')
    except OSError:
        pass
    return t


def _rgb(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) for i in (0, 2, 4)]


def grad(t, name, pos):
    """btop gradient: pos 0..1 across start → mid → end."""
    a, b, c = (_rgb(t[f"{name}_{s}"]) for s in ("start", "mid", "end"))
    lo, hi, f = (a, b, pos * 2) if pos < 0.5 else (b, c, pos * 2 - 1)
    return "#%02x%02x%02x" % tuple(round(x + (y - x) * f) for x, y in zip(lo, hi))


# ── btop-style widgets ───────────────────────────────────────────────────────
def box(t, n, title, colour, lines, width, extra=""):
    """╭─¹title──────────╮ like btop (rounded corners, number in hi_fg)."""
    inner = width - 2
    head = Text("╭─", style=colour) + Text(SUP[n], style=t["hi_fg"]) + Text(title, style=f"bold {colour}")
    if extra:
        head += Text("─", style=colour) + Text(extra, style=t["inactive_fg"])
    head += Text("─" * max(0, width - head.cell_len - 1) + "╮", style=colour)
    out = [head]
    for ln in lines:
        ln = ln.copy(); ln.truncate(inner - 1)
        out.append(Text("│ ", style=colour) + ln + Text(" " * (inner - 1 - ln.cell_len)) + Text("│", style=colour))
    out.append(Text("╰" + "─" * inner + "╯", style=colour))
    return Group(*out)


def meter(t, name, pct, width, solid=None):
    """■■■■■■■■ btop meter: filled cells coloured by position (or one solid colour), empty cells in meter_bg."""
    fill = round(width * max(0, min(100, pct)) / 100)
    m = Text()
    for i in range(width):
        m.append("■", style=(solid or grad(t, name, i / max(1, width - 1))) if i < fill else t["meter_bg"])
    return m


def braille(t, name, vals, width, height):
    """btop braille graph: 2 values per cell, 4 dots per row, rows coloured bottom→top by gradient."""
    cols = width * 2
    vals = [vals[min(len(vals) - 1, int(i * len(vals) / cols))] for i in range(cols)] if vals else [0] * cols
    top = max(vals) or 1
    levels = [round(v / top * height * 4) for v in vals]
    dots_l, dots_r = (0x40, 0x04, 0x02, 0x01), (0x80, 0x20, 0x10, 0x08)  # bottom→top bits per column
    rows = []
    for r in range(height - 1, -1, -1):
        line = Text()
        colour = grad(t, name, r / max(1, height - 1))
        for c in range(width):
            ch = 0
            for side, bits in ((levels[2 * c], dots_l), (levels[2 * c + 1], dots_r)):
                for d in range(4):
                    if side > r * 4 + d:
                        ch |= bits[d]
            line.append(chr(0x2800 + ch) if ch else " ", style=colour)
        rows.append(line)
    return rows


# ── data ─────────────────────────────────────────────────────────────────────
def tokscale(*args):
    try:
        out = subprocess.run([TOKSCALE, *args, "--json", "--no-spinner"],
                             capture_output=True, text=True, timeout=120).stdout
        return json.loads(out[min(i for i in (out.find("["), out.find("{")) if i >= 0):])
    except Exception:
        return None


def until(iso):
    try:
        s = max(0, int((datetime.fromisoformat(iso.replace("Z", "+00:00")) - datetime.now(timezone.utc)).total_seconds()))
    except Exception:
        return "?"
    d, h, m = s // 86400, s % 86400 // 3600, s % 3600 // 60
    return f"{d}d {h}h" if d else f"{h}h {m:02d}m"


def human(n):
    for unit, div in (("B", 1e9), ("M", 1e6), ("k", 1e3)):
        if n >= div:
            return f"{n / div:.1f}{unit}"
    return str(int(n))


def mix(a, b, f):
    return "#%02x%02x%02x" % tuple(round(x + (y - x) * f) for x, y in zip(_rgb(a), _rgb(b)))


def plan_name(plan):
    """tokscale reports Claude's plan as e.g. "Pro ai"; show "Pro plan"."""
    plan = str(plan or "").removesuffix(" ai").strip()
    return f"{plan} plan" if plan else ""


# ── layout ───────────────────────────────────────────────────────────────────
def limits_lines(t, provider, name, width, compact=False):
    """Two rows per limit (meter, then reset time); compact puts the reset time on the meter's row."""
    lines = []
    if not provider:
        return [Text("fetching…", style=t["inactive_fg"])]
    mw = max(8, width - (38 if compact else 22))
    dim = mix(t["inactive_fg"], t["main_fg"], 0.35)  # reset line: one shade above inactive_fg
    for m in provider.get("metrics", []):
        used = m.get("used_percent") or 0
        label = Text(f"{m.get('label', '').capitalize():<8}", style=t["main_fg"])
        # the fill is usage, so the number beside it says "used"; no second "% left" number to confuse it
        pct = Text(f"{used:>4.0f}%", style=f"bold {grad(t, name, used / 100)}") + Text(" used", style=t["inactive_fg"])
        left = until(m.get("resets_at", ""))
        if compact:
            lines.append(label + meter(t, name, used, mw) + pct + Text(f"  resets {left:>7}", style=dim))
            continue
        lines.append(label + meter(t, name, used, mw) + pct)
        lines.append(Text(" " * 8) + Text(f"resets in {left}", style=dim))
    return lines


def render(state, console):
    t = theme()
    w = max(40, console.size.width)
    usage = state["usage"] or []
    usage = [p for p in usage if isinstance(p, dict)] if isinstance(usage, list) else []
    claude = next((p for p in usage if p.get("provider") == "Claude"), None)
    codex = next((p for p in usage if p.get("provider") == "Codex"), None)
    agys = [p for p in usage if p.get("provider") == "Antigravity"]  # one entry per model group (Gemini, Claude+GPT…)

    def limit_rows(compact):
        agy = []
        for p in agys:
            if len(agys) > 1:
                agy.append(Text((p.get("account") or {}).get("label", ""), style=f"bold {t['google_mid']}"))
            agy += limits_lines(t, p, "google", w, compact)
        return (limits_lines(t, claude, "claude", w, compact), limits_lines(t, codex, "codex", w, compact),
                agy or limits_lines(t, None, "google", w))

    today = state["today"] or {}
    tokens = sum(today.get(k, 0) for k in ("totalInput", "totalOutput", "totalCacheRead", "totalCacheWrite"))
    stats = (Text(human(tokens), style=f"bold {t['hi_fg']}") + Text(" tokens used today", style=t["inactive_fg"])
             + Text(" · ", style=t["inactive_fg"]) + Text(str(today.get("totalMessages", 0)), style=f"bold {t['graph_text']}")
             + Text(" messages · worth ≈ ", style=t["inactive_fg"]) + Text(f"${today.get('totalCost', 0):.2f}", style=f"bold {t['download_end']}")
             + Text(" at API prices", style=t["inactive_fg"]))

    per_hour = {e.get("hour"): e.get("output", 0) + e.get("input", 0) + e.get("cacheWrite", 0)
                for e in (state["hourly"] or {}).get("entries", []) if isinstance(e, dict)}
    now = datetime.now().replace(minute=0, second=0, microsecond=0)
    vals = [per_hour.get((now - timedelta(hours=h)).strftime("%Y-%m-%d %H:00"), 0) for h in range(23, -1, -1)]
    gw = w - 4
    # Fit the window: borders (8) + stats + axis + limits + models, the rest goes to the graph. When short on rows,
    # give up the separate reset lines first, then the blank lines, then models; the graph keeps at least 3 rows.
    n_models = min(3, len(today.get("entries", [])))
    for compact, gaps, n_models in [(False, 2, n_models), (True, 2, n_models), (True, 0, n_models)] + [
            (True, 0, n) for n in range(n_models - 1, -1, -1)]:
        limits = limit_rows(compact)
        room = console.size.height - 10 - sum(map(len, limits)) - gaps - n_models
        if room >= (4 if gaps else 3):
            break
    gap = [Text("")] if gaps else []
    b1 = box(t, 1, "claude", t["claude_box"], limits[0], w, plan_name((claude or {}).get("plan")))
    b_codex = box(t, 2, "codex · chatgpt", t["codex_box"], limits[1], w, plan_name((codex or {}).get("plan")))
    b2 = box(t, 3, "antigravity", t["google_box"], limits[2], w,
             ((agys[0].get("account") or {}).get("label", "")) if len(agys) == 1 else "")
    graph = braille(t, "download", vals, gw, max(3, room))  # stretch like btop
    axis = Text("-24h  (tokens per hour)" + " " * max(0, gw - 26) + "now", style=t["inactive_fg"])

    entries = sorted(today.get("entries", []), key=lambda e: -e.get("cost", 0))[:n_models]
    total_cost = sum(e.get("cost", 0) for e in entries) or 1
    # Match provider colors in the model list as well as in the limit panels.
    hues = iter([t["claude_mid"], t["claude_start"], t["claude_end"]])
    models = []
    for i, e in enumerate(entries):
        share = e.get("cost", 0) / total_cost * 100
        name = str(e.get('model', '?')).replace('claude-', '')
        name = name if len(name) <= 16 else name[:15] + "…"  # fixed column, so long names can't push "out" off the box
        model = name.lower()
        hue = (t["google_mid"] if "gemini" in model else
               t["codex_mid"] if re.search(r"gpt|codex|openai|^o\d", model) else
               next(hues, t["hi_fg"]))
        models.append(Text(f"{name:<17}", style=hue)
                      + meter(t, "process", share, max(6, w - 38), hue)
                      + Text(f" {human(e.get('output', 0)):>6} written", style=t["inactive_fg"]))

    b3 = box(t, 4, "today · all AI tools", t["net_box"], [stats] + gap + graph + [axis] + (gap if models else []) + models, w,
             (f"updated {state['at']}" + (f" · {state['failed']}" if state["failed"] else "")) if state["at"]
             else (state["failed"] or "loading…"))
    return Group(b1, b_codex, b2, b3)


def safe_render(state, console):
    """Unexpected tokscale JSON must not close the window: show the error and keep retrying."""
    try:
        return render(state, console)
    except Exception as e:
        return Text(f"ai-usage: can't draw tokscale data ({type(e).__name__}: {e}); retrying every {REFRESH} s",
                    style="#ffb4ab")


def valid(key, val):
    """Only replace good data with data that looks right (a rejected token can return [] or an error object)."""
    if key == "usage":
        return isinstance(val, list) and any(isinstance(p, dict) and p.get("metrics") for p in val)
    return isinstance(val, dict) and isinstance(val.get("entries"), list)


def visible():
    """Is the showcase on a screen? Yes if unknown (no Hyprland, or run by hand in another terminal)."""
    try:
        def q(what):
            return json.loads(subprocess.run(["hyprctl", what, "-j"], capture_output=True, text=True, timeout=5).stdout)
        if any((m.get("specialWorkspace") or {}).get("name") == "special:showcase" for m in q("monitors")):
            return True
        return not any(c.get("class") == "showcase-usage" for c in q("clients"))
    except Exception:
        return True


def palette_time():
    try:
        return os.stat(PALETTE).st_mtime
    except OSError:
        return None


def fetcher(state):
    """Background thread: the screen keeps redrawing (countdowns, resize) while tokscale is slow or offline.
    Nothing is fetched while the showcase is hidden; opening it with old data fetches at once."""
    last = None
    while True:
        state["visible"] = visible()
        if not state["visible"] or (last is not None and time.monotonic() - last < REFRESH):
            time.sleep(1)
            continue
        last = time.monotonic()
        if not os.access(TOKSCALE, os.X_OK):
            state["failed"] = "tokscale not installed: npm i --prefix ~/.local/share/tokscale --save-exact tokscale@4.25.0"
        else:
            ok = True
            for key, args in (("usage", ("usage",)), ("today", ("--today",)),
                              ("hourly", ("hourly", "--since", (datetime.now() - timedelta(days=1)).strftime("%Y-%m-%d")))):
                val = tokscale(*args)
                if valid(key, val):
                    state[key] = val  # shown as soon as each call lands
                else:
                    ok = False
            state["failed"] = "" if ok else "offline, retrying"
            if ok:
                state["at"] = datetime.now().strftime("%H:%M")  # stamp only fresh, complete data


def main():
    import threading
    console = Console()
    state = {"usage": None, "today": None, "hourly": None, "at": "", "failed": "", "visible": True}
    painted = palette_time()  # rice-showcase.sh has just made the theme
    threading.Thread(target=fetcher, args=(state,), daemon=True).start()
    with Live(safe_render(state, console), console=console, screen=True, auto_refresh=False) as live:
        while True:  # redraw each second: countdowns, resizes, theme changes
            now = palette_time()
            if now != painted:  # new wallpaper/theme: recolour this panel and btop
                painted = now
                subprocess.run([THEME_MAKER], stderr=subprocess.DEVNULL)
            if state["visible"]:
                live.update(safe_render(state, console), refresh=True)
            time.sleep(1)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
