# X++ Localization & Date/Time — Code Review Checklist

Use this checklist for label usage, string composition, and date/time/timezone handling.

---

## Labels

### Rules to Enforce

- **All user-facing strings must be label references** (`@ABC123` or `@ModelName:LabelId`) — flag hardcoded English literals in `info()`, `warning()`, `error()`, `checkFailed()`, dialog fields, form/menu item metadata, and attributes that take labels.
- **Never build sentences by concatenating labels or label fragments** — word order differs across languages. Put placeholders in the label and fill them with `strFmt("@ABC123", value1, value2)`. Flag `label1 + value + label2` composition.
- One label = one complete message. Flag labels that are sentence fragments designed to be glued together.
- Label comments (the label file's description column) should explain context and placeholders for translators — recommend for new labels.
- Exception: log/trace strings not shown to users may be literals — don't flag telemetry-only text.

---

## Dates and Time

### Rules to Enforce

- **Business-logic "today" is `systemDateGet()`** (the session date, which respects the user's session date setting) — flag `today()` (machine date) in business logic; `today()` is acceptable only for purely technical timestamps.
- Point-in-time values are `utcdatetime` obtained via `DateTimeUtil::utcNow()` — flag storing a local wall-clock datetime.
- Date literals: use `mkDate(d, m, y)` — flag `str2Date("...")` with hardcoded strings (format-dependent).
- Null-date checks compare against `dateNull()` / the documented null equivalents (see `language-fundamentals.md`) — not against string conversions.

---

## Time Zones

### Rules to Enforce

- **Store UTC, convert at the edge.** Display conversion: `DateTimeUtil::applyTimeZoneOffsetFromUtc(utcValue, DateTimeUtil::getUserPreferredTimeZone())`; parsing user input back: the corresponding `applyTimeZoneOffsetFromUserPreferredTimeZone`-style conversion. Flag manual offset arithmetic (`addHours(utc, 5)` style) — it breaks on DST.
- Flag mixing `date`+`timeOfDay` pairs with `utcdatetime` without an explicit, commented conversion — the pair is timezone-naive.
- Batch jobs run in server context — flag batch code that assumes the submitting user's timezone without explicitly fetching a timezone to convert with.

---

## Formatting and Parsing

### Rules to Enforce

- For display, let user/regional settings drive formatting: `date2Str` / `datetime2Str` / `num2Str` with `-1` for the format/separator parameters — flag hardcoded date sequence or separator arguments in UI-bound strings.
- For machine-readable output (integration files, keys, logs meant for parsing), the opposite applies: use fixed, culture-invariant formats (ISO 8601 for dates) — flag `-1`/user-settings formatting in integration payloads.
- Use `strFmt` with `%1`, `%2` placeholders for composing display text — flag positional string concatenation of values into text.
- Currency conversion goes through the exchange-rate framework (e.g., `CurrencyExchangeHelper`) — flag manual rate multiplication pulled from raw tables.

---

## Key Rules Summary

1. Labels for everything user-facing; placeholders over concatenation.
2. `systemDateGet()` for business dates; `DateTimeUtil::utcNow()` for timestamps.
3. Store UTC; convert with `DateTimeUtil` timezone APIs, never manual offsets.
4. User-settings formatting for UI; culture-invariant formatting for integrations — never the other way round.
