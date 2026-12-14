# ClockCalendar Widget Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans. Executed natively, approved 2026-12-14.

**Goal:** Click on the clock opens the calendar in Combined mode, and the Clock module gets an Itsycal-style date badge widget.

**Architecture:** A new `ClockCalendarWidget` in Kit owns formatting, drawing and its settings. `Module` gets an overridable flag that `CombinedView` uses to route clicks, so CombinedView has no Clock-specific code.

**Tech Stack:** Swift, AppKit, XCTest (no new dependencies)

**Spec:** docs/superpowers/specs/2026-12-14-clock-calendar-design.md

## Global Constraints
- macOS 11 deployment target. Stack widget unchanged.
- Defaults: outlined badge, weekday and month on, text `HH:mm`.

## Review Focus
- Region ordering (en_US, en_GB, da_DK): weekday/month/day order follows the region.
- ISO 8601 system calendar: the weekday must still appear.
- Empty or whitespace-only text format: badge only, no trailing gap.
- Badge off and text empty: a visible placeholder, never a zero-width item.
- Time zone changed while running: the text follows the new zone.

### Task 1: ClockCalendarWidget
**Files:** create `Kit/Widgets/ClockCalendar.swift`; modify `Kit/module/widget.swift`, `Modules/Clock/config.plist`, `Modules/Clock/main.swift`, `Stats.xcodeproj/project.pbxproj`, `en.lproj/Localizable.strings`; test `Tests/Kit.swift`.

**Produces:** `widget_t.clockCalendar`; `ClockCalendarWidget.setValue(_ date: Date)`;
`ClockCalendarWidget.badgeFormat(weekday: Bool, month: Bool, locale: Locale) -> String`;
`ClockCalendarWidget.gregorian(_ locale: Locale) -> Locale`

- [ ] Failing tests for badge format (region order, switches, ISO calendar) and rendered width (empty text adds nothing, both off gives a placeholder)
- [ ] Implement, wire up, tests pass

### Task 2: Click routing
**Files:** modify `Kit/module/module.swift`, `Modules/Clock/main.swift`, `Modules/Clock/popup.swift`, `Stats/Views/CombinedView.swift`.

**Produces:** `open var Module.opensOwnPopupInCombinedView: Bool` (false); Clock overrides it from `Clock_combinedClick`, default true.

- [ ] Plain click: own popup if the flag is set or Combined details is off, otherwise the shared popup. Alternate click: the opposite.
- [ ] Switch in the Clock popup settings
- [ ] Verify in the running app
