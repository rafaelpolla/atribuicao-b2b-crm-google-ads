**[Português](../decisoes-tecnicas.md)** · **English**

# Technical decisions

Each rule below solves a concrete problem at one point of the loop.

## Website → CRM: preserving first touch

| Decision | Why |
|---|---|
| Broad-domain first-party cookies, 30 days | v1 read `sessionStorage`/`localStorage` page by page and lost the source across pages, sessions or subdomains. |
| Store only after consent | LGPD (Brazil's data protection law). Without consent, values stay in memory and serve only the conversion page. |
| GCLID sets the source to Google Ads | The GCLID proves an ad click; it overrides incomplete UTMs. |
| No UTM + Google referrer = organic | Fixes the old error that counted all Google traffic as paid media. |
| Decorate links and the copied URL | B2B prospects move between domains and share links internally. |
| Protected sources in the HTML | Forms with a fixed source (e.g. partner referral) must not be overwritten by the script. |
| Beacon API fallback | The CRM submission is a cross-origin POST with no readable response; the copy ensures no lead is lost. |

## B2B cycle × Google's window

| Decision | Why |
|---|---|
| 85-day window, up to D-1 | Google accepts conversions up to 90 days after the click; 5 days of headroom absorb sync delays. |
| Conversion within 89 days of the lead | If the GCLID has expired, the row would be rejected. |
| Fixed 23:59:59 -03:00 time | The CRM only has the date. Pinning the end of the day keeps the conversion after any same-day click. |
| Annual value (recurring × 12) on the sale only | Value-based bidding needs comparable values across contracts; the qualified lead carries no value. |
| Qualified lead counts once; sale counts every time | A lead becomes at most one opportunity; an account may close more than one contract. |

## Quality and match rate

| Decision | Why |
|---|---|
| No source filter on conversions | The "source = Google Ads" filter was a disguised GCLID filter: people who clicked but lost the parameter were left out. Google only attributes when it finds a click, so organic leads create no false positives. |
| GCLID cleanup | Drops blanks, `null`, `undefined`, test values and short strings that break the import. |
| Regex-validated email, E.164 phone | Standard required for matching with Google accounts. |
| Gmail without dots before the @ (lists) | Google ignores those dots; normalizing raises the match rate. |
| One row per opportunity | Opportunities with several leads: prefer the lead with a GCLID and, among those, the oldest (first touch). |
| Only rows with at least one identifier | Avoids rows Google would reject. |

## Sales → media: audiences from loss reasons

| Decision | Why |
|---|---|
| Reason classification table (exclusion / reactivation / neutral) | Translates sales language into media use, editable without touching the views. |
| Per-person priority: customer > active > most recent reason | Never exclude someone still in negotiation; the final class reflects the latest outcome. |
| Unmapped reason = neutral | Fail-safe: a new reason never excludes anyone by mistake. |
| Blank reason = exclusion | Business decision; encourages sales to fill in the field. |
| 90-day exclusion membership | Data Manager only adds people; expiry makes the list refresh itself. |
| Two independent view chains | The existing lists (customers, qualified) stay stable while the reason-based classification evolves. |
