# Contract: weekly mise en place ("restaurant kitchen, weekly")

Owner decisions (10 Dec 2026):
- Prep rhythm: **Friday big prep** (≈17:00–20:30) + **Saturday ≤1 h** + **mid-week sauce session 1–2 h** (default Tuesday 19:30, setting).
- Every dinner = **prepped components** (weekly mise) + **finish** (fresh, < 2 min at service) + **fire** (15–20 min active).
- Herb/fresh sauces are split **base + finish**: base made in a session, the fresh part (herbs, citrus zest…) added at service.
- **3–4 house sauces/dressings per week** (+1–2 pickles/rubs) shared across dinners.
- Whole-dish batch cooking only for **reheat-friendly** dishes (tag `reheat_ok`: soups, braises, kofta in sauce, ful…). Such a dish may also cover a second meal (next-day office lunch box). Everything else is fired fresh.
- First scope: the 29 `sprint01` + 25 `scout` dishes become assemblies; the 132 `library_v5` dishes stay as they are for now.

## 1. Components (table `Components`, seed `assets/seed/components.json`)
Existing keys stay: `id, name, nameAr, role, ingredients[], steps[], keepsDays, freezable, heat, notes`.
`role` values: `sauce | dressing | pickle | rub | marinade | garnish | crunch | oil | base | salad | side | protein`.
`keepsDays` = fridge days for the **base** as made in a session (food-safety bound, see §5).

New keys (new nullable columns, schema v2):
| seed key | column | type | meaning |
|---|---|---|---|
| `freezerDays` | `freezerDays` | int? | days in freezer if `freezable` |
| `yieldQty` | `yieldQty` | real? | amount one recipe (as written in `ingredients`) makes |
| `yieldUnit` | `yieldUnit` | text? | `g` or `ml` (or `pc`) |
| `finish` | `finishJson` | JSON List<IngredientLine> | added at service per use; quantities are **per full-table use** (3 portions) |
| `prep` | `prepJson` | JSON object | `{activeMin, passiveMin, resource: hands|burner|oven|passive, who: him|her|either, finishSteps: [{text,textAr}], container, containerAr}` — minutes for ONE recipe yield |

Steps may be strings or `{text, textAr}` objects (same as dishes). Every new text needs Arabic (`nameAr`, `textAr`).

## 2. Dishes as assemblies (seed `assets/seed/dishes.json`)
- Tag `assembly` marks a dish built from components. Tag `reheat_ok` marks batch-friendly dishes.
- `components`: List of DishComponentRef, extended:
  `{role, componentId, qty?, unit?, note?, noteAr?}` — `qty/unit` = amount of the component used for this dinner, **full table** (3 portions). Rubs/marinades: amount for the protein weight. Old refs without qty stay valid.
- `ingredients`: for `assembly` dishes, ONLY the dish's own lines (protein, veg cooked at service, salad veg cut at service, carb side if any). Component ingredients are NOT repeated here.
- `prepTasks`: only dish-specific tasks (portion/marinate protein, shape kebab logs, freeze flat, thaw). NO sauce/pickle/rub-making tasks — those come from components.
- New `service` (column `serviceJson`, JSON, default `{}`):
```json
{
  "activeMin": 18,
  "pull":   [{"componentId": "cmp-chimichurri-base", "text": "Chimichurri base", "textAr": "..."},
             {"text": "Marinated chicken thighs (thawed)", "textAr": "..."}],
  "fire":   [{"atMin": 0,  "text": "Heat the grill pan very hot", "textAr": "...", "minutes": 4},
             {"atMin": 4,  "text": "Grill the chicken 5 min a side", "textAr": "...", "minutes": 10, "timerLabel": "Chicken", "tempC": 74}],
  "finish": [{"text": "Stir 15 g chopped parsley into the chimichurri base", "textAr": "..."}],
  "herNote": "Her portion to 74 °C", "herNoteAr": "..."
}
```
`atMin` = minute from the start of service; `activeMin` ≤ 20 for weeknight dishes (chef's night may be more).
- Nutrition (`kcalPerPortion` etc.) must include the components' share (qty used ÷ yield × component nutrition).

## 3. Stock of prepped components (new synced table `PrepBatches`)
`id, updatedAt, deleted` (Synced) + `componentId text, name text, madeOn dateTime, useBy dateTime, qty real, qtyLeft real, unit text, location text ('fridge'|'freezer'), sessionId text?, status text ('active'|'used'|'discarded')`.
Server table `prep_batches` (snake_case + `household_id`, RLS like the others).

## 4. Weekly prep list (app logic)
Input: the prep week's dinners (Fri→Thu) with their component refs, existing active `PrepBatches`.
Sessions: `friday` (day 0), `saturday` (day 1), `midweek` (setting `prep.midweekDay`, default Tuesday = day 4).
For each component, walk its needs by day; a batch made in session S covers need day D when `D − S ≤ keepsDays` (fridge). Prefer Friday, then Saturday, then mid-week. If no session can cover a need: if `freezable` make it Friday and freeze (thaw note), else flag "move this dinner earlier or make at service". Needs already covered by stock (qtyLeft, useBy ≥ D) are skipped. Batch qty = Σ needs × 1.15, recipe scaled by qty ÷ yieldQty. Each batch becomes a session task (minutes from `prep`, scaled sub-linearly: ×(1 + 0.3·(scale−1))).
Marking a component task done creates a `PrepBatches` row (useBy = madeOn + keepsDays, or freezerDays if frozen). Cooking a dish decrements `qtyLeft` (FIFO by useBy).
Shopping list = dish own lines + component batch lines (scaled) − pantry stock.

## 5. Shelf-life / safety bounds (fridge ≤ 4 °C) — use the LOWER of recipe sense and these
- Vinaigrettes, oil + vinegar sauce bases (no fresh herbs): 7 d · with fresh herbs/garlic chopped in: 3 d → split base + finish
- Toum (acidified garlic emulsion): 14 d · Garlic confit / garlic-in-oil / herb oil: **4 d fridge** or freeze (botulism risk) — never room temperature
- Tahini sauces: 5 d · yogurt/labneh sauces (tzatziki, garlic yogurt, raita): 4 d (pasteurized dairy only)
- Cooked chili sauces (peri-peri, shatta cooked, harissa): 10–14 d · tare/teriyaki-style glaze: 14 d
- Quick pickles (pink onions, mekhaleel quick): 21 d · spice rubs (dry): 60 d
- Cooked legumes: 4 d (freezer 90) · broth / soup base: 4 d (freezer 90)
- Raw marinated chicken/meat: fridge 2 d max, otherwise frozen flat (Mon–Thu) · raw kebab/kofta logs: 1 d fridge, else frozen
- Washed & spun greens/herbs (paper towel, box): 5 d · cut sturdy veg (peppers, onions, cauliflower, carrots): 4 d · tomatoes, cucumbers, avocado, delicate herbs: cut at service only
- TTC: her portions follow the temps in CLAUDE.md; pasteurized cheese only.

## 6. Breakfast (added 10 Dec 2026, owner feedback)
Two meals a day; workdays (Sun–Thu) need ≤15 min mornings. **One shared version for both** (same prep), **egg-free by default** (Reem dislikes eggs; Abdelrahman eats anything). His extra protein = more meat/cheese/chicken on his plate, optional boiled eggs from the weekly batch (line marked optional, him only).
New breakfast dishes, ids `dish-bf-*`, `mealType: breakfast`, tags `assembly` + `breakfast_v2` (+ `carb_day` when it has bread/wrap/tortilla):
1. Beef & cheese burrito, 2. Chicken & cheese burrito (both frozen Friday; microwave 1 min + electric grill 3 min; carb day)
3. Halloumi + sogo' (سجق) grill plate + salad (electric grill 6 min)
4. Shakshuka cup with white cheese or mini kofta, no egg (sauce base made mid-week; air fryer 9 min)
5. Ta'meya from frozen (shaped Friday, frozen raw; air fryer 10 min) + tahini + salad
6. Ful batch (olive oil, cumin, lemon; microwave 2 min) + salad + gebna
7. Hawawshi on the electric grill (assembled Friday, frozen; grill 8 min; carb day)
8. Hummus + chicken shawarma plate + salad (grab; hummus weekly batch, chicken from the prep)
9. Gebna & halloumi toastie, tomato, za'atar (electric grill 4 min; carb day)
10. Turkish yogurt bowl (Greek yogurt, tahini, date molasses, walnuts) — **him only** (tag `him_only`)
**Breakfast salad kit** (components, shared with dinner salads): washed & spun greens/herbs (5 d, Friday + refresh mid-week), cut sturdy veg (4 d), 2 dressings in jars (baladi lemon-cumin-olive oil, tahini-lemon; 5–7 d). Tomatoes/cucumbers cut each morning (2 min).
`service` for breakfasts adds: `mode` = `grab | set_and_forget | fresh`, `appliance` = `none | microwave | air_fryer | toaster | electric_grill | stove`, `waitMin` (hands-off minutes), and `nightBefore` [{text,textAr}] (e.g. "Move 2 burritos from freezer to fridge"). `activeMin` ≤ 3 for grab/set_and_forget.
App: Settings `kitchen.appliances` (default all four: microwave, air fryer, toaster, electric grill); per-person rule `her.eggs = limit` (planner avoids egg breakfasts on her plate, flags if any); breakfast feedback after eating 👍 again / 👌 ok / 👎 no / 🤨 too weird (store as Ratings with a `verdict`), and a novelty budget: at most `breakfast.newPerWeek` (default 1) never-tried breakfasts per week; 🤨 lowers it, two 👍 in a row allows it again. The old 8 sprint breakfasts stay in the library but the planner prefers `breakfast_v2`.

## 7. Three-Tier Commissary-to-Line (added 15 Dec 2026)
- **Tier 1 (Monthly Split Commissary — `/commissary`):** Split buying & prep across 4 lighter waves: `Red Meat Day` (beef/lamb cuts, flat kofta/kebab logs, slow braises), `Chicken Day` (boneless marinated thighs/breasts/strips, cooked fillings), `Seafood Day` (boneless low-mercury fillets, peeled shrimp, seafood soup packs — TTC safe), and `Bases & Butters` (shakshouka base, compound butter coins, dry spice rubs, freezable marinade pastes). Unassigned stock lives in `FreezerBags` (`cookDay = null`, `emergencyBuffer = false`, `location = 'freezer'`, `status = 'frozen'`) and `PrepBatches` (`location = 'freezer'`).
- **Tier 2 (Weekly Freshness — Friday fuller + Tuesday quick):** Friday (≤90 min freshness target when proteins are stocked; skips raw protein marinate/pack tasks and shop walk for stocked dishes) + Tuesday quick refresh for washed/spun crisp greens & sturdy veg kits, creamy sauces, quick pickles, and batching the 2–3 day thaw rotation (`planThawWave`). TTC safety guard: raw seafood stays 1-day night-before thaw only; raw chicken/meat moves up to 2 days ahead; cooked braises move up to 3 days ahead.
- **Stock-first weekly planning & shopping:** `DraftInput.stockedBags` boosts dishes already in the freezer; `planBagFixes` auto-claims unassigned commissary bags when dinners are planned; `generateNeeds` skips raw butcher/chicken/fish protein lines for dinners backed by pre-existing freezer stock while keeping fresh produce, dairy, carbs, and weekly sauce lines.
- **Daily Service Timing (Q1):** Weeknights prefer **≤15 min active** (`weeknightPreferredActiveMin = 15`), allow up to **30 min active** (`weeknightMaxActiveMin = 30`, info flag 16–30, warn >30), and allow **unlimited passive cook time** (oven, air fryer, pressure cooker).
