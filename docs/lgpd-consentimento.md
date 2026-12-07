**Português** · **[English](en/privacy-consent.md)**

# LGPD e consentimento

## Consentimento
- **Consent Mode v2** com estado padrão `denied` declarado no `<head>`, antes do GTM ([snippet](../site/consent-mode-default.html)).
- O banner atualiza o estado (aceitar/rejeitar) e o GTM respeita esse estado antes de disparar tags de mídia.
- No script de captura, os cookies de UTM/GCLID **só são gravados após o aceite**. Sem consentimento, os valores ficam em memória e servem apenas ao formulário da página atual. Se o aceite vier depois, o banner chama `window.onAttributionConsent()` e os valores são persistidos.

## Minimização
- Só vão ao Google dados de quem preencheu o formulário, e só os campos necessários à correspondência: e-mail, telefone e nome.
- As listas de público usam apenas e-mail, telefone e país.
- Uma flag de consentimento é registrada no lead no CRM.

## Hash e transporte
- E-mail e telefone saem do BigQuery normalizados e **sem hash**; o Google Ads Data Manager aplica SHA-256 antes do envio.
- No site, os dados do usuário vão ao `dataLayer` em texto normalizado e o GTM/Google aplica o hash na tag de conversão otimizada.
- O acesso do Data Manager ao BigQuery é feito por contas de serviço com papel de leitura restrito às views e tabelas da cadeia.

## Retenção nas listas
- A duração da associação define quanto tempo cada pessoa fica na lista (90 dias na exclusão, 540 nas demais). Quem deixa de atender à regra sai da view e expira.
