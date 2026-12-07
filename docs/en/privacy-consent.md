**[Português](../lgpd-consentimento.md)** · **English**

# Privacy (LGPD) and consent

## Consent
- **Consent Mode v2** with a `denied` default declared in the `<head>`, before GTM ([snippet](../../site/consent-mode-default.html)).
- The banner updates the state (accept/reject) and GTM respects it before firing media tags.
- In the capture script, UTM/GCLID cookies are **only written after consent**. Without consent, values stay in memory and serve only the current page's form. If consent comes later, the banner calls `window.onAttributionConsent()` and the values are persisted.

## Data minimization
- Only data from people who filled in the form goes to Google, and only the fields needed for matching: email, phone and name.
- Audience lists use only email, phone and country.
- A consent flag is stored on the lead in the CRM.

## Hashing and transport
- Email and phone leave BigQuery normalized and **unhashed**; Google Ads Data Manager applies SHA-256 before sending.
- On the website, user data goes to the `dataLayer` as normalized text and GTM/Google hashes it in the enhanced conversion tag.
- Data Manager reads BigQuery through service accounts with read-only access limited to the views and tables in the chain.

## List retention
- Membership duration sets how long each person stays on a list (90 days for exclusion, 540 for the others). Whoever no longer meets the rule leaves the view and expires.
