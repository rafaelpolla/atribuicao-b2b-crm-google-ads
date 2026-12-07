**[Português](README.md)** · **English**

# Google Tag Manager: capture, user data and conversion

A **partial, anonymized** export of the web container: only the tags, triggers and variables involved in attribution and Google Ads conversions. Tags for other media and analytics platforms were left out. Account, container, GA4 and conversion IDs were replaced with placeholders (`GTM-XXXXXXX`, `G-XXXXXXXXXX`, `000000000`), and domains with `example.com`.

File: [`gtm-captura.json`](gtm-captura.json) (import via **Admin → Import container → Merge**). Tag and variable names are in Portuguese, the repository's primary language.

## How GTM fits into the flow

```mermaid
flowchart LR
    CMP[Cookie banner<br/>Accept click] --> EV1[Event<br/>consent_granted]
    URL[URL with UTMs] --> FT[Tag: First Touch UTMs<br/>ft_utm_* cookies]
    EV1 --> FT
    FORM[Form submitted] --> DL[dataLayer<br/>lead_form_submit + user_data]
    DL --> UPD[UPD variable<br/>email, phone, name]
    UPD --> ADS1[Google Ads<br/>Lead conversion]
    UPD --> ADS2[Google Ads<br/>User-Provided Data]
    DL --> GA4[GA4 generate_lead<br/>+ ft_utm_* + LP]
    LNK[Conversion linker<br/>cross-domain] -.-> ADS1
```

The website's attribution engine ([`site/captura-atribuicao.js`](../site/captura-atribuicao.js)) fills the CRM fields and pushes the `lead_form_submit` event. GTM uses that same event for the Google Ads conversions and the GA4 lead.

## Tags

| Tag | Type | Fires on | Purpose |
|---|---|---|---|
| GA4 - Tag do Google | Google tag | Initialization | GA4 config, with a `traffic_type` parameter to filter internal traffic |
| Vinculador de Conversões | Conversion Linker | All pages | Stores the GCLID and carries it across the company's domains |
| Útil - Salvar First Touch UTMs no Cookie | HTML | All pages, cookie consent | Writes `ft_utm_*` on first touch only (never overwrites) |
| Útil - Salvar URL da LP no Cookie | HTML | Media LPs (first page of the session) | Stores the entry landing page for 30 min |
| Útil - Set Session Initialized Cookie | HTML | Teardown of the tag above | Flags the session so the LP is not overwritten |
| Útil - Salvar Cookie de Tráfego Interno | HTML | Internal exclusion page | Flags the team's browser as internal traffic |
| Útil - Disparar Evento Consent Update | HTML | "Accept" click | Pushes `consent_granted` so consent-dependent tags run again |
| GA4 - Event - Generate Lead | GA4 event | `lead_form_submit` | GA4 lead with first touch, LP and conversion page |
| GAds - Lead - Formulário Site | Google Ads conversion | `lead_form_submit` | Form-submission conversion with user data (enhanced conversions) |
| GAds - User-Provided Data - Formulário Site | User-provided data event | `lead_form_submit` | Sends user-provided data (hashed) to improve matching |

## Exception triggers

Used as blocking triggers on conversion tags:

| Trigger | Rule | Why |
|---|---|---|
| Bloqueio - Ambiente de Staging | hostname contains the staging domain | Tests never become conversions |
| Exclusão - Tráfego Interno | cookie `int_flag = internal` | The team's own leads don't train bidding |
| Exclusão - Leads de eventos | `form_location` contains `/inscricao-evento` | Event sign-ups are not sales leads |

## Variables

| Variable | Type | Source |
|---|---|---|
| DLV - user_data.email / phone / address.first_name / address.last_name | Data layer | Pushed by the website script, already normalized |
| UPD - Dados Fornecidos pelo Usuário - Formulários | User-provided data (manual) | Groups the DLVs above; country and postal code left undefined |
| Cookie - First UTM Source / Medium / Campaign / Term / Content | Cookie | Written by the first-touch tag |
| JS - Session Landing Page | JavaScript | First URL of the session, without parameters |
| Cookie - Tipo de Tráfego, Cookie - Session Initialized | Cookie | Internal traffic and session control |
| DLV - form_location | Data layer | Form page (used in the events exception) |
| GA4 - Configurações Compartilhadas | Google tag settings | `traffic_type` and `cookie_flags` |
| Constant - GA4 ID | Constant | `G-XXXXXXXXXX` |

## Consent

- Consent Mode v2 is declared in the `<head>` with a denied default ([`site/consent-mode-default.html`](../site/consent-mode-default.html)). Google Ads and GA4 tags respect consent state natively.
- In this version, the three HTML tags that write attribution cookies require `analytics_storage`. They only write after consent, and the `consent_granted` event fires them again at the moment of the click.

## How to use
1. Import the JSON in **Merge** mode into a new workspace.
2. Replace `G-XXXXXXXXXX`, the Google Ads conversion ID and label, the linker domains and the staging hostname.
3. Adjust the paths (`/lp/`, `confirmacao`, `/inscricao-evento`, `/exclusao-interna`) and the accept button ID (`cookie-accept`).
4. Test in Preview mode: submit a form and check `lead_form_submit`, the UPD variable and both Google Ads tags.
