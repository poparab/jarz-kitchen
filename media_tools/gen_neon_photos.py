"""Resumable dish photo generator using agy (Gemini 4 Neon high). Reuses gen_dish_photos helpers.
Usage: python gen_neon_photos.py [--ids a,b] [--limit N] [--workers 8] [--sheet N]"""
import argparse, csv, json, os, re, subprocess, sys, threading, time
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, str(Path(__file__).parent))
import gen_dish_photos as g
from PIL import Image, ImageDraw, ImageFont

TOOLS = g.TOOLS; OUT = g.OUT
LOG = TOOLS / "neon_photos_log.csv"
SCR = Path.home() / "agy-jobs" / "neon_dish"
AGY = Path.home() / ".claude/tools/agy_ask.py"
MIN_FREE_MB = 2048
lock = threading.Lock(); stop = threading.Event(); start_lock = threading.Lock()
fails = {"quota": 0}

# Per-dish corrections after photo QA (what the first image got wrong).
HINTS = {
    "dish-bf-yogurt-bowl": "One bowl of thick Greek yogurt swirled with tahini and date molasses, topped with chopped walnuts. No eggs anywhere in the picture.",
    "dish-lib-soup-153": "Clear spiced beef broth with thin slices of fully cooked brown beef, bean sprouts, herbs, lime and chili. No noodles and no noodle-like vegetable spirals.",
    "dish-lib-main-049": "Fish pieces with chermoula, peppers, tomato and olives cooked and served in a clay Moroccan tagine with its conical lid set beside it.",
}


def prompt(d, wd):
    txt = g.dish_text(d); mt = d["mealType"]
    ing = ", ".join(g.key_ingredients(d))
    banned = ["pork", "wine glasses or any alcohol", "cabbage or coleslaw", "mushrooms", "okra"]
    if not re.search(r"bread|aish|pita|saj|naan|roti|toast|tortilla|wrap", txt): banned.append("bread")
    if not re.search(r"rice|basmati|freekeh|vermicelli", txt): banned.append("rice")
    if not re.search(r"potato|fries|wedges", txt): banned.append("potatoes")
    if not re.search(r"pasta|noodle|spaghetti|macaroni", txt): banned.append("pasta")
    sauce = " The sauce is in a small bowl on the side." if re.search(r"sauce|tahini|toum|harissa|shatta|chimichurri|yogurt|raita|dip|chutney|peri", txt) else ""
    if mt == "soup": style = "Served in a bowl, shot top-down at about 60 degrees."
    elif mt in ("snack", "breakfast"): style = "Small plates, bowls or jars as fits, 45-degree angle."
    else: style = "45-degree angle, matte ceramic plate."
    grill = " Real char and sear where grilled." if re.search(r"grill|kebab|kofta|tikka|skewer|chop|steak|tenderloin", txt) else ""
    desc = g.clean_summary(d.get("summary"))
    vis = f"Main elements: {ing}." + (f" Context: {desc}" if desc and len(desc) > 20 else "")
    if d["id"] in HINTS: vis += " " + HINTS[d["id"]]
    photo = (f"Photorealistic square food photograph of {d['name']}. {vis} {d['tradition']} style, restaurant-quality but plated for a home dinner in Cairo. "
             f"{style} Natural window light, shallow depth of field, warm wooden table, linen napkin, fresh herbs.{grill}{sauce} "
             f"No text, no logos, no watermark, no people, no hands. Must not contain: {', '.join(banned)}.")
    return (f"Generate exactly ONE photorealistic image with your image generation tool (generate_image, AspectRatio 1:1) . "
            f"Set the ImageName argument to exactly this path string: {wd}\photo . Do not read, move, copy or save anything yourself (the system collects the generated image automatically). Do nothing else, no commentary beyond one line. Image description: {photo}")

def log(row):
    with lock:
        new = not LOG.exists()
        with open(LOG, "a", newline="", encoding="utf8") as f:
            w = csv.writer(f)
            if new: w.writerow(["time", "id", "attempt", "status", "secs", "kb", "note"])
            w.writerow(row)

def find_png(wd):
    ps = sorted([p for e in ("png","jpg","jpeg","webp") for p in wd.rglob("*."+e)], key=lambda p: p.stat().st_mtime)
    return ps[-1] if ps else None

def once(d):
    wd = SCR / d["id"]; wd.mkdir(parents=True, exist_ok=True)
    for e in ("png","jpg","jpeg","webp"):
        for p in wd.rglob("*."+e): p.unlink()
    with start_lock:  # RAM gate + stagger
        while g.free_mb() < MIN_FREE_MB and not stop.is_set(): time.sleep(10)
        time.sleep(4)
    if stop.is_set(): return False, 0, "stopped"
    t = time.time()
    try:
        r = subprocess.run([sys.executable, str(AGY), "--model", os.environ.get("JK_IMG_MODEL", "gemini-4-hydrogen-high"), "--tools", "--write", "--job", str(wd), "--timeout", "8m", prompt(d, wd)],
                           capture_output=True, text=True, timeout=600, encoding="utf8", errors="replace")
        out = (r.stdout or "") + (r.stderr or ""); rc = r.returncode
    except subprocess.TimeoutExpired:
        return False, time.time() - t, "timeout"
    png = find_png(wd); secs = time.time() - t
    if not png:
        if re.search(r"quota|rate.?limit|429|resource.?exhausted", out, re.I):
            with lock: fails["quota"] += 1
            if fails["quota"] >= 4: stop.set()
        return False, secs, f"rc={rc} " + out[-250:].replace("\n", " ")
    g.convert(png, OUT / f"{d['id']}.webp")
    return True, secs, ""

def run(d):
    if stop.is_set(): return
    for a in (1, 2):
        ok, secs, note = once(d)
        kb = round((OUT / f"{d['id']}.webp").stat().st_size / 1024) if ok else ""
        log([time.strftime("%H:%M:%S"), d["id"], a, "ok" if ok else "fail", round(secs), kb, note])
        print(d["id"], a, "ok" if ok else "fail", round(secs), note[:120], flush=True)
        if ok or stop.is_set(): return

def sheet(n, ids, dishes):
    byid = {d["id"]: d for d in dishes}
    chunk = ids[(n-1)*40:n*40]; cols, cell, lab = 9, 176, 26
    rows = (len(chunk)+cols-1)//cols
    img = Image.new("RGB", (cols*cell, rows*(cell+lab)), "white"); dr = ImageDraw.Draw(img)
    f = ImageFont.truetype("arial.ttf", 11)
    for k, i in enumerate(chunk):
        x, y = (k%cols)*cell, (k//cols)*(cell+lab)
        p = OUT/f"{i}.webp"
        if p.exists(): img.paste(Image.open(p).convert("RGB").resize((cell-6, cell-6)), (x+3, y+3))
        nm = f"{(n-1)*40+k+1} {byid[i]['name']}"
        dr.text((x+3, y+cell), nm[:30], fill="black", font=f); dr.text((x+3, y+cell+12), nm[30:60], fill="black", font=f)
    dest = TOOLS/f"contact_neon_{n}.jpg"; img.save(dest, quality=80); print(dest, img.size)

if __name__ == "__main__":
    ap = argparse.ArgumentParser(); ap.add_argument("--ids"); ap.add_argument("--limit", type=int)
    ap.add_argument("--workers", type=int, default=8); ap.add_argument("--sheet", type=int); ap.add_argument("--force", action="store_true")
    a = ap.parse_args()
    dishes = json.load(open(g.DISHES, encoding="utf8")); byid = {d["id"]: d for d in dishes}
    ids = json.load(open(TOOLS/"needs_ai_photo.json"))
    if a.sheet: sheet(a.sheet, ids, dishes); sys.exit()
    if a.ids: ids = a.ids.split(",")
    todo = [byid[i] for i in ids if a.force or not (OUT/f"{i}.webp").exists()]
    if a.limit: todo = todo[:a.limit]
    print(len(todo), "to do", flush=True)
    with ThreadPoolExecutor(a.workers) as ex: list(ex.map(run, todo))
