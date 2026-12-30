import { assertEquals } from "jsr:@std/assert@1";
import {
  addDays, cairoParts, cairoToDate, defaultPrepStart, dinnerMsg, eveningMsg, fixedDue, parseService, prepDue,
  wantsDue, ymdOfStored,
} from "./reminders.ts";

// Cairo is UTC+2 in winter (Dec 2026) and UTC+3 in summer (Egypt observes DST, Apr-Oct).
Deno.test("cairoParts and cairoToDate", () => {
  const p = cairoParts(new Date("2026-12-10T15:00:00Z")); // Thursday 17:00 Cairo
  assertEquals([p.ymd, p.dow, p.minutes], ["2026-12-10", 4, 17 * 60]);
  assertEquals(cairoToDate("2026-12-11", 17, 0).toISOString(), "2026-12-11T15:00:00.000Z");
  assertEquals(cairoToDate("2026-07-10", 17, 0).toISOString(), "2026-07-10T14:00:00.000Z");
  assertEquals(cairoParts(new Date("2026-07-10T14:00:00Z")).minutes, 17 * 60);
});

Deno.test("ymdOfStored reads the date of local-midnight and UTC-midnight values", () => {
  assertEquals(ymdOfStored("2026-12-10T22:00:00Z"), "2026-12-11"); // Cairo midnight of the 11th
  assertEquals(ymdOfStored("2026-07-10T21:00:00Z"), "2026-07-11");
  assertEquals(ymdOfStored("2026-12-11T00:00:00Z"), "2026-12-11"); // UTC midnight
  assertEquals(addDays("2026-12-31", 1), "2027-01-01");
});

Deno.test("fixed reminders fire only inside their window", () => {
  const kinds = (iso: string) => fixedDue(new Date(iso)).map((d) => d.kind).join(",");
  assertEquals(kinds("2026-12-11T14:59:00Z"), ""); // 16:59 Cairo
  assertEquals(kinds("2026-12-11T15:00:00Z"), "dinner_setout"); // Friday 17:00
  assertEquals(kinds("2026-12-11T15:10:00Z"), "dinner_setout");
  assertEquals(kinds("2026-12-11T15:15:00Z"), "");
  assertEquals(kinds("2026-12-11T19:00:00Z"), "evening"); // 21:00 Cairo
  assertEquals(kinds("2026-12-10T17:00:00Z"), "plan_week"); // Thursday 19:00
  assertEquals(kinds("2026-12-09T17:00:00Z"), ""); // Wednesday 19:00
});

Deno.test("the evening reminder targets tomorrow, dinner targets today", () => {
  const d = fixedDue(new Date("2026-12-11T19:00:00Z"));
  assertEquals(d.map((x) => x.target), ["2026-12-12"]);
  assertEquals(fixedDue(new Date("2026-12-11T15:00:00Z"))[0].target, "2026-12-11");
});

Deno.test("DST: 17:00 in July is 14:00Z", () => {
  assertEquals(fixedDue(new Date("2026-07-10T14:00:00Z")).map((d) => d.kind), ["dinner_setout"]);
  assertEquals(fixedDue(new Date("2026-07-10T15:00:00Z")).map((d) => d.kind), []);
});

Deno.test("prep_start uses start_at, else the app defaults", () => {
  const sessions = [
    { id: "a", day: "2026-12-10T22:00:00Z", kind: "friday", start_at: null }, // Friday 11th, default 17:00 Cairo
    { id: "b", day: "2026-12-14T22:00:00Z", kind: "midweek", start_at: "2026-12-15T16:30:00Z" }, // explicit 18:30 Cairo
  ];
  assertEquals(prepDue(new Date("2026-12-11T14:29:00Z"), sessions).length, 0);
  const a = prepDue(new Date("2026-12-11T14:30:00Z"), sessions);
  assertEquals(a.map((x) => x.ref.split("@")[0]), ["a"]);
  assertEquals(prepDue(new Date("2026-12-11T14:45:00Z"), sessions).length, 0);
  assertEquals(prepDue(new Date("2026-12-15T16:00:00Z"), sessions).map((x) => x.ref.split("@")[0]), ["b"]);
  assertEquals(defaultPrepStart("2026-12-12", "saturday").toISOString(), "2026-12-12T08:00:00.000Z");
  assertEquals(defaultPrepStart("2026-12-15", "midweek").toISOString(), "2026-12-15T17:30:00.000Z");
});

Deno.test("dinner message: first 3 pull items and her note, in both languages", () => {
  const dish = {
    name: "Chimichurri chicken",
    name_ar: "فراخ شيميتشوري",
    service_json: JSON.stringify({
      pull: [{ text: "A", textAr: "ا" }, { text: "B", textAr: "ب" }, { text: "C" }, { text: "D" }],
      herNote: "Her chicken to 74 C",
      herNoteAr: "فراخها لـ 74",
    }),
  };
  const en = dinnerMsg("en", dish);
  assertEquals(en.title, "Tonight: Chimichurri chicken — set out");
  assertEquals(en.body, "Pull: A · B · C\nHer plate: Her chicken to 74 C");
  const ar = dinnerMsg("ar", dish);
  assertEquals(ar.title, "عشا النهاردة: فراخ شيميتشوري — جهّز المكونات");
  assertEquals(ar.body, "طلّع: ا · ب · C\nطبقها: فراخها لـ 74");
  assertEquals(dinnerMsg("en", null, "Eat out").title, "Tonight: Eat out — set out");
});

Deno.test("one evening message: thaw lines first, then breakfast, each only when the device chose it", () => {
  const bags = [{ label: "Kofta", at_thaw: "Add lemon" }, { label: "Shrimp" }];
  const dishes = [{ name: "x", service_json: JSON.stringify({ nightBefore: [{ text: "Move burritos", textAr: "انقل البوريتو" }] }) }];
  const both = eveningMsg("en", bags, dishes);
  assertEquals(both?.title, "Tonight in 2 minutes");
  assertEquals(both?.body, "Thaw: Kofta. Add lemon\nThaw: Shrimp\nMove burritos");
  assertEquals(both?.url, "#/freezer");
  const breakfastOnly = eveningMsg("ar", [], dishes);
  assertEquals([breakfastOnly?.body, breakfastOnly?.url], ["انقل البوريتو", "#/"]);
  assertEquals(eveningMsg("en", [], [{ name: "x", service_json: "{}" }]), null);
  assertEquals(parseService("not json").pull, []);
  assertEquals([["thaw"], ["breakfast"], ["prep_start"]].map((k) => wantsDue(k, "evening")), [true, true, false]);
  assertEquals(wantsDue(["dinner_setout"], "dinner_setout"), true);
});
