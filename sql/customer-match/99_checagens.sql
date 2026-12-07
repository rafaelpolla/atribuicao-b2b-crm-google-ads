-- =====================================================================
-- 99 | Checagens (após criar as views e, depois, mensalmente)
-- =====================================================================

-- A) Tamanho de cada classe (pessoas únicas)
SELECT classe_final, COUNT(*) AS pessoas
FROM `seu-projeto.crm.aud_classe_por_pessoa`
GROUP BY classe_final
ORDER BY pessoas DESC;

-- B) Motivos do CRM ainda sem classificação (caem como "neutro")
WITH classe AS (
  SELECT origem, REGEXP_REPLACE(NORMALIZE(LOWER(TRIM(motivo)), NFD), r'\p{M}', '') AS motivo_key
  FROM `seu-projeto.crm.ref_classificacao_motivos`
),
motivos AS (
  SELECT 'lead' AS origem, COALESCE(NULLIF(TRIM(disqualification_reason__c), ''), '(vazio)') AS motivo
  FROM `seu-projeto.crm.mart_leads`
  WHERE is_valid_lead = TRUE
    AND NOT COALESCE(isconverted, FALSE)
    AND REGEXP_REPLACE(NORMALIZE(LOWER(TRIM(status)), NFD), r'\p{M}', '') = 'desqualificado'
  UNION ALL
  SELECT 'oportunidade', COALESCE(NULLIF(TRIM(loss_reason__c), ''), '(vazio)')
  FROM `seu-projeto.crm.mart_oportunidades`
  WHERE NOT COALESCE(iswon, FALSE) AND COALESCE(isclosed, FALSE)
)
SELECT m.origem, m.motivo, COUNT(*) AS qtd
FROM motivos AS m
LEFT JOIN classe AS c
  ON c.origem = m.origem
 AND c.motivo_key = REGEXP_REPLACE(NORMALIZE(LOWER(TRIM(m.motivo)), NFD), r'\p{M}', '')
WHERE c.motivo_key IS NULL
GROUP BY m.origem, m.motivo
ORDER BY qtd DESC;
