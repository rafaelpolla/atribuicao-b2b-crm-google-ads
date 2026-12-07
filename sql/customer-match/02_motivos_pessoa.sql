-- =====================================================================
-- 02 | Classe final por pessoa (uma linha por e-mail/telefone)
-- Depende de: ref_classificacao_motivos, mart_leads, mart_oportunidades
--
-- Prioridade por pessoa:
--   1. Tem oportunidade ganha             -> 'cliente' (fora das duas listas)
--   2. Tem lead ou oportunidade em aberto -> 'ativo'   (fora das duas listas)
--   3. Senão, vale a classe do registro de desqualificação/perda mais recente
--      ('exclusao' | 'reativacao' | 'neutro'; motivo não mapeado = neutro)
-- =====================================================================
CREATE OR REPLACE VIEW `seu-projeto.crm.aud_classe_por_pessoa` AS
WITH classe AS (
  SELECT
    origem,
    REGEXP_REPLACE(NORMALIZE(LOWER(TRIM(motivo)), NFD), r'\p{M}', '') AS motivo_key,
    classe
  FROM `seu-projeto.crm.ref_classificacao_motivos`
),

leads AS (
  SELECT
    l.email                          AS email_raw,
    COALESCE(l.mobilephone, l.phone) AS phone_raw,
    COALESCE(l.isconverted, FALSE)   AS isconverted,
    COALESCE(REGEXP_REPLACE(NORMALIZE(LOWER(TRIM(l.status)), NFD), r'\p{M}', ''), '') AS status_norm,
    REGEXP_REPLACE(NORMALIZE(LOWER(COALESCE(NULLIF(TRIM(l.disqualification_reason__c), ''), '(vazio)')), NFD), r'\p{M}', '') AS motivo_key,
    l.convertedopportunityid         AS opp_id,
    DATE(l.createddate)              AS data_ref
  FROM `seu-projeto.crm.mart_leads` AS l
  WHERE l.is_valid_lead = TRUE
),

opps AS (
  SELECT
    o.id AS opp_id,
    CASE
      WHEN COALESCE(o.iswon, FALSE)    THEN 'cliente'
      WHEN COALESCE(o.isclosed, FALSE) THEN 'perdida'
      ELSE 'ativo'
    END AS tipo,
    REGEXP_REPLACE(NORMALIZE(LOWER(COALESCE(NULLIF(TRIM(o.loss_reason__c), ''), '(vazio)')), NFD), r'\p{M}', '') AS motivo_key,
    DATE(o.closedate)      AS data_ref,
    o.billing_email__c    AS billing_email,
    o.billing_phone__c AS billing_phone
  FROM `seu-projeto.crm.mart_oportunidades` AS o
),

eventos AS (
  -- Leads desqualificados
  SELECT email_raw, phone_raw, 'lead' AS origem, 'desqualificado' AS tipo, motivo_key, data_ref
  FROM leads
  WHERE NOT isconverted AND status_norm = 'desqualificado'

  UNION ALL
  -- Leads em aberto
  SELECT email_raw, phone_raw, 'lead', 'ativo', CAST(NULL AS STRING), data_ref
  FROM leads
  WHERE NOT isconverted AND status_norm != 'desqualificado'

  UNION ALL
  -- Oportunidades: contato do lead de origem
  SELECT l.email_raw, l.phone_raw, 'oportunidade', o.tipo, o.motivo_key, o.data_ref
  FROM opps AS o
  INNER JOIN leads AS l ON l.opp_id = o.opp_id

  UNION ALL
  -- Oportunidades: contato de cobrança
  SELECT billing_email, billing_phone, 'oportunidade', tipo, motivo_key, data_ref
  FROM opps
),

normalizado AS (
  SELECT
    origem, tipo, motivo_key, data_ref,
    CASE
      WHEN NOT REGEXP_CONTAINS(LOWER(TRIM(email_raw)), r'^[a-z0-9_.+-]+@[a-z0-9-]+\.[a-z0-9-.]+$') THEN NULL
      WHEN REGEXP_CONTAINS(LOWER(TRIM(email_raw)), r'@(gmail|googlemail)\.com$')
        THEN CONCAT(REPLACE(SPLIT(LOWER(TRIM(email_raw)), '@')[OFFSET(0)], '.', ''), '@',
                    SPLIT(LOWER(TRIM(email_raw)), '@')[OFFSET(1)])
      ELSE LOWER(TRIM(email_raw))
    END AS email,
    CASE
      WHEN REGEXP_CONTAINS(REGEXP_REPLACE(phone_raw, r'\D', ''), r'^55\d{10,11}$')
        THEN CONCAT('+', REGEXP_REPLACE(phone_raw, r'\D', ''))
      WHEN REGEXP_CONTAINS(REGEXP_REPLACE(phone_raw, r'\D', ''), r'^0\d{10,11}$')
        THEN CONCAT('+55', SUBSTR(REGEXP_REPLACE(phone_raw, r'\D', ''), 2))
      WHEN LENGTH(REGEXP_REPLACE(phone_raw, r'\D', '')) IN (10, 11)
        THEN CONCAT('+55', REGEXP_REPLACE(phone_raw, r'\D', ''))
    END AS phone
  FROM eventos
),

classificado AS (
  SELECT
    COALESCE(n.email, n.phone) AS pessoa_key,
    n.email, n.phone, n.origem, n.tipo, n.motivo_key, n.data_ref,
    CASE
      WHEN n.tipo IN ('cliente', 'ativo') THEN n.tipo
      ELSE COALESCE(c.classe, 'neutro')
    END AS classe
  FROM normalizado AS n
  LEFT JOIN classe AS c
    ON c.origem = n.origem AND c.motivo_key = n.motivo_key
  WHERE COALESCE(n.email, n.phone) IS NOT NULL
)

SELECT
  pessoa_key,
  MAX(email) AS email,
  MAX(phone) AS phone,
  'BR'       AS country_code,
  CASE
    WHEN LOGICAL_OR(classe = 'cliente') THEN 'cliente'
    WHEN LOGICAL_OR(classe = 'ativo')   THEN 'ativo'
    ELSE ARRAY_AGG(IF(tipo IN ('desqualificado', 'perdida'), classe, NULL)
                   IGNORE NULLS ORDER BY data_ref DESC LIMIT 1)[SAFE_OFFSET(0)]
  END AS classe_final,
  -- auditoria: motivo do desfecho mais recente
  ARRAY_AGG(IF(tipo IN ('desqualificado', 'perdida'), CONCAT(origem, ': ', motivo_key), NULL)
            IGNORE NULLS ORDER BY data_ref DESC LIMIT 1)[SAFE_OFFSET(0)] AS motivo_mais_recente
FROM classificado
GROUP BY pessoa_key;
