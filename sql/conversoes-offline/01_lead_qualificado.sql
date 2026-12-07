-- =====================================================================
-- Conversão offline: LEAD QUALIFICADO (lead convertido em oportunidade)
-- Destino: Google Ads Data Manager (importação diária)
-- Contagem: uma | Valor: não envia
--
-- Envia todo lead qualificado com dados do usuário, com ou sem GCLID.
-- O Google só atribui a conversão quando encontra um clique em anúncio
-- daquela pessoa; leads orgânicos ou de parceiros não geram correspondência.
--
-- Projeto, dataset e campos customizados (__c) são ilustrativos.
-- =====================================================================
CREATE OR REPLACE VIEW `seu-projeto.crm.conv_lead_qualificado` AS
WITH base AS (
  SELECT
    id,
    TRIM(click_id__c)                                           AS gclid_raw,
    LOWER(TRIM(email))                                       AS email_raw,
    REGEXP_REPLACE(COALESCE(mobilephone, phone), r'\D', '')  AS phone_digits,
    TRIM(firstname)                                          AS first_name,
    TRIM(lastname)                                           AS last_name,
    DATE(createddate)                                        AS data_lead,
    DATE(COALESCE(converteddate, createddate))               AS data_conversao
  FROM `seu-projeto.crm.mart_leads`
  WHERE isconverted = TRUE
    AND is_valid_lead = TRUE
    -- Opcional: excluir origens que nunca passam por anúncio
    -- AND LOWER(TRIM(COALESCE(leadsource, ''))) NOT IN ('origem_a_excluir')
),

filtrado AS (
  SELECT *
  FROM base
  WHERE data_conversao >= DATE_SUB(CURRENT_DATE('America/Sao_Paulo'), INTERVAL 85 DAY) -- folga sobre o limite de 90 dias
    AND data_conversao <  CURRENT_DATE('America/Sao_Paulo')                           -- somente até D-1
    AND DATE_DIFF(data_conversao, data_lead, DAY) BETWEEN 0 AND 89                    -- GCLID ainda válido
),

tratado AS (
  SELECT
    id AS transaction_id,

    -- GCLID: descarta vazios, valores de teste e textos curtos
    CASE
      WHEN gclid_raw IS NOT NULL
       AND LOWER(gclid_raw) NOT IN ('', 'null', 'undefined', 'teste', 'test', 'none')
       AND LENGTH(gclid_raw) > 15
      THEN gclid_raw
    END AS gclid,

    -- E-mail validado
    CASE
      WHEN REGEXP_CONTAINS(email_raw, r'^[a-z0-9_.+-]+@[a-z0-9-]+\.[a-z0-9-.]+$')
      THEN email_raw
    END AS email,

    -- Telefone em E.164 (Brasil)
    CASE
      WHEN REGEXP_CONTAINS(phone_digits, r'^55\d{10,11}$') THEN CONCAT('+', phone_digits)
      WHEN REGEXP_CONTAINS(phone_digits, r'^0\d{10,11}$')  THEN CONCAT('+55', SUBSTR(phone_digits, 2))
      WHEN LENGTH(phone_digits) IN (10, 11)                THEN CONCAT('+55', phone_digits)
    END AS phone_number,

    LOWER(first_name) AS first_name,
    LOWER(last_name)  AS last_name,

    'Lead Qualificado' AS conversion_name,
    -- O CRM só tem a data: 23:59:59 garante que a conversão fique depois do clique
    CONCAT(CAST(data_conversao AS STRING), ' 23:59:59-03:00') AS conversion_time
  FROM filtrado
)

SELECT *
FROM tratado
WHERE gclid IS NOT NULL
   OR email IS NOT NULL
   OR phone_number IS NOT NULL;
