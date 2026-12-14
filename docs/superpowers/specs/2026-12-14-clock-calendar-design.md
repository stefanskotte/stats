# Clock: calendar on click and ClockCalendar widget

Status: approved 2026-12-14. Size: small change.

## Why
Replace Itsycal, currently run as a separate app, with the Clock module of Stats.

## Goals
1. **Calendar on click.** With Combined modules on, a click on the Clock part of
   the menu bar item opens the Clock popup (which holds the calendar). Clicks on
   other modules keep opening what they open today. The alternate click
   (Option by default) opens the other of the two popups.
   Controlled by a switch in the Clock popup settings, on by default.
2. **ClockCalendar widget.** A new Clock widget that draws a date badge and optional text:
   - badge style: outlined, solid or off
   - badge content: day number, with weekday and month as separate switches,
     ordered for the user's region
   - text beside the badge: any date format; empty means badge only
   - defaults: outlined, weekday and month on, text `HH:mm`

## Non-goals
Calendar events, restyling the calendar, generic calendar icons, meeting
indicator, hourly beep.

## Constraints
- Existing clocks and the Stack ("sensors") widget, which the Sensors module
  shares, do not change.
- Keep the diff small so upstream releases can be merged.
- Local build only; automatic updates must be off in it, because an official
  update would overwrite it.

## Approaches
- **New widget type (chosen):** isolated from existing widgets.
- Badge inside the Stack widget: no extra widget, but affects Sensors.
- Custom format only: no code, but no badge.

## Left to the builder
Drawing details, file layout, setting key names. The widget uses local time, and
the same time source as the clocks (including NTP sync).
