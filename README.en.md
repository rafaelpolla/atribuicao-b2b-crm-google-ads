**🇧🇷 [Português](README.md)** · **🇺🇸 English**

# End-to-end B2B attribution: from web form to Google Ads bidding

> MarTech/RevOps case study. The company is referred to as **Empresa Exemplo** (a fictitious name). Every piece of code, field name, table, domain and ID in this repository is illustrative; no real data is published.
>
> Portuguese is the primary language of this repository: code comments and SQL are in Portuguese, and this page and [`docs/en/`](docs/en/) are the English version.

An architecture that connects **website → CRM (Salesforce) → data warehouse (BigQuery) → Google Ads**, so paid media learns from what happens in the sales pipeline, not just from form submissions.

**Stack:** JavaScript (website/CMS), Google Tag Manager, Consent Mode v2, Salesforce Web-to-Lead, PostgreSQL + Airflow, BigQuery (SQL), Google Ads Data Manager, Customer Match, enhanced conversions for leads.

---

## Contents
- [Problem](#problem)
- [Solution](#solution)
- [Architecture](#architecture)
- [Components](#components)
- [Results](#results)
- [Technical decisions](#technical-decisions)
- [Next steps](#next-steps)
- [Repository structure](#repository-structure)

---

## Problem

In a long B2B sales cycle, a submitted form is only the beginning. Before the project:

- **Google Ads optimized for form submissions.** The only signal was the GA4 lead event with user data (enhanced conversions). Bidding chased volume, not qualified leads.
- **There was no automated link between CRM and media.** Customer Match lists were exported manually from the CRM (about 1 hour each time, with no set frequency), uncleaned and low quality.
- **Lead source was lost.** UTMs and GCLID were read page by page and did not survive navigation across pages, sessions and subdomains. Organic Google traffic was counted as paid media.

Without knowing which clicks became opportunities and sales, investment could not be optimized for quality.

## Solution

Close the **website → CRM → data → media** loop with daily, automated feedback:

1. **Website capture:** a global attribution engine stores UTMs and GCLID in first-party cookies (only with consent) and fills the Web-to-Lead form's hidden fields.
2. **CRM as the source of truth:** first-touch source reaches Salesforce standardized.
3. **BigQuery modeling:** views clean, validate and normalize data for offline conversions and audience lists.
4. **Google Ads activation:** Data Manager imports the views daily through the native connection, with no transformation in transit.

## Architecture

![Architecture: website, CRM, data and Google Ads in a daily feedback loop](docs/img/arquitetura.en.png)

<details>
<summary>Mermaid version (text)</summary>

```mermaid
flowchart LR
    subgraph SITE["Website (CMS)"]
        A[Ad / link with UTM + GCLID] --> B[Attribution engine<br/>first-party cookies, 30 days]
        CMP[Consent banner<br/>Consent Mode v2] -. allows storage .-> B
        B --> C[Web-to-Lead form<br/>hidden fields]
        C -- Beacon API --> FB[(Fallback webhook<br/>spreadsheet)]
        C -- dataLayer user_data --> GTM[Google Tag Manager]
    end

    GTM -- enhanced conversion<br/>form submission --> GADS
    C --> SF[(Salesforce<br/>Leads and Opportunities)]

    subgraph DADOS["Data layer"]
        SF --> PG[(PostgreSQL)] --> AF[Airflow<br/>~30 min] --> BQ[(BigQuery<br/>lead and opportunity marts)]
        BQ --> V1[Offline conversion views<br/>qualified lead / sale with value]
        BQ --> V2[Customer Match views<br/>exclusion / reactivation / customers / qualified]
    end

    V1 -- Data Manager<br/>daily --> GADS[Google Ads<br/>bidding and audiences]
    V2 -- Data Manager<br/>daily, SHA-256 hash --> GADS
```

</details>

Layer details in [`docs/en/architecture.md`](docs/en/architecture.md).

## Components

| Layer | What it does | Where |
|---|---|---|
| Website capture | Reads UTMs/GCLID, persists with consent, decorates cross-domain links, fills hidden fields, pushes `user_data` to the dataLayer | [`site/captura-atribuicao.js`](site/captura-atribuicao.js) |
| Consent | Default "denied" state before GTM, updated by the banner | [`site/consent-mode-default.html`](site/consent-mode-default.html) |
| Form | Web-to-Lead with hidden fields, honeypot and fallback submission | [`site/formulario-exemplo.html`](site/formulario-exemplo.html) |
| Fallback | Webhook (Apps Script) that saves a copy of the lead if the CRM fails | [`site/fallback-webhook.gs`](site/fallback-webhook.gs) |
| GTM | First touch, conversion linker, Google Ads conversions with user data, GA4 lead and exceptions (staging, internal traffic, events) | [`gtm/`](gtm/) |
| Offline conversions | Qualified lead and sale (with annual value) to Google Ads | [`sql/conversoes-offline/`](sql/conversoes-offline/) |
| Customer Match | 4 synced lists: exclusion, reactivation, customers, qualified | [`sql/customer-match/`](sql/customer-match/) |
| Privacy (LGPD) | Consent, data minimization and hashing | [`docs/en/privacy-consent.md`](docs/en/privacy-consent.md) |

### Offline conversions

| | Qualified lead | Sale |
|---|---|---|
| CRM event | Lead converted into an opportunity | Opportunity won |
| Key | Lead ID | Opportunity ID |
| Value | None (counted once) | Recurring revenue × 12 (every conversion) |
| Identifiers | GCLID + email + phone (E.164) + name | Same |

### Customer Match lists

| List | Who goes in | Use | Membership duration |
|---|---|---|---|
| Exclusion | Disqualified and lost for a definitive reason (poor fit, no interest, invalid contact) | Excluded from all campaigns | 90 days |
| Reactivation | Lost for a temporary reason (timing, budget, price, competitor) | Observation, base for a future campaign | 540 days |
| Customers | Contacts from won opportunities | Exclusion | 540 days |
| Qualified leads | Every lead that became an opportunity | Observation | 540 days |

## Results

Base: Google Ads leads in the CRM. Technical tracking and operations metrics only.

**Tracking quality (main result)**

| Metric | Before | After |
|---|---|---|
| Google Ads leads with GCLID | 0% | 94% in 2026 (99% in the latest month measured) |
| Google Ads leads with UTM filled | 82% | 99.6% |
| Lead source | Manual, organic counted as paid | Standardized and automatic |

**Operations:** manual export (~1 h each time, no set frequency) → daily, automated sync of 2 offline conversions and 4 lists, with normalized and validated data.

**Funnel:** while tracking was being refined, with no change in budget or campaigns, the lead → opportunity rate **almost doubled** and the share of disqualified leads dropped: less volume, more quality.

> An observed improvement, not attributed to offline conversions, which came later and are still in their learning period.

**Media measured by the pipeline, not by platform CPA:** with a reliable source in the CRM, campaigns and keywords are evaluated by the opportunities and revenue they generate, with separate benchmarks for brand (existing demand) and prospecting (new demand).

## Technical decisions

Summary; full rationale in [`docs/en/technical-decisions.md`](docs/en/technical-decisions.md).

- **Broad-domain first-party cookies (30 days)** instead of `sessionStorage`: first touch survives pages, sessions and subdomains.
- **GCLID takes priority:** with a GCLID, the source is Google Ads; with no UTM and a Google referrer, it is organic.
- **85-day window** (headroom below Google's 90-day limit) and conversion within 89 days of the lead.
- **Fixed 23:59:59 time (Brasília):** the CRM only stores the date, so the conversion always lands after the click.
- **No source filter on conversions:** every valid lead with email/phone is sent; Google only attributes when it finds a click. The old filter dropped leads that had lost their GCLID.
- **One row per opportunity:** prefers the lead with a GCLID and, among those, the oldest.
- **Per-person rule for lists:** customer > active > most recent reason. Never excludes someone sales is still working.
- **90-day exclusion membership:** Data Manager only adds people; whoever leaves the view expires on their own.
- **Transform in BigQuery, native transport:** views deliver ready-made rows; Data Manager only imports and hashes.

## Next steps

- [ ] Measure the effect of offline conversions on bidding after the learning period and evaluate value-based bidding.
- [ ] Reduce attribution loss when prospects convert on another browser or device.
- [ ] Standardize UTM naming with campaign name or ID.
- [ ] Measure brand demand incrementality.

## Repository structure

```
.
├── README.md                     # Portuguese (primary)
├── README.en.md                  # English
├── docs/
│   ├── arquitetura.md, decisoes-tecnicas.md, lgpd-consentimento.md, operacao.md
│   ├── en/                       # English version of the docs
│   └── img/                      # architecture diagram (PT and EN)
├── site/                         # capture script, Consent Mode, form, fallback
├── gtm/                          # partial, anonymized container export + map
└── sql/
    ├── conversoes-offline/       # offline conversion views
    └── customer-match/           # audience lists and checks
```

## Role and team

I led and designed the end-to-end solution. Supported by a web designer (implementing the scripts on the sites) and a data analyst (Salesforce → BigQuery connection and marts).

## License

Portfolio material, published for reading. All rights reserved; see [`LICENSE`](LICENSE).
