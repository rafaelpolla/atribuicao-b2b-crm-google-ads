**[Português](../arquitetura.md)** · **English**

# Architecture

Layer-by-layer view of the **website → CRM → BigQuery → Google Ads** flow. Table, field and domain names are illustrative.

## 1. Website (CMS)

- **Global attribution engine** ([`site/captura-atribuicao.js`](../../site/captura-atribuicao.js)), loaded in the footer of every page.
  - Reads `utm_*` and `gclid` from the URL. With consent, stores them in broad-domain first-party cookies (30 days); without consent, keeps them in memory on the page only.
  - Source rules: GCLID → `google_ads / cpc`; no UTM and a Google referrer → `google / organic`.
  - Decorates links between the company's domains and rewrites the copied URL (Ctrl+C) with the parameters.
  - Fills the form's hidden fields and preserves sources set in the HTML (e.g. partner referral).
  - On submit, pushes `user_data` (email, E.164 phone, name) to the `dataLayer` for enhanced conversions.
- **Google Tag Manager** ([`gtm/`](../../gtm/)): stores first touch (`ft_utm_*`), keeps the GCLID across domains (conversion linker) and, on the `lead_form_submit` event, fires the Google Ads conversion with user data and the GA4 `generate_lead`. Blocks staging, internal traffic and event sign-ups.
- **Consent Mode v2** with a `denied` default in the `<head>`, before GTM ([`site/consent-mode-default.html`](../../site/consent-mode-default.html)).
- **Web-to-Lead form** embedded in the CMS, with honeypot, reCAPTCHA, double-submit lock and masks for company ID and phone ([`site/formulario-exemplo.html`](../../site/formulario-exemplo.html)).
- **Fallback:** before the POST to the CRM, a copy of the fields is sent via Beacon API to a webhook (Apps Script → spreadsheet) ([`site/fallback-webhook.gs`](../../site/fallback-webhook.gs)). No lead is lost if the CRM fails.
- **Script governance:** versioned in Git with CI/CD that publishes the `.js` files to a bucket, with staging and production environments. The CMS only holds a loader that detects the environment.
- **Enrichment:** a public company-registry lookup (CNPJ) fills in the lead's state.

## 2. CRM (Salesforce)

Lead fields (generic names): UTM Source, UTM Medium, UTM Campaign, UTM Term, UTM Content, GCLID, Conversion URL, Lead Source (standardized picklist), Entry Type, State, consent flag.

## 3. Data layer

```
Salesforce → PostgreSQL → Airflow (~30 min) → BigQuery
```

- `mart_leads` and `mart_oportunidades`, with an `is_valid_lead` flag.
- **Offline conversions:** [`sql/conversoes-offline/`](../../sql/conversoes-offline/).
- **Customer Match:** [`sql/customer-match/`](../../sql/customer-match/).

```mermaid
flowchart TD
    ML[(mart_leads)] --> CQ[conv_lead_qualificado]
    ML --> CV[conv_venda]
    MO[(mart_oportunidades)] --> CV

    ML --> BASE[aud_contatos_base]
    MO --> BASE
    BASE --> CLI[aud_lista_clientes]
    BASE --> LQ[aud_lista_leads_qualificados]

    DIM[(ref_classificacao_motivos)] --> MP[aud_classe_por_pessoa]
    ML --> MP
    MO --> MP
    MP --> EXC[aud_lista_exclusao]
    MP --> REA[aud_lista_reativacao]
```

## 4. Activation (Google Ads)

- **Google Ads Data Manager**, native BigQuery connection, daily overnight import.
- Views deliver ready-made rows; Data Manager does no joins or transformations, it only imports and applies SHA-256 hashing to email and phone.
- Each conversion carries the GCLID **and** user data (enhanced conversions for leads), so leads that lost their GCLID can still be attributed.

## Frequencies

| Step | Frequency |
|---|---|
| Website capture | Real time |
| Salesforce → BigQuery | ~30 min |
| BigQuery → Google Ads (conversions and lists) | Daily |
| Review of unclassified reasons | Monthly |
