-- =====================================================================
-- Conversão offline: VENDA (oportunidade ganha, com valor)
-- Destino: Google Ads Data Manager (importação diária)
-- Contagem: todas | Valor: receita recorrente mensal × 12 (anual), BRL
--
-- Uma oportunidade pode ter vários leads: sai uma única linha por
-- oportunidade, priorizando o lead com GCLID e, entre eles, o mais antigo.
--
-- Projeto, dataset e campos customizados (__c) são ilustrativos.
-- =====================================================================
CREATE OR REPLACE VIEW `seu-projeto.crm.conv_venda` AS
WITH base AS (
  SELECT
    opp.id                                                       AS opp_id,
    TRIM(l.click_id__c)                                             AS gclid_raw,
    LOWER(TRIM(l.email))                                         AS email_raw,
    REGEXP_REPLACE(COALESCE(l.mobilephone, l.phone), r'\D', '')  AS phone_digits,
    TRIM(l.firstname)                                            AS first_name,
    TRIM(l.lastname)                                             AS last_name,
    DATE(l.createddate)                                          AS data_lead,
    DATE(opp.closedate)                                          AS data_fechamento,
    -- valor anual para lances por valor (análises internas usam o mensal)
    CAST(COALESCE(opp.mrr__c * 12, opp.amount, 0) AS NUMERIC) AS valor
  FROM `seu-projeto.crm.mart_oportunidades` AS opp
  INNER JOIN `seu-projeto.crm.mart_leads` AS l
    ON opp.id = l.convertedopportunityid
  WHERE opp.iswon = TRUE
    AND l.is_valid_lead = TRUE
    AND DATE(opp.closedate) >= DATE_SUB(CURRENT_DATE('America/Sao_Paulo'), INTERVAL 85 DAY)
    AND DATE(opp.closedate) <  CURRENT_DATE('America/Sao_Paulo')                     -- até D-1
    AND DATE_DIFF(DATE(opp.closedate), DATE(l.createddate), DAY) BETWEEN 0 AND 89    -- GCLID válido
),

tratado AS (
  SELECT
    opp_id AS transaction_id,

    CASE
      WHEN gclid_raw IS NOT NULL
       AND LOWER(gclid_raw) NOT IN ('', 'null', 'undefined', 'teste', 'test', 'none')
       AND LENGTH(gclid_raw) > 15
      THEN gclid_raw
    END AS gclid,

    CASE
      WHEN REGEXP_CONTAINS(email_raw, r'^[a-z0-9_.+-]+@[a-z0-9-]+\.[a-z0-9-.]+$')
      THEN email_raw
    END AS email,

    CASE
      WHEN REGEXP_CONTAINS(phone_digits, r'^55\d{10,11}$') THEN CONCAT('+', phone_digits)
      WHEN REGEXP_CONTAINS(phone_digits, r'^0\d{10,11}$')  THEN CONCAT('+55', SUBSTR(phone_digits, 2))
      WHEN LENGTH(phone_digits) IN (10, 11)                THEN CONCAT('+55', phone_digits)
    END AS phone_number,

    LOWER(first_name) AS first_name,
    LOWER(last_name)  AS last_name,

    'Venda' AS conversion_name,
    CONCAT(CAST(data_fechamento AS STRING), ' 23:59:59-03:00') AS conversion_time,
    valor AS conversion_value,
    'BRL' AS currency,

    data_lead
  FROM base
)

SELECT * EXCEPT (data_lead)
FROM tratado
WHERE gclid IS NOT NULL
   OR email IS NOT NULL
   OR phone_number IS NOT NULL
QUALIFY ROW_NUMBER() OVER (
  PARTITION BY transaction_id
  ORDER BY IF(gclid IS NULL, 1, 0), data_lead
) = 1;
