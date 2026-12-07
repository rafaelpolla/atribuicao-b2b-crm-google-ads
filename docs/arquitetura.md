**Português** · **[English](en/architecture.md)**

# Arquitetura

Visão por camada do fluxo **site → CRM → BigQuery → Google Ads**. Nomes de tabelas, campos e domínios são ilustrativos.

## 1. Site (CMS)

- **Motor global de atribuição** ([`site/captura-atribuicao.js`](../site/captura-atribuicao.js)), carregado no rodapé de todas as páginas.
  - Lê `utm_*` e `gclid` da URL. Com consentimento, grava em cookies first-party de domínio amplo (30 dias); sem consentimento, mantém só em memória na página.
  - Regras de origem: GCLID → `google_ads / cpc`; sem UTM e com referrer do Google → `google / organic`.
  - Decora links entre os domínios da empresa e reescreve a URL copiada (Ctrl+C) com os parâmetros.
  - Preenche os campos ocultos do formulário e preserva origens definidas no HTML (ex.: indicação de parceiro).
  - No envio, publica `user_data` (e-mail, telefone E.164, nome) no `dataLayer` para as conversões otimizadas.
- **Google Tag Manager** ([`gtm/`](../gtm/)): grava o first touch (`ft_utm_*`), mantém o GCLID entre domínios (vinculador de conversões) e, no evento `lead_form_submit`, dispara a conversão do Google Ads com dados do usuário e o `generate_lead` do GA4. Bloqueia staging, tráfego interno e inscrições em eventos.
- **Consent Mode v2** com padrão `denied` no `<head>`, antes do GTM ([`site/consent-mode-default.html`](../site/consent-mode-default.html)).
- **Formulário Web-to-Lead** embutido no CMS, com honeypot, reCAPTCHA, trava de duplo envio e máscaras de documento e telefone ([`site/formulario-exemplo.html`](../site/formulario-exemplo.html)).
- **Fallback:** antes do POST ao CRM, uma cópia dos campos vai por Beacon API a um webhook (Apps Script → planilha) ([`site/fallback-webhook.gs`](../site/fallback-webhook.gs)). Nenhum lead se perde se o CRM falhar.
- **Governança dos scripts:** versionados em Git com CI/CD que publica os `.js` num bucket, com ambientes de staging e produção. No CMS fica só um injetor que detecta o ambiente.
- **Enriquecimento:** consulta pública de CNPJ preenche a UF do lead.

## 2. CRM (Salesforce)

Campos do lead (nomes genéricos): UTM Source, UTM Medium, UTM Campaign, UTM Term, UTM Content, GCLID, URL de conversão, Origem do lead (picklist padronizada), Tipo de entrada, UF, flag de consentimento.

## 3. Camada de dados

```
Salesforce → PostgreSQL → Airflow (~30 min) → BigQuery
```

- `mart_leads` e `mart_oportunidades`, com flag `is_valid_lead`.
- **Conversões offline:** [`sql/conversoes-offline/`](../sql/conversoes-offline/).
- **Customer Match:** [`sql/customer-match/`](../sql/customer-match/).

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

## 4. Ativação (Google Ads)

- **Google Ads Data Manager**, conexão nativa com o BigQuery, importação diária de madrugada.
- As views entregam linhas prontas; o Data Manager não cruza nem transforma, só importa e aplica o hash SHA-256 em e-mail e telefone.
- Cada conversão leva GCLID **e** dados do usuário (conversões otimizadas para leads), então leads que perderam o GCLID ainda podem ser atribuídos.

## Frequências

| Etapa | Frequência |
|---|---|
| Captura no site | Tempo real |
| Salesforce → BigQuery | ~30 min |
| BigQuery → Google Ads (conversões e listas) | Diária |
| Revisão de motivos sem classificação | Mensal |
