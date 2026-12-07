**🇧🇷 Português** · **🇺🇸 [English](README.en.md)**

# Atribuição ponta a ponta B2B: do formulário ao lance do Google Ads

> Case de MarTech/RevOps. A empresa é tratada como **Empresa Exemplo** (nome fictício). Todo código, nome de campo, tabela, domínio e ID deste repositório é ilustrativo; nenhum dado real é publicado.

Arquitetura que liga **site → CRM (Salesforce) → data warehouse (BigQuery) → Google Ads**, para que a mídia paga aprenda com o que acontece no funil de vendas, e não só com o envio de formulário.

**Stack:** JavaScript (site/CMS), Google Tag Manager, Consent Mode v2, Salesforce Web-to-Lead, PostgreSQL + Airflow, BigQuery (SQL), Google Ads Data Manager, Customer Match, conversões otimizadas para leads.

---

## Sumário
- [Problema](#problema)
- [Solução](#solução)
- [Arquitetura](#arquitetura)
- [Componentes](#componentes)
- [Resultados](#resultados)
- [Decisões técnicas](#decisões-técnicas)
- [Próximos passos](#próximos-passos)
- [Estrutura do repositório](#estrutura-do-repositório)

---

## Problema

Em um ciclo de venda B2B longo, o formulário enviado é só o começo. Antes do projeto:

- **O Google Ads otimizava por envio de formulário.** O único sinal era o evento de lead do GA4 com dados do usuário (conversões otimizadas). O lance buscava volume, não leads com perfil.
- **Não havia ligação automática entre CRM e mídia.** As listas de Customer Match eram exportadas manualmente do CRM (cerca de 1 hora por vez, sem frequência definida), sem limpeza e com baixa qualidade.
- **A origem do lead se perdia.** UTMs e GCLID eram lidos página a página e não sobreviviam à navegação entre páginas, sessões e subdomínios. Tráfego orgânico do Google era contado como mídia paga.

Sem saber quais cliques viravam oportunidade e venda, não dava para otimizar o investimento por qualidade.

## Solução

Fechar o ciclo **site → CRM → dados → mídia** com retroalimentação diária e automática:

1. **Captura no site:** um motor global de atribuição grava UTMs e GCLID em cookies first-party (só com consentimento) e preenche os campos ocultos do formulário Web-to-Lead.
2. **CRM como fonte da verdade:** a origem do primeiro contato chega padronizada ao Salesforce.
3. **Modelagem no BigQuery:** views tratam, validam e normalizam os dados para conversões offline e para listas de público.
4. **Ativação no Google Ads:** o Data Manager importa as views todos os dias pela conexão nativa, sem transformação no caminho.

## Arquitetura

![Arquitetura: site, CRM, dados e Google Ads em ciclo de retroalimentação diária](docs/img/arquitetura.png)

<details>
<summary>Versão em Mermaid (texto)</summary>

```mermaid
flowchart LR
    subgraph SITE["Site (CMS)"]
        A[Anúncio / link com UTM + GCLID] --> B[Motor de atribuição<br/>cookies first-party 30 dias]
        CMP[Banner de consentimento<br/>Consent Mode v2] -. libera gravação .-> B
        B --> C[Formulário Web-to-Lead<br/>campos ocultos]
        C -- Beacon API --> FB[(Webhook de fallback<br/>planilha)]
        C -- dataLayer user_data --> GTM[Google Tag Manager]
    end

    GTM -- conversão otimizada<br/>envio de formulário --> GADS
    C --> SF[(Salesforce<br/>Leads e Oportunidades)]

    subgraph DADOS["Camada de dados"]
        SF --> PG[(PostgreSQL)] --> AF[Airflow<br/>~30 min] --> BQ[(BigQuery<br/>marts de leads e oportunidades)]
        BQ --> V1[Views de conversão offline<br/>lead qualificado / venda com valor]
        BQ --> V2[Views de Customer Match<br/>exclusão / reativação / clientes / qualificados]
    end

    V1 -- Data Manager<br/>diário --> GADS[Google Ads<br/>lances e públicos]
    V2 -- Data Manager<br/>diário, hash SHA-256 --> GADS
```

</details>

Detalhes de cada camada em [`docs/arquitetura.md`](docs/arquitetura.md).

## Componentes

| Camada | O que faz | Onde está |
|---|---|---|
| Captura no site | Lê UTMs/GCLID, persiste com consentimento, decora links entre domínios, preenche campos ocultos, publica `user_data` no dataLayer | [`site/captura-atribuicao.js`](site/captura-atribuicao.js) |
| Consentimento | Estado padrão "negado" antes do GTM, atualizado pelo banner | [`site/consent-mode-default.html`](site/consent-mode-default.html) |
| Formulário | Web-to-Lead com campos ocultos, honeypot e envio com fallback | [`site/formulario-exemplo.html`](site/formulario-exemplo.html) |
| Fallback | Webhook (Apps Script) que grava uma cópia do lead se o CRM falhar | [`site/fallback-webhook.gs`](site/fallback-webhook.gs) |
| GTM | First touch, vinculador de conversões, conversões do Google Ads com dados do usuário, lead no GA4 e exceções (staging, tráfego interno, eventos) | [`gtm/`](gtm/) |
| Conversões offline | Lead qualificado e venda (com valor anual) para o Google Ads | [`sql/conversoes-offline/`](sql/conversoes-offline/) |
| Customer Match | 4 listas sincronizadas: exclusão, reativação, clientes, qualificados | [`sql/customer-match/`](sql/customer-match/) |
| LGPD | Consentimento, minimização e hash | [`docs/lgpd-consentimento.md`](docs/lgpd-consentimento.md) |

### Conversões offline

| | Lead qualificado | Venda |
|---|---|---|
| Evento no CRM | Lead convertido em oportunidade | Oportunidade ganha |
| Chave | ID do lead | ID da oportunidade |
| Valor | Não envia (contagem única) | Receita recorrente × 12 (todas as contagens) |
| Identificadores | GCLID + e-mail + telefone (E.164) + nome | Idem |

### Listas de Customer Match

| Lista | Quem entra | Uso | Duração |
|---|---|---|---|
| Exclusão | Desqualificados e perdidos por motivo definitivo (sem perfil, sem interesse, contato inválido) | Exclusão em todas as campanhas | 90 dias |
| Reativação | Perdidos por motivo temporário (momento, orçamento, preço, concorrência) | Observação, base para campanha futura | 540 dias |
| Clientes | Contatos de oportunidades ganhas | Exclusão | 540 dias |
| Leads qualificados | Todo lead que virou oportunidade | Observação | 540 dias |

## Resultados

Base: leads de Google Ads no CRM. Só indicadores técnicos de rastreio e operação.

**Qualidade do rastreio (resultado principal)**

| Indicador | Antes | Depois |
|---|---|---|
| Leads de Google Ads com GCLID | 0% | 94% em 2026 (99% no último mês medido) |
| Leads de Google Ads com UTM preenchida | 82% | 99,6% |
| Origem do lead | Manual, orgânico contado como pago | Padronizada e automática |

**Operação:** exportação manual (~1 h por vez, sem frequência) → sincronização diária e automática de 2 conversões offline e 4 listas, com dados normalizados e validados.

**Funil:** no período dos aperfeiçoamentos de rastreio, sem mudança de verba nem de campanhas, a taxa de lead → oportunidade **quase dobrou** e a parcela de leads desqualificados caiu: menos volume, mais qualidade.

> Melhora observada, não atribuída às conversões offline, que entraram depois e ainda estão em período de aprendizado.

**Mídia medida pelo funil, e não pelo CPA da plataforma:** com a origem confiável no CRM, campanhas e termos passaram a ser avaliados por oportunidades e receita geradas, com réguas separadas para marca (demanda existente) e prospecção (demanda nova).

## Decisões técnicas

Resumo; justificativas completas em [`docs/decisoes-tecnicas.md`](docs/decisoes-tecnicas.md).

- **Cookies first-party de domínio amplo (30 dias)** em vez de `sessionStorage`: o primeiro contato sobrevive a páginas, sessões e subdomínios.
- **GCLID tem prioridade:** com GCLID, a origem é Google Ads; sem UTM e vindo do Google, é orgânico.
- **Janela de 85 dias** (folga sobre o limite de 90 do Google) e conversão até 89 dias após o lead.
- **Horário fixo 23:59:59 (Brasília):** o CRM só tem a data; assim a conversão cai sempre depois do clique.
- **Sem filtro de origem nas conversões:** envia todo lead válido com e-mail/telefone; o Google só atribui quando encontra um clique. O filtro antigo descartava quem perdeu o GCLID.
- **Uma linha por oportunidade:** prioriza o lead com GCLID e, entre eles, o mais antigo.
- **Regra por pessoa nas listas:** cliente > ativo > motivo mais recente. Nunca exclui quem o comercial está trabalhando.
- **Duração de 90 dias na exclusão:** o Data Manager só adiciona; quem sai da view expira sozinho.
- **Transformação no BigQuery, transporte nativo:** as views entregam linhas prontas e o Data Manager só importa e aplica o hash.

## Próximos passos

- [ ] Medir o efeito das conversões offline no lance após o período de aprendizado e avaliar o lance por valor.
- [ ] Reduzir a perda de atribuição quando o prospect converte em outro navegador ou dispositivo.
- [ ] Padronizar a nomenclatura de UTMs com nome ou ID da campanha.
- [ ] Medir a incrementalidade da demanda de marca.

## Estrutura do repositório

```
.
├── README.md                     # português (principal)
├── README.en.md                  # inglês
├── docs/
│   ├── arquitetura.md            # camadas, fluxo e frequências
│   ├── img/                      # diagrama da arquitetura (PT e EN)
│   ├── en/                       # versão em inglês dos docs
│   ├── decisoes-tecnicas.md      # por que cada regra existe
│   ├── lgpd-consentimento.md     # Consent Mode, minimização, hash
│   └── operacao.md               # permissões, rotinas e checagens
├── site/
│   ├── captura-atribuicao.js     # motor global de atribuição
│   ├── consent-mode-default.html # snippet do <head>
│   ├── formulario-exemplo.html   # Web-to-Lead com campos ocultos
│   └── fallback-webhook.gs       # Apps Script de contingência
├── gtm/
│   ├── gtm-captura.json          # export parcial e anonimizado do contêiner
│   └── README.md                 # mapa de tags, acionadores e variáveis
└── sql/
    ├── conversoes-offline/
    │   ├── 01_lead_qualificado.sql
    │   └── 02_venda.sql
    └── customer-match/
        ├── 00_base_contatos.sql
        ├── 01_ref_classificacao_motivos.sql
        ├── 02_motivos_pessoa.sql
        ├── 03_lista_exclusao.sql
        ├── 04_lista_reativacao.sql
        ├── 05_lista_clientes.sql
        ├── 06_lista_leads_qualificados.sql
        └── 99_checagens.sql
```

## Papel e equipe

Liderei e desenhei a solução ponta a ponta. Apoio de um webdesigner (implementação dos scripts nos sites) e de um analista de dados (conexão Salesforce → BigQuery e marts).

## Licença

Material de portfólio, publicado para leitura. Todos os direitos reservados; veja [`LICENSE`](LICENSE).
