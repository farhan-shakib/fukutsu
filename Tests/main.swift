import Foundation

var failures = 0
func check(_ ok: Bool, _ what: String) {
    print(ok ? "ok    \(what)" : "FAIL  \(what)")
    if !ok { failures += 1 }
}
let today = "2026-12-23"
Day.firstWeekday = 2 // weeks start on Monday, whatever this Mac uses
extension TaskItem {
    func with(_ change: (inout TaskItem) -> Void) -> TaskItem { var t = self; change(&t); return t }
}
func task(_ kind: TaskKind = .check, target: Double = 1, created: String = "2026-12-01", _ e: [String: Double] = [:]) -> TaskItem {
    TaskItem(name: "T", kind: kind, target: target, created: created, entries: e)
}

check(Day.recent(3, today: today) == ["2026-12-23", "2026-12-22", "2026-12-21"], "days run newest first")
check(Day.recent(2, today: "2027-01-01") == ["2027-01-01", "2026-12-31"], "days cross a year")
check(Day.weekday(today) == 4 && Day.number("2026-12-03") == "3", "weekday and day number")
check((0..<800).allSatisfy { Day.add(-$0, to: Day.add($0, to: "2026-01-01")) == "2026-01-01" }, "day math survives clock changes")

check(Day.calendar.weekdaySymbols[3].count > Day.shortWeekday(today).count, "full weekday names in insights")

var c = task()
c.tap(today); check(c.state(today) == .done, "first click ticks")
c.tap(today); check(c.state(today) == .skipped && c.entries.isEmpty, "second click skips")
c.tap(today); check(c.state(today) == .blank && c.skips == nil, "third click empties")
c.entries[today] = 0; check(c.state(today) == .blank && !c.isDone(today), "an old cross reads as empty")
c.tap(today); check(c.isDone(today), "and one click ticks it")
var n = task(.count, target: 2)
n.tap(today); check(n.state(today) == .count(1, reached: false), "count goes up")
n.tap(today); check(n.isDone(today), "count reaches target")

let s = task(.check, ["2026-12-22": 1, "2026-12-21": 1, "2026-12-20": 0, "2026-12-19": 1, "2026-12-18": 1, "2026-12-17": 1])
check(Stats(today: today).currentStreak(s) == 2, "open today keeps the streak")
check(Stats(today: today).bestStreak(s) == 3, "best streak")
check(Stats(today: today).currentStreak(task()) == 0 && Stats(today: today).bestStreak(task()) == 0, "empty task has no streak")

let r = Stats(today: today).tally([task(created: "2026-12-20", ["2026-12-22": 1])], days: Day.recent(30, today: today))
check(r == (1, 3), "days before creation and open today don't count")
check(Stats(today: today).rate([], days: [today]) == nil, "no tasks, no rate")
check(Stats(today: today).insights([]).isEmpty, "no tasks, no insights")
check(Stats(today: today).insights([s]).allSatisfy { !$0.detail.isEmpty }, "insights have text")
let run = task(.check, ["2026-12-22": 1, "2026-12-21": 1, "2026-12-20": 1])
check(Stats(today: today).insights([run]).contains { $0.id.hasPrefix("risk") }, "streak at risk is flagged")

check((0..<4000).allSatisfy { n in
    let k = Day.add(n, to: "2023-01-01")
    let real = Day.calendar.date(byAdding: .day, value: n, to: Day.date("2023-01-01")!)!
    return k == Day.key(real) && Day.weekday(k) == Day.calendar.component(.weekday, from: real)
}, "day arithmetic matches the system calendar")
check(Day.weekStart(today) == "2026-12-21" && Day.weekStart("2026-12-20") == "2026-12-14", "weeks start on Monday")

check(Day.lastWeekday == 1, "a Monday week ends on Sunday")

// Weekly goal of 3. Weeks of Dec 7 and 14 reach it, this week has 1 so far.
var w = task(created: "2026-12-07", ["2026-12-07": 1, "2026-12-09": 1, "2026-12-11": 1,
    "2026-12-14": 1, "2026-12-15": 1, "2026-12-20": 1, "2026-12-21": 1])
w.perWeek = 3
check(Stats(today: today).currentStreak(w) == 2 && Stats(today: today).bestStreak(w) == 2, "weekly streak counts weeks, open week doesn't break it")
check(Stats.streakText(2, w) == "2 weeks" && Stats.streakText(1, run) == "1 day", "streak wording")
var w2 = w; w2.entries["2026-12-22"] = 1; w2.entries[today] = 1
check(Stats(today: today).currentStreak(w2) == 3, "reaching this week's goal adds a week")
var w3 = w; w3.entries["2026-12-15"] = nil
check(Stats(today: today).currentStreak(w3) == 0 && Stats(today: today).bestStreak(w3) == 1, "a missed week breaks the streak")
check(!Stats(today: today).isDue(w, on: "2026-12-16") && Stats(today: today).isDue(w, on: today) && Stats(today: today).isDue(w3, on: "2026-12-16"), "rest days in a good week aren't due")
check(!Stats(today: today).isDue(w, on: "2026-12-06"), "days before a task existed aren't due")
check(Stats(today: "2026-12-20").rate([w], days: Day.recent(14, today: "2026-12-20")) == 1, "a kept weekly goal is 100%")
var late = w; late.entries["2026-12-21"] = nil
check(Stats(today: "2026-12-25").insights([late]).contains { $0.id.hasPrefix("week") }, "weekly goal that needs every day left is flagged")
check(!Stats(today: today).insights([late]).contains { $0.id.hasPrefix("week") }, "weekly goal with slack is not flagged")

// Pauses. Week of Dec 21 to 27, today is Wednesday the 23rd.
let sick = Stats(today: today, paused: ["2026-12-20": .sick])
check(sick.currentStreak(s) == 5 && Stats(today: today).currentStreak(s) == 2, "a paused day doesn't break a streak or add to it")
check(!sick.isDue(s, on: "2026-12-20") && sick.tally([s], days: ["2026-12-20"]).possible == 0, "a paused day asks for nothing")
let weekOff = Stats(today: today, paused: Dictionary(uniqueKeysWithValues: Stats.week(of: "2026-12-14").map { ($0, Pause.travelling) }))
var trip = w; for d in Stats.week(of: "2026-12-14") { trip.entries[d] = nil }
check(weekOff.currentStreak(trip) == 1 && Stats(today: today).currentStreak(trip) == 0, "a week off keeps a weekly streak")
let halfOff = Stats(today: today, paused: ["2026-12-21": .sick, "2026-12-22": .sick, "2026-12-23": .sick])
check(halfOff.weekGoal(w, of: today) == 2 && Stats(today: today).weekGoal(w, of: today) == 3, "a weekly goal shrinks with paused days")
var pd = AppData(); pd.setPause(.resting, from: "2026-12-30", to: "2027-01-02")
check(pd.paused.count == 4 && pd.paused["2027-01-01"] == .resting, "pause a range over new year")
pd.setPause(nil, from: "2026-12-31", to: "2026-12-31"); check(pd.paused.count == 3, "resume one day")

// Mondays and Thursdays only.
var mt = task(created: "2026-12-07", ["2026-12-07": 1, "2026-12-10": 1, "2026-12-14": 1, "2026-12-17": 1, "2026-12-21": 1]); mt.weekdays = [2, 5]
check(Stats(today: today).currentStreak(mt) == 5 && Stats.streakText(5, mt) == "5 times", "weekday streak skips other days")
check(!Stats(today: today).isDue(mt, on: today) && Stats(today: today).isDue(mt, on: "2026-12-24"), "due only on its weekdays")
check(Stats(today: today).rate([mt], days: Day.recent(14, today: today)) == 1, "other weekdays don't lower the rate")
mt.entries["2026-12-14"] = nil; check(Stats(today: today).currentStreak(mt) == 2, "a missed weekday breaks it")

// Reminders.
func fires(_ t: TaskItem, _ p: [String: Pause] = [:]) -> [Fire] { ReminderPlan.fires(t, stats: Stats(today: today, paused: p)) }
check(fires(task()) == [Fire()], "open task: one daily reminder")
let doneToday = fires(task(.check, [today: 1]))
check(doneToday.count == 7 && doneToday.contains(Fire(day: "2026-12-30")) && !doneToday.contains(Fire(day: today)), "done today: starts again next week on this weekday")
check(fires(mt) == [Fire(weekday: 5), Fire(weekday: 2)], "reminds only on its weekdays")
let away = fires(task(), ["2026-12-31": .travelling])
check(away.contains(Fire(day: "2026-12-24")) && away.contains(Fire(day: "2027-01-07")) && !away.contains(Fire(day: "2026-12-31")) && !away.contains(Fire(weekday: 5)), "a paused day ahead is skipped")
check(fires(w2).filter { $0.day != nil }.allSatisfy { $0.day! > "2026-12-27" } && fires(w2).count == 7, "weekly goal reached: quiet until next week")

// Review.
check(Stats(today: today).reviewWeek == "2026-12-14" && Stats(today: "2026-12-27").reviewWeek == "2026-12-21", "review looks at the right week")
var noted = task(created: "2026-12-01", ["2026-12-14": 1, "2026-12-15": 1]); noted.notes = ["2026-12-16": "knee hurt"]; noted.name = "Walk"
let rv = Stats(today: today).review([w, noted], week: "2026-12-14")
check(rv.kept.map(\.id) == [w.id] && rv.slipped.map(\.done) == [2] && rv.slipped[0].asked == 7, "review splits kept and slipped")
check(rv.notes.count == 1 && rv.adjust.contains("Walk"), "review shows notes and one change")
check(Stats(today: today).review([], week: "2026-12-14").adjust.isEmpty, "empty review")

// One-off tasks.
var td = AppData(); td.todos = [Todo(name: "late", created: today, due: "2026-12-20"), Todo(name: "now", created: today, due: today),
    Todo(name: "later", created: today, due: "2026-12-24"), Todo(name: "any", created: today), Todo(name: "did", created: today, due: today, done: today)]
check(td.todosDue(today).map(\.name) == ["late", "now"], "to-dos due")
check(td.chosenColor(task()) == nil, "no color picked")

// Islamic dates, against published Umm al-Qura dates.
check(Hijri("2025-03-01", offset: 0)?.text == "1 Ramadan 1446" && Hijri("2026-02-18", offset: 0)?.text == "1 Ramadan 1447", "Ramadan 1446 and 1447")
check(Hijri("2026-05-27", offset: 0)?.text == "10 Dhu al-Hijjah 1447", "Eid al-Adha 1447")
check(Hijri("2026-02-18", offset: -1)?.monthName == "Shaban" && Hijri("2026-02-19", offset: -1)?.text == "1 Ramadan 1447", "a day behind crosses the month")
check(Hijri.usualOffset("Asia/Dhaka") == -1 && Hijri.usualOffset("Asia/Riyadh") == 0, "usual offset by time zone")
check(Hijri.range(from: Hijri("2026-02-10", offset: 0)!, to: Hijri("2026-02-20", offset: 0)!) == "Shaban – Ramadan 1447", "month range")
var hs = AppSettings()
check(hs.ordered("23", "13") == ("23", "13"), "Gregorian first by default")
hs.hijriFirst = true; check(hs.ordered("23", "13") == ("13", "23"), "Islamic date first when chosen")
hs.hideHijri = true; check(hs.hijri(today) == nil && hs.ordered("23", nil) == ("23", nil), "hidden Islamic date never leaves a gap")

// Both dates in text, and Islamic years.
hs.dates = .hijri
check(hs.hideHijri == nil && hs.ordered("23", "13") == ("13", nil) && hs.hijri(today) != nil, "Hijri date only")
hs.hijriFirst = nil
check(YearSpan.shown(hs, today: today, back: 0).title == "\(hs.hijri(today)!.year)" && YearSpan.shown(hs, today: today, back: 0).second == nil, "Hijri only draws the Hijri year alone")
hs.dates = .gregorian
check(hs.hijri(today) == nil && hs.ordered("23", nil) == ("23", nil) && YearSpan.shown(hs, today: today, back: 0).second == nil, "Gregorian date only")
hs.dates = .both
check(hs.ordered("23", "13") == ("23", "13") && hs.hideHijri == nil && hs.hideGregorian == nil, "both dates again")
check((try? JSONDecoder().decode(AppSettings.self, from: Data(#"{"hijriFirst":true}"#.utf8)))?.dates == .both, "older settings still show both")
var both = AppSettings(); both.hijriOffset = -1
check(both.dayMonth(today).second == "13 Rajab" && both.dateText(today).hasSuffix(" · 13 Rajab"), "Gregorian then Islamic")
both.hijriFirst = true
check(both.dateText(today).hasPrefix("\(Day.shortWeekday(today)), 13 Rajab · "), "Islamic then Gregorian")
for off in [-1, 0, 1] {
    let y = YearSpan.hijri(1448, offset: off)!, next = YearSpan.hijri(1449, offset: off)!
    let a = Hijri(Day.key(serial: y.first), offset: off)!, z = Hijri(Day.key(serial: y.last), offset: off)!
    check(a.text == "1 Muharram 1448" && z.month == 12 && z.year == 1448 && next.first == y.last + 1 && [354, 355].contains(y.last - y.first + 1), "Islamic year edges, offset \(off)")
    check(y.months.enumerated().allSatisfy { Hijri(Day.key(serial: $1.start), offset: off).map { $0.day } == 1 && Hijri(Day.key(serial: $1.start), offset: off)!.month == $0 + 1 }, "Islamic months start on day 1, offset \(off)")
}
check(YearSpan.shown(both, today: today, back: 0).title == "1448" && YearSpan.shown(AppSettings(), today: today, back: 1).title == "2025", "year follows the main date")

// Time ranges and the timetable.
var tr = TimeRange(start: 1380, end: 360)
check(tr.length == 420 && tr.endsNextDay && !TimeRange(start: 1380, end: 0).endsNextDay && TimeRange(start: 1380, end: 0).length == 60, "ranges across midnight")
tr.move(to: 1320); check(tr == TimeRange(start: 1320, end: 300), "moving keeps the length")
check(TimeRange.minutes(TimeRange.date(605)) == 605, "clock round trip")
func timed(_ a: Int, _ b: Int) -> TaskItem { var t = task(.check); t.time = TimeRange(start: a, end: b); return t }
func table(_ ts: [TaskItem], _ day: String = today) -> [Timetable.Block] { var d = AppData(); d.tasks = ts; return Timetable.blocks(d, on: day) }
check(table([timed(540, 600), timed(600, 660)]).map(\.columns) == [1, 1], "back to back takes full width")
let lap = table([timed(540, 660), timed(570, 600), timed(610, 700), timed(720, 780)])
check(lap.map(\.column) == [0, 1, 1, 0] && lap.map(\.columns) == [2, 2, 2, 1], "overlaps share the width")
check(table([timed(540, 545), timed(550, 560)]).map(\.columns) == [2, 2], "very short blocks don't cover each other")
let night = table([timed(1380, 360)])
check(night.map(\.start) == [0, 1380] && night.map(\.end) == [360, 1440] && night.map(\.day) == [Day.add(-1, to: today), today], "a night is split over two days")
var once = timed(540, 600); once.weekdays = [Day.weekday(Day.add(1, to: today))]
check(table([once]).isEmpty && table([once], Day.add(1, to: today)).count == 1, "only on its weekdays, future ones too")
var early = timed(540, 600); early.created = today; check(table([early], Day.add(-1, to: today)).isEmpty, "not before it was created")
var tdata = AppData(); var errand = Todo(name: "E", created: today, due: today); errand.time = TimeRange(start: 60, end: 120)
tdata.todos = [errand]; tdata.tasks = [task(.check)]
check(Timetable.blocks(tdata, on: today).count == 1 && Timetable.withoutTime(tdata, on: today).count == 1, "one-offs show; tasks without a time are listed")
check((try? JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(tdata))) == tdata, "times are saved")

// Dragging on the timetable.
let hr = TimeRange(start: 540, end: 600)
check(hr.moved(by: 50) == TimeRange(start: 585, end: 645), "moves in quarter hours")
check(hr.moved(by: -9999).start == 0 && hr.moved(by: 9999).start == 1425 && hr.moved(by: 9999).length == 60, "a move stays in its day and keeps its length")
check(hr.resized(by: 31, nextDay: false).end == 630 && hr.resized(by: -500, nextDay: false).end == 555, "the end can't pass the start")
check(hr.resized(by: 9999, nextDay: false) == TimeRange(start: 540, end: 0), "the end stops at midnight")
let sleep = TimeRange(start: 1380, end: 300)
check(sleep.resized(by: 60, nextDay: true).end == 360 && sleep.resized(by: -999, nextDay: true).end == 15, "waking time can be dragged")
let halves = table([{ var t = task(.check); t.time = sleep; return t }()])
check(halves.map(\.isTail) == [true, false] && halves.map(\.runsPastMidnight) == [false, true], "both halves of a night are told apart")
check(halves[0].at(TimeRange(start: 1380, end: 360)).end == 360 && halves[1].at(TimeRange(start: 1320, end: 240)).start == 1320, "a dragged block is drawn at its new time")

// The app was renamed, so a backup folder can hold both names.
check([Backup.name("2026-12-25"), "ToDo backup 2026-12-24.json", Backup.name("2026-12-23")].sorted(by: Backup.older).first == Backup.name("2026-12-23")
      && Backup.isOurs("ToDo backup 2026-12-24.json") && Backup.isOurs(Backup.name(today)), "old and new backups sort by date")

// Skips.
var sk = task(.check, ["2026-12-22": 1, "2026-12-20": 1, "2026-12-21": 0])
let one = Stats(today: today)
var gap = sk; gap.entries["2026-12-21"] = nil
check(one.currentStreak(gap) == 1 && one.rate([gap], days: ["2026-12-22", "2026-12-21"]) == one.rate([sk], days: ["2026-12-22", "2026-12-21"]), "an empty day counts the same as an old cross")
check(one.currentStreak(sk) == 1, "a missed day breaks the streak")
sk.skip("2026-12-21")
check(one.currentStreak(sk) == 2 && sk.state("2026-12-21") == .skipped && !one.isDue(sk, on: "2026-12-21"), "a skipped day doesn't")
check(one.rate([sk], days: ["2026-12-22", "2026-12-21", "2026-12-20"]) == 1, "a skipped day isn't counted as missed")
sk.skip(today); check(!ReminderPlan.fires(sk, stats: one).contains(Fire(day: today)) && !ReminderPlan.fires(sk, stats: one).contains(Fire()), "no reminder on a skipped day")
sk.set(1, on: today); check(sk.isDone(today) && !sk.isSkipped(today), "marking a skipped day done ends the skip")
sk.set(nil, on: "2026-12-21"); check(sk.skips == nil && sk.state("2026-12-21") == .blank, "clear ends the skip")

let g1 = TaskGroup(name: "After Fajr"), g2 = TaskGroup(name: "Evening")
func named(_ n: String, _ g: UUID?) -> TaskItem { TaskItem(name: n, created: today).with { $0.groupID = g } }
let a = named("a", nil), b = named("b", g1.id), e = named("e", g1.id), f = named("f", g2.id)
let base = AppData(tasks: [a, b, e, f], groups: [g1, g2])
func names(_ d: AppData, _ g: UUID?) -> String { d.members(g).map(\.name).joined() }
var m = base; m.moveTask(a.id, to: g1.id, before: e.id)
check(names(m, g1.id) == "bae" && names(m, nil) == "", "drop a task into the middle of a group")
m = base; m.moveTask(b.id, after: e.id); check(names(m, g1.id) == "eb", "reorder down")
m = base; m.moveTask(e.id, after: b.id); check(names(m, g1.id) == "be", "drop in the same place changes nothing")
m = base; m.moveTask(f.id, after: e.id); check(names(m, g1.id) == "bef", "move to the end of another group")
m = base; m.moveTask(b.id, to: nil, before: nil); check(names(m, nil) == "ab", "drag out of a group")
m = base; m.moveTask(b.id, after: b.id); check(m == base, "dropping on itself is safe")
m = base; m.moveGroup(g1.id, after: g2.id); check(m.groups.map(\.name) == ["Evening", "After Fajr"], "reorder groups")
m.moveGroup(g1.id, before: g2.id); check(m == base, "and back")
m = base; m.deleteGroup(g1.id); check(m.groups == [g2] && names(m, nil) == "abe", "deleting a group keeps its tasks")
let old = #"{"tasks":[{"created":"2026-12-01","entries":{"2026-12-02":1},"id":"31A3110E-3A20-410D-9E49-4B79855C928B","kind":"check","name":"Old","target":1}]}"#
let migrated = try? JSONDecoder().decode(AppData.self, from: Data(old.utf8))
var km = task(.count, target: 2.5, [today: 2.5]); km.unit = "km"
check(km.isDone(today) && Number.text(2.5).count == 3 && Number.text(6) == "6", "decimal amounts")
check(Number.parse(" 1.5 ") == 1.5 && Number.parse("") == nil && Number.parse("-2") == nil && Number.parse("nan") == nil && Number.parse("abc") == nil, "typed numbers")
var tinted = km; tinted.groupID = g1.id
var colored = AppData(tasks: [tinted], groups: [g1])
check(colored.color(tinted) == .green, "green by default")
colored.groups[0].color = .blue; check(colored.color(tinted) == .blue, "task follows its group's color")
tinted.color = .pink; check(colored.color(tinted) == .pink, "own color wins")
check((try? JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(colored))) == colored, "color and unit are saved")
check(migrated?.tasks.first?.entries.count == 1 && migrated?.groups == [], "version 1 files still load")

// The cat
let catStats = Stats(today: today)
func cat(_ tasks: [TaskItem], _ change: (inout AppData) -> Void = { _ in }) -> AppData { var d = AppData(tasks: tasks); change(&d); return d }
let at9 = task().with { $0.reminder = ReminderTime(hour: 9, minute: 0); $0.time = TimeRange(start: 600, end: 660) }
let at10 = task().with { $0.time = TimeRange(start: 600, end: 660) }
let ticked = task(.check, [today: 1])
func bringsUp(_ d: AppData, _ minute: Int, _ later: [UUID: Int] = [:]) -> [UUID] { CatPlan.due(d, stats: Stats(today: today, paused: d.paused), minute: minute, later: later).map(\.id) }
check(CatPlan.mood(cat([task(), task()]), stats: catStats) == .asleep, "cat sleeps until something is done")
check(CatPlan.mood(cat([task(), ticked]), stats: catStats) == .awake, "cat wakes at the first tick")
check(CatPlan.mood(cat([task(.count, target: 5, [today: 2])]), stats: catStats) == .awake, "a started number wakes the cat")
check(CatPlan.mood(cat([ticked]), stats: catStats) == .finished, "cat is happy when all is done")
check(CatPlan.mood(cat([ticked]) { $0.todos = [Todo(name: "A", created: today, due: today)] }, stats: catStats) == .awake, "an open one-off task counts for the cat")
check(CatPlan.mood(cat([]), stats: catStats) == .awake, "nothing asked, nothing to celebrate")
check(CatPlan.mood(cat([ticked]) { $0.paused[today] = .sick }, stats: Stats(today: today, paused: [today: .sick])) == .asleep, "cat sleeps on a paused day")
check(bringsUp(cat([at9]), 539).isEmpty && bringsUp(cat([at9]), 540) == [at9.id], "due at its reminder")
check(bringsUp(cat([at10]), 599).isEmpty && bringsUp(cat([at10]), 600) == [at10.id], "due at its block without a reminder")
check(bringsUp(cat([at9]), 600).isEmpty, "not brought up an hour later")
check(bringsUp(cat([at9]), 545, [at9.id: 550]).isEmpty && bringsUp(cat([at9]), 700, [at9.id: 550]) == [at9.id], "Later brings it back")
check(bringsUp(cat([at10, at9.with { $0.reminder = ReminderTime(hour: 9, minute: 30) }]), 600) == [at9.id, at10.id], "earliest first")
check(bringsUp(cat([at9.with { $0.set(1, on: today) }]), 540).isEmpty && bringsUp(cat([at9.with { $0.skip(today) }]), 540).isEmpty
    && bringsUp(cat([at9]) { $0.paused[today] = .resting }, 540).isEmpty, "done, skipped and paused stay quiet")
check(bringsUp(cat([]) { $0.todos = [Todo(name: "A", created: today, due: today, reminder: ReminderTime(hour: 9, minute: 0))] }, 540).count == 1, "one-off tasks are brought up too")

do {
    let block = task().with { $0.time = TimeRange(start: 600, end: 660) }, bare = task().with { $0.reminder = ReminderTime(hour: 10, minute: 0) }, night = task().with { $0.time = TimeRange(start: 1380, end: 60) }
    func asks(_ t: TaskItem, _ minute: Int, doing: Bool = true) -> Bool { !CatPlan.due(cat([t]), stats: catStats, minute: minute, doing: doing ? [t.id] : []).isEmpty }
    check(asks(block, 600, doing: false) && !asks(block, 600) && !asks(block, 659) && asks(block, 660) && asks(block, 700), "a task being done comes back at the end of its block")
    check(!asks(bare, 600) && !asks(bare, 1439) && !asks(night, 1439), "or not again that day without an end")
    check(AppSettings().catIsOn, "the cat is on at first")
}
check(CatPlan.tally(cat([task(), ticked]) { $0.todos = [Todo(name: "A", created: today, due: today), Todo(name: "B", created: today, done: today)] }, stats: catStats) == (2, 2), "the cat counts tasks and one-off tasks, done and left")
check(CatPlan.hops(done: 1, left: 3) == 1 && CatPlan.hops(done: 2, left: 1) == 2 && CatPlan.hops(done: 1, left: 1) == 1 && CatPlan.hops(done: 5, left: 0) == 2, "happier near the end of the day")

// The plants
let yesterday = Day.add(-1, to: today)
func garden(_ p: Plant, since: String = today, _ tasks: [TaskItem], _ change: (inout AppData) -> Void = { _ in }) -> AppData {
    cat(tasks) { $0.garden.deploy(p, today: since); change(&$0); GardenPlan.grow(&$0, today: today) }
}
func total(_ d: AppData, _ p: Plant) -> Double { d.garden[p].total }
check(Plant.garden.count == 18 && Plant.exotic.count == 5 && Plant.garden.map(\.days) == Plant.garden.map(\.days).sorted(), "twenty-three plants, small to big")
check(Plant.exotic.map(\.days) == Plant.exotic.map(\.days).sorted() && Plant.allCases.map(\.days).max() == 150, "no plant takes longer than 150 days")
check(GardenPlan.worth(cat([task(), task()]), on: today, today: today) == 0 && GardenPlan.worth(cat([task(), ticked]), on: today, today: today) == 0.5
    && GardenPlan.worth(cat([ticked]), on: today, today: today) == 2, "today grows task by task, and a finished day counts twice")
check(GardenPlan.worth(cat([task(), task(.check, [yesterday: 1])]), on: yesterday, today: today) == 1, "a day with something finished counts once")
check(GardenPlan.worth(cat([ticked]) { $0.todos = [Todo(name: "A", created: today, due: today)] }, on: today, today: today) == 0.5, "an open one-off task keeps a day from being finished")
check(GardenPlan.worth(cat([task(.check, [yesterday: 1])]) { $0.todos = [Todo(name: "A", created: yesterday, due: yesterday, done: today)] }, on: yesterday, today: today) == 1, "a one-off task finished late doesn't finish the day it was due")
check(GardenPlan.worth(cat([ticked]) { $0.paused[today] = .sick }, on: today, today: today) == 1, "something done on a paused day still counts")
check(garden(.mushroom, [ticked]).garden[.mushroom].bloomed == today && garden(.mushroom, [ticked, task()]).garden.part(.mushroom) == 0.5, "the mushroom grows within a day")
check(total(garden(.crocus, since: yesterday, [task(.check, [yesterday: 1, today: 1])]), .crocus) == 4 && total(garden(.crocus, [task(.check, [yesterday: 1, today: 1])]), .crocus) == 2, "only days it was out count")
var pot = garden(.crocus, [ticked, task()])
pot.tasks.append(task()); GardenPlan.grow(&pot, today: today)
check(total(pot, .crocus) == 0.5, "adding a task doesn't shrink a plant")
pot.tasks = [task()]; GardenPlan.grow(&pot, today: today)
check(total(pot, .crocus) == 0, "undoing everything done today takes it back")
pot = garden(.crocus, [ticked, task()])
pot.garden.deploy(.cherry, today: today); GardenPlan.grow(&pot, today: today)
check(total(pot, .crocus) == 0.5 && total(pot, .cherry) == 0, "one day isn't counted for two plants")
pot.tasks = [ticked]; GardenPlan.grow(&pot, today: today)
check(total(pot, .crocus) == 0.5 && total(pot, .cherry) == 1.5, "the rest of the day goes to the plant that is out")
pot.garden.putAway(); GardenPlan.grow(&pot, today: today)
check(total(pot, .crocus) == 0.5 && pot.garden.plant == nil, "a plant that is put away keeps its days")
pot = garden(.rainLily, since: Day.add(-9, to: today), [task(.check, Dictionary(uniqueKeysWithValues: (1...9).map { (Day.add(-$0, to: today), 1.0) }))])
let bloom = pot.garden[.rainLily]
GardenPlan.grow(&pot, today: Day.add(1, to: today))
check(bloom.bloomed == today && pot.garden[.rainLily] == bloom && pot.garden.part(.rainLily) == 1 && pot.garden.count(.rainLily) == 3, "full bloom stays, and never goes beyond")
var older = Garden(); older.plants = ["crocus": Grown(days: [yesterday: 1]), "cherry": Grown(before: 50)]
var newer = Garden(); newer.deploy(.crocus, today: today); newer.plants = ["crocus": Grown(days: [yesterday: 2, today: 2])]
older.keep(newer)
check(older.plant == .crocus && older[.crocus].total == 4 && older[.cherry].total == 50, "restoring a backup never shrinks a plant")
let oldTree = cat([task(.check, ["2026-12-20": 1, "2026-12-19": 1])]) { $0.settings.showTree = true; $0.todos = [Todo(name: "A", created: "2026-12-18", done: "2026-12-18")] }
let moved = try! JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(oldTree))
check(moved.garden.plant == .cherry && moved.garden[.cherry].total == 3 && moved.settings.showTree == nil, "the cherry tree keeps the days it had")
check(try! JSONDecoder().decode(AppData.self, from: JSONEncoder().encode(moved)) == moved, "and only moves over once")
pot = garden(.crocus, since: Day.add(-3, to: today), [task(.check, [Day.add(-3, to: today): 1])])
pot.settings.hideHomePlant = true
pot.tasks = [task(.check, [yesterday: 1, today: 1])]; GardenPlan.grow(&pot, today: today)
check(pot.garden.plant == .crocus && total(pot, .crocus) > 2, "a plant hidden on Home stays out and keeps growing")
pot = garden(.crocus, since: Day.add(-3, to: today), [task(.check, [Day.add(-3, to: today): 1])])
pot.showPlants(false, today: today)
pot.tasks = [task(.check, [yesterday: 1, today: 1])]; GardenPlan.grow(&pot, today: today)
check(pot.plant == nil && pot.garden.plant == .crocus && total(pot, .crocus) == 2, "a plant rests while plants are turned off")
pot.showPlants(true, today: today); GardenPlan.grow(&pot, today: today)
check(pot.plant == .crocus && pot.settings.hidePlants == nil && total(pot, .crocus) == 4, "and goes on from today when they are back")
pot = garden(.mushroom, [ticked])
check(pot.needsNextPlant && !garden(.mushroom, [ticked, task()]).needsNextPlant && !AppData().needsNextPlant, "a plant in full bloom asks for the next one")
var asked = pot; asked.settings.hideHomePlant = true
check(asked.needsNextPlant, "also while it is hidden on Home")
asked = pot; asked.showPlants(false, today: today)
check(!asked.needsNextPlant, "but not while plants are turned off")
asked = pot; asked.garden.plants["mushroom"]?.kept = true
check(!asked.needsNextPlant, "nor once it may stay")
asked.tasks = [task()]; GardenPlan.grow(&asked, today: today)
check(asked.garden[.mushroom].kept == nil, "which is forgotten when the bloom is undone")
asked = pot; for p in Plant.allCases { asked.garden.plants[p.rawValue] = Grown(bloomed: today) }
check(!asked.needsNextPlant, "nor when all of them have bloomed")
check(AppData().settings.hidePlants == nil && AppData().settings.hideHomePlant == nil && AppData().plant == nil, "plants are on at first, with none out")
check(GardenPlan.isNight(1080) && GardenPlan.isNight(359) && !GardenPlan.isNight(360) && !GardenPlan.isNight(1079), "night is from 18:00 to 6:00")

do {
    /// What it says after leaning this many degrees to the right at each of these readings, twenty a second.
    func leans(_ degrees: [Double], g: Double = 1) -> [Double] {
        var t = Tilt()
        return degrees.enumerated().map { let a = $0.element * .pi / 180; return t.add(x: sin(a) * g, y: 0, z: -cos(a) * g, at: 100 + Double($0.offset) * 0.05) }
    }
    func still(_ d: Double, _ n: Int = 40) -> [Double] { Array(repeating: d, count: n) }
    check(leans(still(0) + still(6) + still(-7)).allSatisfy { $0 == 0 }, "a level Mac, or one nearly so, doesn't slide the cat")
    check(abs(leans(still(0) + still(15)).last! - 15) < 0.1 && abs(leans(still(0) + still(-15)).last! + 15) < 0.1, "a tilt does, either way")
    check(leans(still(0) + [30] + still(0)).allSatisfy { $0 == 0 }, "a knock doesn't")
    check(leans(still(12) + still(6)).last! > 0 && leans(still(12) + still(3)).last! == 0, "he slides until it is almost level")
    check(leans(still(0) + still(40), g: 1.6).allSatisfy { $0 == 0 }, "shaking says nothing")
    var front = Tilt(); check((0..<40).allSatisfy { front.add(x: 0, y: 0.5, z: -0.87, at: Double($0) * 0.05) == 0 }, "nor does tilting it to the front or back")
    check(Tilt.pull(20) > Tilt.pull(10) && Tilt.pull(10) > 0 && Tilt.pull(-10) == -Tilt.pull(10), "a steeper slope is faster")
    let on = AppSettings()
    var off = on; off.noSlide = true
    var hidden = on; hidden.showCat = false
    func needed(_ s: AppSettings, _ v: Bool = true, _ a: Bool = false, _ r: Bool = false) -> Bool { Tilt.needed(s, visible: v, asking: a, reduceMotion: r) }
    check(needed(on) && !needed(off) && !needed(hidden), "the sensor is on only with the cat, and not when sliding is off")
    check(!needed(on, false) && !needed(on, true, true) && !needed(on, true, false, true), "nor when he can't be seen, asks something, or motion is reduced")
}

setenv("TODO_DATA_DIR", NSTemporaryDirectory() + "todo-test-\(UUID().uuidString)", 1)
do {
    check(try Storage.load() == nil, "no file loads as nothing")
    var d = AppData(tasks: [c, n, s, w, b, noted, mt], groups: [g1]); d.todos = td.todos; d.paused = pd.paused
    try Storage.save(d)
    check(try Storage.load() == d, "save and load round trip")
    try Storage.keepCopy(before: "reset")
    try Storage.save(AppData())
    let copy = try FileManager.default.contentsOfDirectory(at: Storage.folder, includingPropertiesForKeys: nil).first { $0.lastPathComponent.hasPrefix("data-before-reset-") }
    check(try Storage.load() == AppData() && JSONDecoder().decode(AppData.self, from: Data(contentsOf: copy!)) == d, "a reset keeps a copy of everything")
    try Storage.save(d)
    let bf = Storage.folder.appendingPathComponent("backups")
    try FileManager.default.createDirectory(at: bf, withIntermediateDirectories: true)
    try Data("mine".utf8).write(to: bf.appendingPathComponent("aaa my notes.json"))
    for n in 0..<33 { try Backup.write(d, to: bf, day: Day.add(n, to: "2026-11-01")) }
    let kept = try FileManager.default.contentsOfDirectory(atPath: bf.path).sorted()
    check(kept.count == 31 && kept.contains("aaa my notes.json") && kept.contains(Backup.name("2026-12-03")) && !kept.contains(Backup.name("2026-11-03")), "backups: newest 30 kept, other files untouched")
    try Backup.write(AppData(), to: bf, day: "2026-12-03")
    check(try JSONDecoder().decode(AppData.self, from: Data(contentsOf: bf.appendingPathComponent(Backup.name("2026-12-03")))) == d, "an empty list never replaces a backup, and a backup restores")
    try Data("broken".utf8).write(to: Storage.file)
    check((try? Storage.load()) == nil, "broken file is an error")
    let aside = try Storage.setAsideUnreadable()
    check(try String(contentsOf: aside, encoding: .utf8) == "broken", "broken file is kept")
    try FileManager.default.removeItem(at: Storage.folder)
} catch { check(false, "storage: \(error)") }

print(failures == 0 ? "All passed" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
