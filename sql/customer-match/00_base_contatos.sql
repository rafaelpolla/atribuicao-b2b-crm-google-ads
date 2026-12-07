-- =====================================================================
-- 00 | Base de contatos normalizados (leads e oportunidades)
-- Marca cada contato com um segmento e normaliza e-mail/telefone uma vez.
-- As listas de clientes e de leads qualificados leem desta base.
-- Projeto, dataset e campos customizados (__c) são ilustrativos.
-- =====================================================================
CREATE OR REPLACE VIEW `seu-projeto.crm.aud_contatos_base` AS
WITH leads AS (
  SELECT
    l.id                             AS lead_id,
    l.convertedopportunityid         AS opp_id,
    COALESCE(l.isconverted, FALSE)   AS isconverted,
    -- status sem acento e em minúsculas ("Conversão" -> "conversao")
    REGEXP_REPLACE(NORMALIZE(LOWER(TRIM(l.status)), NFD), r'\p{M}', '') AS status_norm,
    l.email                          AS email_raw,
    COALESCE(l.mobilephone, l.phone) AS phone_raw
  FROM `seu-projeto.crm.mart_leads` AS l
  WHERE l.is_valid_lead = TRUE
),

opps AS (
  SELECT
    o.id AS opp_id,
    CASE
      WHEN COALESCE(o.iswon, FALSE)                                THEN 'oportunidade_ganha'
      WHEN COALESCE(o.isclosed, FALSE) AND NOT COALESCE(o.iswon, FALSE) THEN 'oportunidade_perdida'
    END AS segmento,
    o.billing_email__c    AS billing_email,
    o.billing_phone__c AS billing_phone
  FROM `seu-projeto.crm.mart_oportunidades` AS o
),

contatos AS (
  -- Leads desqualificados
  SELECT 'lead_desqualificado' AS segmento, email_raw, phone_raw
  FROM leads
  WHERE NOT isconverted AND status_norm = 'desqualificado'

  UNION ALL
  -- Leads qualificados (viraram oportunidade)
  SELECT 'lead_qualificado', email_raw, phone_raw
  FROM leads
  WHERE isconverted OR status_norm = 'conversao'

  UNION ALL
  -- Oportunidades fechadas: contato do lead que as originou
  SELECT o.segmento, l.email_raw, l.phone_raw
  FROM opps AS o
  INNER JOIN leads AS l ON l.opp_id = o.opp_id
  WHERE o.segmento IS NOT NULL

  UNION ALL
  -- Oportunidades fechadas: contato de cobrança (cobre oportunidades sem lead)
  SELECT segmento, billing_email, billing_phone
  FROM opps
  WHERE segmento IS NOT NULL
),

pre AS (
  SELECT
    segmento,
    LOWER(TRIM(email_raw))               AS email_lower,
    REGEXP_REPLACE(phone_raw, r'\D', '') AS phone_digits
  FROM contatos
),

normalizado AS (
  SELECT
    segmento,
    CASE
      WHEN NOT REGEXP_CONTAINS(email_lower, r'^[a-z0-9_.+-]+@[a-z0-9-]+\.[a-z0-9-.]+$') THEN NULL
      -- Gmail: o Google ignora pontos antes do @
      WHEN REGEXP_CONTAINS(email_lower, r'@(gmail|googlemail)\.com$')
        THEN CONCAT(REPLACE(SPLIT(email_lower, '@')[OFFSET(0)], '.', ''), '@', SPLIT(email_lower, '@')[OFFSET(1)])
      ELSE email_lower
    END AS email,
    CASE
      WHEN REGEXP_CONTAINS(phone_digits, r'^55\d{10,11}$') THEN CONCAT('+', phone_digits)
      WHEN REGEXP_CONTAINS(phone_digits, r'^0\d{10,11}$')  THEN CONCAT('+55', SUBSTR(phone_digits, 2))
      WHEN LENGTH(phone_digits) IN (10, 11)                THEN CONCAT('+55', phone_digits)
    END AS phone,
    'BR' AS country_code
  FROM pre
)

SELECT segmento, email, phone, country_code
FROM normalizado
WHERE email IS NOT NULL OR phone IS NOT NULL
-- uma linha por pessoa em cada segmento (prioriza quem tem telefone)
QUALIFY ROW_NUMBER() OVER (
  PARTITION BY segmento, COALESCE(email, phone)
  ORDER BY IF(phone IS NULL, 1, 0)
) = 1;
