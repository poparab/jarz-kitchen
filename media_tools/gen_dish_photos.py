"""Resumable dish photo generator using Codex CLI image generation.

Usage:
  python gen_dish_photos.py [--limit N] [--ids id1,id2] [--force] [--workers 3]
  python gen_dish_photos.py --sheet N     # contact sheet for dishes (N-1)*40 .. N*40
"""
import argparse, csv, glob, json, os, re, subprocess, sys, threading, time, ctypes
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

APP = Path(r"E:\Abdelrahman Mamdouh\Claude\Diet\app")
DISHES = APP / "jarz_kitchen/assets/seed/dishes.json"
OUT = APP / "media/dishes"
TOOLS = APP / "media_tools"
LOG = TOOLS / "dish_photos_log.csv"
SCRATCH = Path(r"C:\Users\Abdo\AppData\Local\Temp\claude\s\956102816332\scratchpad\dishimg")
MIN_FREE_MB = 600
import shutil
CODEX = shutil.which("codex.cmd") or shutil.which("codex")
lock = threading.Lock()
stop_flag = threading.Event()

SKIP = re.compile(r"\b(salt|pepper|oil|water|cumin|coriander|paprika|cinnamon|cardamom|turmeric|stevia|sugar|"
                  r"flakes|powder|ground|baking|vinegar|garlic powder|bay|clove|nutmeg|sumac|za.?atar|seasoning|"
                  r"honey|ice|cooking spray|mustard seed|fenugreek)\b", re.I)


def free_mb():
    class MS(ctypes.Structure):
        _fields_ = [("l", ctypes.c_ulong), ("ml", ctypes.c_ulong), ("tp", ctypes.c_ulonglong),
                    ("ap", ctypes.c_ulonglong), ("tpf", ctypes.c_ulonglong), ("apf", ctypes.c_ulonglong),
                    ("tv", ctypes.c_ulonglong), ("av", ctypes.c_ulonglong), ("ev", ctypes.c_ulonglong)]
    m = MS(); m.l = ctypes.sizeof(MS)
    ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(m))
    return m.ap // (1024 * 1024)


def clean_summary(s):
    s = re.split(r"\bBuy:", s or "")[0]
    parts = re.split(r"(?<=[.!?])\s+", s)
    keep = [p for p in parts if not re.search(r"\b(week [A-D]|Prep night|Fri\b|Sat\b|Sun\b|Mon\b|Tue\b|Wed\b|Thu\b|min\b|kcal|EGP)", p)]
    return " ".join(keep).strip()[:260]


def key_ingredients(d):
    names, seen = [], set()
    for i in d.get("ingredients", []):
        n = i.get("name", "")
        n0 = re.sub(r"\s+", " ", re.sub(r"\(.*?\)", "", n)).replace(" ,", ",").strip()
        if not n0 or SKIP.search(n0) or n0.lower() in seen:
            continue
        q = i.get("qty")
        if isinstance(q, (int, float)) and i.get("unit") == "g" and q < 25:
            continue
        seen.add(n0.lower()); names.append(n0)
        if len(names) >= 6:
            break
    return names


def dish_text(d):
    return (json.dumps(d.get("ingredients", []), ensure_ascii=False) + " " + str(d.get("carbSide")) + " " + d["name"]).lower()


def build_prompt(d):
    mt = d["mealType"]
    ing = ", ".join(key_ingredients(d))
    desc = clean_summary(d.get("summary"))
    txt = dish_text(d)
    banned = ["pork", "wine glasses or any alcohol", "cabbage or coleslaw", "mushrooms", "okra"]
    if not re.search(r"bread|baladi bread|aish|pita|saj|naan|roti|toast|tortilla|wrap", txt): banned.append("bread")
    if not re.search(r"rice|basmati|freekeh|vermicelli", txt): banned.append("rice")
    if not re.search(r"potato|fries|wedges", txt): banned.append("potatoes")
    sauce = " Include a small bowl of the sauce on the side." if re.search(r"sauce|tahini|toum|harissa|shatta|chimichurri|yogurt|raita|dip|chutney|peri", txt) else ""
    if mt == "soup":
        style = "Served in a bowl, shot from a top-down 60 degree angle."
    elif mt == "snack":
        style = "Small plate, bowl or jar as fits, shot at a 45-degree angle."
    elif mt == "breakfast":
        style = "Breakfast table, small plates, bowls or jars as fits, shot at a 45-degree angle."
    else:
        style = "Shot at a 45-degree angle on a matte ceramic plate."
    grill = " Appetizing char and sear where grilled." if re.search(r"grill|kebab|kofta|tikka|skewer|chop|steak|tenderloin|roast", txt) else ""
    return (f"Square food photograph of {d['name']}: {desc} Key visible ingredients: {ing}. "
            f"{d['tradition']} style, as served at a good restaurant but plated for a home dinner in Cairo. "
            f"{style} Natural window light, shallow depth of field, warm wooden table, a linen napkin, fresh herbs.{grill}{sauce} "
            f"Realistic photo, square 1:1, no text, no logos, no watermark, no people, no hands. "
            f"Do NOT show: {', '.join(banned)}. "
            f"Use your image generation tool and save the result as photo.png in the current directory.")


def log(row):
    with lock:
        new = not LOG.exists()
        with open(LOG, "a", newline="", encoding="utf8") as f:
            w = csv.writer(f)
            if new: w.writerow(["time", "id", "attempt", "status", "secs", "kb", "note"])
            w.writerow(row)


def convert(png, dest):
    im = Image.open(png).convert("RGB")
    w, h = im.size; s = min(w, h)
    im = im.crop(((w - s) // 2, (h - s) // 2, (w - s) // 2 + s, (h - s) // 2 + s)).resize((800, 800), Image.LANCZOS)
    im.save(dest, "WEBP", quality=80)


def gen_once(d, attempt):
    wd = SCRATCH / d["id"]
    wd.mkdir(parents=True, exist_ok=True)
    for p in wd.glob("*.png"): p.unlink()
    while free_mb() < MIN_FREE_MB and not stop_flag.is_set():
        time.sleep(15)
    t = time.time()
    try:
        r = subprocess.run([CODEX, "exec", "-m", "gpt-6-luna", "-c", "model_reasoning_effort=low", "--skip-git-repo-check", "--sandbox", "workspace-write", "-C", str(wd),
                            "--", build_prompt(d)], capture_output=True, text=True, timeout=420, encoding="utf8", errors="replace")
        out = (r.stdout or "") + (r.stderr or "")
    except subprocess.TimeoutExpired:
        return False, time.time() - t, "timeout"
    pngs = sorted(wd.rglob("*.png"), key=lambda p: p.stat().st_mtime)
    secs = time.time() - t
    if not pngs:
        note = out[-300:].replace("\n", " ")
        if re.search(r"rate.?limit|usage limit|quota|429", out, re.I): stop_flag.set(); note = "RATE_LIMIT " + note
        return False, secs, note
    OUT.mkdir(parents=True, exist_ok=True)
    convert(pngs[-1], OUT / f"{d['id']}.webp")
    return True, secs, ""


def run_dish(d):
    if stop_flag.is_set(): return
    for attempt in (1, 2):
        ok, secs, note = gen_once(d, attempt)
        kb = round((OUT / f"{d['id']}.webp").stat().st_size / 1024) if ok else ""
        log([time.strftime("%H:%M:%S"), d["id"], attempt, "ok" if ok else "fail", round(secs), kb, note])
        print(d["id"], attempt, "ok" if ok else "fail", round(secs), note[:100], flush=True)
        if ok or stop_flag.is_set(): return


def sheet(n, dishes):
    chunk = dishes[(n - 1) * 40: n * 40]
    cols, cell, lab = 9, 176, 30
    rows = (len(chunk) + cols - 1) // cols
    img = Image.new("RGB", (cols * cell, rows * (cell + lab)), "white")
    dr = ImageDraw.Draw(img)
    try: font = ImageFont.truetype("arial.ttf", 11)
    except Exception: font = ImageFont.load_default()
    for k, d in enumerate(chunk):
        x, y = (k % cols) * cell, (k // cols) * (cell + lab)
        p = OUT / f"{d['id']}.webp"
        if p.exists():
            img.paste(Image.open(p).convert("RGB").resize((cell - 6, cell - 6)), (x + 3, y + 3))
        nm = f"{(n-1)*40+k+1} {d['name']}"
        dr.text((x + 3, y + cell), nm[:30], fill="black", font=font)
        dr.text((x + 3, y + cell + 12), nm[30:60], fill="black", font=font)
    dest = TOOLS / f"contact_dish_{n}.jpg"
    img.save(dest, quality=82); print(dest, img.size)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--limit", type=int); ap.add_argument("--ids"); ap.add_argument("--force", action="store_true")
    ap.add_argument("--workers", type=int, default=3); ap.add_argument("--sheet", type=int)
    a = ap.parse_args()
    dishes = json.load(open(DISHES, encoding="utf8"))
    if a.sheet: sheet(a.sheet, dishes); sys.exit()
    todo = [d for d in dishes if a.force or not (OUT / f"{d['id']}.webp").exists()]
    if a.ids:
        want = set(a.ids.split(",")); todo = [d for d in dishes if d["id"] in want and (a.force or not (OUT / f"{d['id']}.webp").exists())]
    if a.limit: todo = todo[:a.limit]
    print(len(todo), "to do", flush=True)
    ex = ThreadPoolExecutor(a.workers)
    futs = []
    for i, d in enumerate(todo):
        futs.append(ex.submit(run_dish, d));
    ex.shutdown(wait=True)

