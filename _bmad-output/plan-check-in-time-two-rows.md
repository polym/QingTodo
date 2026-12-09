---
title: 'Check-in time sheet: two expandable rows'
type: feature
ticket: ''
created: '2026-12-02'
status: built
baseline_revision: 'fce5d6575af6ef97d347b16a51180a6cb3490a63'
route: full
route_source: auto
risk: medium
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context:
  - '{project-root}/_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-goals-2026-11-18/EXPERIENCE.md'
  - '{project-root}/docs/spec-goal-progress.md'
  - '{project-root}/_bmad-output/planning-artifacts/ux-designs/ux-QingTodo-goals-2026-11-18/.working/check-in-time-v3.html'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Moving a check-in's time is awkward: the entry is a hidden swipe beside 删除, the full-height sheet stacks a month calendar far from the time wheel, both pickers share one range-clamped `Date` so the time silently jumps, the wheel sits inside a ScrollView that fights the sheet's drag, "现在 …" reads as the current time, and the moved row is lost off-screen.

**Approach:** Option B from the prototype (user's pick): tapping a movable log row (swipe kept) opens a short sheet with a 「日期」 row and a 「时间」 row; tapping a row expands its system picker below it, one at a time. Day and time are separate state combined on save, with an explicit "晚于现在" warning instead of clamping. After saving, the list scrolls to the row and briefly highlights it. Success signal: in the app, "昨天 21:10 → 今天 08:00" works without a full-height sheet and the time never changes by itself.

## Boundaries & Constraints

**Always:** Follow EXPERIENCE.md rows 打卡记录 / 改时间面板 and spec-goal-progress.md Implementation Decisions (2026-12-01 versions). Keep `TaskStore.moveCheckIn`, `CheckInRules.timeRange`, `canMoveTime`, undo toast text and no-celebration behaviour unchanged. Keep existing identifiers `checkInLogRow`, `checkInTimeSheet`, `checkInTimePicker`, `saveCheckInTime`, `moveCheckInTime`. Paper palette and `goalAction` button styling as in `CheckInSheet`.

**Never:** No quick time slots, day chips or inline row editing (options A, C, D). No change to amount editing, focus-measured goals' rules, the calendar tab, or data model. No ScrollView around the pickers except at accessibility text sizes.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Same-day earlier | today 14:32 record, wheel → 09:10 | button 「改到 今天 09:10」, save moves it, toast | No error expected |
| Older day | day 11月25日, time 22:00 | button 「改到 11月25日 22:00」 (no weekday); 「日期」 row value 「11月25日 周三」 | — |
| Cross-day | 昨天 21:10 → day 今天, time 08:00 | 「改到 今天 08:00」; row moves to 今天 group, scrolled to and highlighted | No error expected |
| Later than now | day 今天, time later than now | value stays as picked; warning 「晚于现在（HH:mm），请选更早的时间」; save disabled | no write |
| Completed goal | composed time after `completedAt` | warning 「晚于完成时间（M月d日 HH:mm），请选更早的时间」; save disabled | no write |
| No change | save or close with original minute | sheet closes, nothing written, no toast | — |
| Focus-measured goal | row tap | nothing happens; no time pill; swipe shows only 删除 | — |
| Day label | 今天/昨天/前天 vs older | 「今天」「昨天」「前天」, else 「11月25日 周三」 | — |
| DST gap | spring-forward day, wheel on a time that does not exist | `moveDate` returns the next valid time from `Calendar.date(bySettingHour:minute:second:of:)` | no crash |

</frozen-after-approval>

## Code Map

- `QingCore/Sources/QingCore/CheckInRules.swift` -- `timeRange(completedAt:now:)` (L170) and `canMoveTime` (L162); add pure helpers here.
- `QingCore/Tests/QingCoreTests/CheckInRulesTests.swift` -- existing `timeRange` tests with an `at(day, h, m)` helper; follow its style.
- `App/Sources/Goals/GoalDetailView.swift` -- `GoalDetailView` List (L22–95: log `ForEach` with `swipeActions`, `movingCheckIn` state, `.sheet(item:)` L140); `CheckInLogRow` (L718); `CheckInTimeSheet` (L743–815, to rewrite); `CheckInSheet` (L821) is the look to match.
- `App/Sources/Tasks/TaskComponents.swift` -- `CompletionFeedback.move` (L135): make it return whether the move happened (`@discardableResult Bool`).
- `App/Sources/Calendar/CalendarEntry.swift` -- `CalendarFormat.dayLabel`, `time`, `dateTime`; reuse for labels.
- `App/Sources/Calendar/EntrySheet.swift` -- fitted-height pattern: `onGeometryChange` → `.presentationDetents([.height(h), .large], selection:)`; reuse.
- `App/Sources/Tasks/SubtaskViews.swift` L48–96 -- existing `ScrollViewReader` + `scrollTo` usage in a List.
- `App/UITests/GoalsUITests.swift` -- `testSwipingALogRowMovesItsTimeAndUndoPutsItBack` (L256) drives the old sheet.

## Tasks & Acceptance

**Execution:**
- [x] `QingCore/Sources/QingCore/CheckInRules.swift` -- add `moveDate(day:time:calendar:)` via `calendar.date(bySettingHour:minute:second: 0, of: day)` using `time`'s hour/minute; `dayWord(_:now:calendar:) -> String?` (今天/昨天/前天 or nil); `moveProblem(_:completedAt:now:calendar:) -> String?` (nil when in `timeRange`, else the two warning texts, formatted with a `DateFormatter` on `calendar`/`calendar.timeZone` like `LeaveHint.dayLabel`) -- pure rules, unit-testable.
- [x] `QingCore/Tests/QingCoreTests/CheckInRulesTests.swift` -- cover the matrix's day-label, later-than-now, after-completion, midnight-boundary and DST-gap cases with a fixed-time-zone calendar.
- [x] `App/Sources/Goals/GoalDetailView.swift` -- (1) movable rows become a `Button` with `.buttonStyle(.plain)` and `.contentShape(Rectangle())`, keeping `swipeActions`; `checkInLogRow` and the combined label move onto the Button, the clock icon is `accessibilityHidden`, so the label stays 「+N, a → b, HH:mm」; time shown as a clock-icon pill; non-movable rows unchanged; (2) rewrite `CheckInTimeSheet` per Design Notes; (3) add a `ScrollViewReader` outside the List (`.followsSubtaskAdds()` keeps its own); after a successful move wait ~50 ms (as `SubtaskViews.swift` L90–93), `withAnimation { proxy.scrollTo(record.id) }`, and highlight that row via a conditional `listRowBackground(accentSoft)` for ~1 s.
- [x] `App/Sources/Tasks/TaskComponents.swift` -- `move` returns `Bool`.
- [x] `App/UITests/GoalsUITests.swift` -- update the move test to tap the row, tap `checkInTimeRow`, adjust the hour wheel (keep the `hour == 0` skip); add a swipe-entry test (sheet opens, cancel) and a later-than-now test (wheel to hour+1, `checkInTimeProblem` shows text beginning 「晚于现在」, `saveCheckInTime` not enabled; skip at hour 23).

**Acceptance Criteria:**
- Given a counter goal's log, when the user taps a movable row, then the time sheet opens at a short fitted height showing the caption 「+N 单位 · 原来 M月d日 周X HH:mm」 and both rows collapsed.
- Given the sheet, when the user taps 「日期」, then the graphical calendar expands under it and the sheet grows to full height; tapping 「时间」 collapses the calendar and expands the wheel at a fitted height.
- Given VoiceOver, when focusing a row in the sheet, then it reads e.g. 「日期，昨天」 as a button with 「已展开」/「已收起」, and the disabled save button's hint reads the warning.
- Given a row is expanded, when the user taps the same row, then it collapses; the expanded row's value pill uses `accentSoft` fill and `brand` text.
- Given the user drags the wheel, then the sheet does not scroll or dismiss.

## Design Notes

Sheet state: `day: Date` (start of day), `time: Date`, `expanded: Field?` (`.date`, `.time`), tapping the expanded row sets it back to nil. Calendar `DatePicker(selection: $day, in: ...range.upperBound, displayedComponents: .date)`; wheel `DatePicker(selection: $time, displayedComponents: .hourAndMinute)` with no range. `let chosen = CheckInRules.moveDate(day: day, time: time)`; `problem = CheckInRules.moveProblem(chosen, completedAt:, now: .now)`. Row values: `dayWord ?? CalendarFormat.dayLabel`, `CalendarFormat.time`. Detent follows `expanded`, never the other way round: while `expanded == .date` offer only `[.large]`; otherwise offer `[.height(measured)]` and update `measured` from `onGeometryChange` on the inner `VStack` (not the NavigationStack). Unlike `EntrySheet`, do not reset the detent from the geometry callback while the calendar is open. Dragging the sheet down while the calendar is open collapses it (`onChange(of: detent)`). 「取消」 stays a toolbar `cancellationAction` like `CheckInSheet`. Button title: `dayWord ?? CalendarFormat.shortDate` + `CalendarFormat.time`. Row accessibility: `accessibilityLabel("日期")`, `accessibilityValue("昨天，已展开")`. Problem text carries identifier `checkInTimeProblem`; the save button gets `accessibilityHint(problem)` when disabled. The undo announcement keeps today's behaviour (reads the toast text); not changed here. Body is a plain `VStack`; wrap in `ScrollView` only when `dynamicTypeSize.isAccessibilitySize`; save button stays in `safeAreaInset(edge: .bottom)`.

## Verification

**Commands:**
- `cd QingCore && swift test` -- expected: all tests pass, including the new `CheckInRules` cases.
- `./scripts/test.sh` -- expected: "All checks passed" (app unit + UI tests on the default simulator, or build-for-testing when no runtime).

**Manual checks (if no CLI):**
- Screenshot the sheet collapsed, with date expanded, and with time expanded on the simulator; compare with option B in check-in-time-v3.html.
