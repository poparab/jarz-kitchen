// Pure due-time logic and message text for the web-push reminders (no I/O, unit-tested).
// All "local" times are Africa/Cairo. Stored `day`/`cook_day` columns are the phone's local midnight
// as UTC (see dateOnly() in the app), so the date of such a value is read at +12 h (see ymdOfStored).

export const KINDS = ["dinner_setout", "thaw", "breakfast", "prep_start", "plan_week"] as const;
export type Kind = typeof KINDS[number];
export type Lang = "en" | "ar";

export function isKind(v: unknown): v is Kind {
  return typeof v === "string" && (KINDS as readonly string[]).includes(v);
}

/** A reminder is sent when the cron tick falls in [due, due + WINDOW_MIN). 15 min covers a late or skipped 10-min tick;
 *  push_sent keeps it to one send. */
export const WINDOW_MIN = 15;
export const PREP_LEAD_MIN = 30;

const TZ = "Africa/Cairo";
const fmt = new Intl.DateTimeFormat("en-GB", {
  timeZone: TZ,
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  hour: "2-digit",
  minute: "2-digit",
  weekday: "short",
  hourCycle: "h23",
});
const DOW: Record<string, number> = { Sun: 0, Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6 };

export interface CairoParts {
  ymd: string; // YYYY-MM-DD
  dow: number; // 0 = Sunday ... 6 = Saturday
  minutes: number; // minutes since local midnight
}

export function cairoParts(d: Date): CairoParts {
  const m: Record<string, string> = {};
  for (const p of fmt.formatToParts(d)) m[p.type] = p.value;
  return {
    ymd: `${m.year}-${m.month}-${m.day}`,
    dow: DOW[m.weekday],
    minutes: Number(m.hour) * 60 + Number(m.minute),
  };
}

export function addDays(ymd: string, n: number): string {
  const [y, mo, d] = ymd.split("-").map(Number);
  return new Date(Date.UTC(y, mo - 1, d + n)).toISOString().slice(0, 10);
}

/** Cairo calendar date of a stored day-like timestamp (local midnight as UTC, or UTC midnight). */
export function ymdOfStored(ts: string | Date): string {
  const t = typeof ts === "string" ? new Date(ts) : ts;
  return cairoParts(new Date(t.getTime() + 12 * 3600_000)).ymd;
}

function offsetMin(d: Date): number {
  const p = fmt.formatToParts(d);
  const m: Record<string, string> = {};
  for (const x of p) m[x.type] = x.value;
  const asUtc = Date.UTC(+m.year, +m.month - 1, +m.day, +m.hour, +m.minute);
  return Math.round((asUtc - Math.floor(d.getTime() / 60000) * 60000) / 60000);
}

/** The instant at which Cairo's wall clock reads [ymd] [hh]:[mm]. */
export function cairoToDate(ymd: string, hh: number, mm = 0): Date {
  const [y, mo, d] = ymd.split("-").map(Number);
  const guess = Date.UTC(y, mo - 1, d, hh, mm);
  let t = guess - offsetMin(new Date(guess)) * 60000;
  t = guess - offsetMin(new Date(t)) * 60000;
  return new Date(t);
}

/** Mirrors defaultStart() in features/prep/prep_repository.dart: Friday 17:00, mid-week 19:30, else 10:00. */
export function defaultPrepStart(dayYmd: string, kind: string): Date {
  if (kind === "friday") return cairoToDate(dayYmd, 17, 0);
  if (kind === "midweek") return cairoToDate(dayYmd, 19, 30);
  return cairoToDate(dayYmd, 10, 0);
}

/** What the cron sends. "evening" is the one 21:00 message for devices that chose thaw, breakfast or both. */
export type DueKind = Exclude<Kind, "thaw" | "breakfast"> | "evening";

/** Whether a device with these chosen kinds gets this reminder. */
export function wantsDue(kinds: readonly string[], due: DueKind): boolean {
  return due === "evening" ? kinds.includes("thaw") || kinds.includes("breakfast") : kinds.includes(due);
}

export interface Due {
  kind: DueKind;
  ref: string; // dedupe key within the kind (a date or a session id + start)
  target: string; // the Cairo date the data to look up belongs to
}

/** Reminders whose time is a fixed clock time. */
export function fixedDue(now: Date): Due[] {
  const p = cairoParts(now);
  const inWindow = (hh: number, mm = 0) => p.minutes >= hh * 60 + mm && p.minutes < hh * 60 + mm + WINDOW_MIN;
  const out: Due[] = [];
  if (inWindow(17)) out.push({ kind: "dinner_setout", ref: p.ymd, target: p.ymd });
  if (inWindow(21)) {
    const t = addDays(p.ymd, 1);
    out.push({ kind: "evening", ref: t, target: t });
  }
  if (p.dow === 4 && inWindow(19)) out.push({ kind: "plan_week", ref: p.ymd, target: p.ymd });
  return out;
}

export interface SessionRow {
  id: string;
  day: string;
  kind: string;
  start_at: string | null;
}

export interface PrepDue extends Due {
  sessionKind: string;
  startAt: Date;
}

/** prep_start: [PREP_LEAD_MIN] before a session's start (start_at, else the app's default start for that kind). */
export function prepDue(now: Date, sessions: SessionRow[]): PrepDue[] {
  const out: PrepDue[] = [];
  for (const s of sessions) {
    const startAt = s.start_at ? new Date(s.start_at) : defaultPrepStart(ymdOfStored(s.day), s.kind);
    if (isNaN(startAt.getTime())) continue;
    const due = startAt.getTime() - PREP_LEAD_MIN * 60_000;
    if (now.getTime() >= due && now.getTime() < due + WINDOW_MIN * 60_000) {
      out.push({ kind: "prep_start", ref: `${s.id}@${startAt.toISOString()}`, target: ymdOfStored(s.day), sessionKind: s.kind, startAt });
    }
  }
  return out;
}

// ---------------------------------------------------------------- messages

export interface Msg {
  title: string;
  body: string;
  url: string; // hash route of the web app, resolved against the service worker scope
  tag: string;
}

interface Bi {
  text?: string;
  textAr?: string;
  componentId?: string;
}

export interface ServiceInfo {
  pull: Bi[];
  nightBefore: Bi[];
  herNote?: string;
  herNoteAr?: string;
}

export function parseService(json: string | null | undefined): ServiceInfo {
  const empty: ServiceInfo = { pull: [], nightBefore: [] };
  if (!json) return empty;
  try {
    const j = JSON.parse(json);
    if (!j || typeof j !== "object") return empty;
    const list = (v: unknown): Bi[] => (Array.isArray(v) ? v.filter((x) => x && typeof x === "object") : []);
    return {
      pull: list(j.pull),
      nightBefore: list(j.nightBefore),
      herNote: typeof j.herNote === "string" ? j.herNote : undefined,
      herNoteAr: typeof j.herNoteAr === "string" ? j.herNoteAr : undefined,
    };
  } catch {
    return empty;
  }
}

const pick = (lang: Lang, en?: string, ar?: string): string => (lang === "ar" ? (ar || en || "") : (en || ar || "")).trim();

export interface DishLite {
  name: string;
  name_ar?: string | null;
  service_json?: string | null;
}

export function dinnerMsg(lang: Lang, dish: DishLite | null, freeText?: string | null): Msg {
  const name = dish ? pick(lang, dish.name, dish.name_ar ?? undefined) : (freeText ?? "").trim();
  const svc = parseService(dish?.service_json);
  const pulls = svc.pull.map((p) => pick(lang, p.text, p.textAr) || p.componentId || "").filter(Boolean).slice(0, 3);
  const her = pick(lang, svc.herNote, svc.herNoteAr);
  const lines: string[] = [];
  if (pulls.length) lines.push(`${lang === "ar" ? "طلّع" : "Pull"}: ${pulls.join(" · ")}`);
  if (her) lines.push(`${lang === "ar" ? "طبقها" : "Her plate"}: ${her}`);
  return {
    title: lang === "ar" ? `عشا النهاردة: ${name} — جهّز المكونات` : `Tonight: ${name} — set out`,
    body: lines.join("\n") || (lang === "ar" ? "افتح الصفحة لتفاصيل العشا." : "Open the app for tonight's steps."),
    url: "#/",
    tag: "dinner_setout",
  };
}

export interface BagLite {
  label: string;
  at_thaw?: string | null;
}

/** Same title and line order as the app's 21:00 reminder: bags to move first, then tomorrow's breakfast. */
export function eveningMsg(lang: Lang, bags: BagLite[], dishes: DishLite[]): Msg | null {
  const lines = bags.map((b) => {
    const note = (b.at_thaw ?? "").trim();
    return `${lang === "ar" ? "للتلاجة" : "Thaw"}: ${b.label}${note ? `. ${note}` : ""}`;
  });
  for (const d of dishes) {
    for (const s of parseService(d.service_json).nightBefore) {
      const t = pick(lang, s.text, s.textAr);
      if (t && !lines.includes(t)) lines.push(t);
    }
  }
  if (!lines.length) return null;
  return {
    title: lang === "ar" ? "الليلة في دقيقتين" : "Tonight in 2 minutes",
    body: lines.slice(0, 6).join("\n"),
    url: bags.length ? "#/freezer" : "#/",
    tag: "evening",
  };
}

export function prepMsg(lang: Lang, sessionKind: string, startAt: Date): Msg {
  const when = cairoParts(startAt).minutes;
  const hhmm = `${String(Math.floor(when / 60)).padStart(2, "0")}:${String(when % 60).padStart(2, "0")}`;
  const names: Record<string, [string, string]> = {
    friday: ["Friday big prep", "تحضير الجمعة الكبير"],
    saturday: ["Saturday prep + chef's night", "تحضير السبت وعشا الشيف"],
    midweek: ["Mid-week sauce session", "تحضير منتصف الأسبوع"],
  };
  const n = names[sessionKind] ?? ["Prep session", "جلسة تحضير"];
  return {
    title: lang === "ar" ? "التحضير يبدأ بعد 30 دقيقة" : "Prep starts in 30 minutes",
    body: `${lang === "ar" ? n[1] : n[0]} · ${hhmm}`,
    url: "#/prep",
    tag: "prep_start",
  };
}

export function planWeekMsg(lang: Lang): Msg {
  return {
    title: lang === "ar" ? "خطّط للأسبوع الجاي" : "Plan next week",
    body: lang === "ar" ? "حوالي 3 دقايق." : "About 3 minutes.",
    url: "#/plan/swipe",
    tag: "plan_week",
  };
}

export function testMsg(lang: Lang): Msg {
  return {
    title: lang === "ar" ? "التذكيرات شغالة" : "Reminders are on",
    body: lang === "ar" ? "ده اختبار من مطبخ جارز." : "This is a test from Jarz Kitchen.",
    url: "#/settings",
    tag: "test",
  };
}
