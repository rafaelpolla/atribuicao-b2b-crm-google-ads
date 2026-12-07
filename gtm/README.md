**Português** · **[English](README.en.md)**

# Google Tag Manager: captura, dados do usuário e conversão

Export **parcial e anonimizado** do contêiner web: só as tags, acionadores e variáveis que participam da atribuição e das conversões do Google Ads. Tags de outras plataformas de mídia e de análise ficaram de fora. IDs de conta, contêiner, GA4 e conversão foram trocados por placeholders (`GTM-XXXXXXX`, `G-XXXXXXXXXX`, `000000000`), e os domínios por `example.com`.

Arquivo: [`gtm-captura.json`](gtm-captura.json) (importável em **Admin → Importar contêiner → Mesclar**).

## Como o GTM se encaixa no fluxo

```mermaid
flowchart LR
    CMP[Banner de cookies<br/>clique em Aceitar] --> EV1[Evento<br/>consent_granted]
    URL[URL com UTMs] --> FT[Tag: First Touch UTMs<br/>cookies ft_utm_*]
    EV1 --> FT
    FORM[Formulário enviado] --> DL[dataLayer<br/>lead_form_submit + user_data]
    DL --> UPD[Variável UPD<br/>e-mail, telefone, nome]
    UPD --> ADS1[Google Ads<br/>conversão Lead]
    UPD --> ADS2[Google Ads<br/>User-Provided Data]
    DL --> GA4[GA4 generate_lead<br/>+ ft_utm_* + LP]
    LNK[Vinculador de conversões<br/>cross-domain] -.-> ADS1
```

O motor de atribuição do site ([`site/captura-atribuicao.js`](../site/captura-atribuicao.js)) preenche o CRM e publica o evento `lead_form_submit`. O GTM usa esse mesmo evento para as conversões do Google Ads e para o lead no GA4.

## Tags

| Tag | Tipo | Dispara em | Função |
|---|---|---|---|
| GA4 - Tag do Google | Tag do Google | Inicialização | Configuração do GA4, com o parâmetro `traffic_type` para filtrar tráfego interno |
| Vinculador de Conversões | Conversion Linker | Todas as páginas | Guarda o GCLID e o leva entre os domínios da empresa |
| Útil - Salvar First Touch UTMs no Cookie | HTML | Todas as páginas, aceite de cookies | Grava `ft_utm_*` só no primeiro contato (não sobrescreve) |
| Útil - Salvar URL da LP no Cookie | HTML | LPs de mídia (1ª página da sessão) | Guarda a landing page de entrada por 30 min |
| Útil - Set Session Initialized Cookie | HTML | Limpeza da tag anterior | Marca a sessão para não regravar a LP |
| Útil - Salvar Cookie de Tráfego Interno | HTML | Página interna de exclusão | Marca o navegador da equipe como tráfego interno |
| Útil - Disparar Evento Consent Update | HTML | Clique em "Aceitar" | Publica `consent_granted` para reprocessar as tags que dependem de consentimento |
| GA4 - Event - Generate Lead | Evento GA4 | `lead_form_submit` | Lead no GA4 com first touch, LP e página de conversão |
| GAds - Lead - Formulário Site | Conversão do Google Ads | `lead_form_submit` | Conversão de envio de formulário com dados do usuário (conversões otimizadas) |
| GAds - User-Provided Data - Formulário Site | Evento de dados do usuário | `lead_form_submit` | Envia os dados fornecidos pelo usuário (com hash) para melhorar a correspondência |

## Acionadores de exceção

Aplicados como bloqueio nas tags de conversão:

| Acionador | Regra | Por quê |
|---|---|---|
| Bloqueio - Ambiente de Staging | hostname contém o domínio de staging | Testes não viram conversão |
| Exclusão - Tráfego Interno | cookie `int_flag = internal` | Leads da própria equipe não treinam o lance |
| Exclusão - Leads de eventos | `form_location` contém `/inscricao-evento` | Inscrições em eventos não são lead comercial |

## Variáveis

| Variável | Tipo | Origem |
|---|---|---|
| DLV - user_data.email / phone / address.first_name / address.last_name | Camada de dados | Publicadas pelo script do site, já normalizadas |
| UPD - Dados Fornecidos pelo Usuário - Formulários | Dados fornecidos pelo usuário (manual) | Agrupa as DLVs acima; país e CEP ficam indefinidos |
| Cookie - First UTM Source / Medium / Campaign / Term / Content | Cookie | Gravados pela tag de first touch |
| JS - Session Landing Page | JavaScript | Primeira URL da sessão, sem parâmetros |
| Cookie - Tipo de Tráfego, Cookie - Session Initialized | Cookie | Controle de tráfego interno e de sessão |
| DLV - form_location | Camada de dados | Página do formulário (usada na exceção de eventos) |
| GA4 - Configurações Compartilhadas | Configurações do Google | `traffic_type` e `cookie_flags` |
| Constant - GA4 ID | Constante | `G-XXXXXXXXXX` |

## Consentimento

- O Consent Mode v2 é declarado no `<head>` com padrão negado ([`site/consent-mode-default.html`](../site/consent-mode-default.html)). As tags do Google Ads e do GA4 respeitam o estado de consentimento nativamente.
- Nesta versão, as três tags HTML que gravam cookies de atribuição exigem `analytics_storage`. Assim, elas só gravam depois do aceite, e o evento `consent_granted` as dispara de novo na hora do clique.

## Para usar
1. Importe o JSON em modo **Mesclar** num espaço de trabalho novo.
2. Troque `G-XXXXXXXXXX`, o ID e o rótulo de conversão do Google Ads, os domínios do vinculador e o hostname de staging.
3. Ajuste os caminhos (`/lp/`, `confirmacao`, `/inscricao-evento`, `/exclusao-interna`) e o ID do botão de aceite (`cookie-accept`).
4. Teste no modo de visualização: envie um formulário e confira `lead_form_submit`, a variável UPD e as duas tags do Google Ads.
