-- 06 | Lista de LEADS QUALIFICADOS: todo lead que virou oportunidade.
-- Uso: observação (sinal de público semelhante ao que converte). Duração: 540 dias.
CREATE OR REPLACE VIEW `seu-projeto.crm.aud_lista_leads_qualificados` AS
SELECT email, phone, country_code
FROM `seu-projeto.crm.aud_contatos_base`
WHERE segmento = 'lead_qualificado';
