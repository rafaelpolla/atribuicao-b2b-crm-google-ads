-- 05 | Lista de CLIENTES: contatos de oportunidades ganhas.
-- Uso: exclusão em campanhas de aquisição. Duração: 540 dias.
CREATE OR REPLACE VIEW `seu-projeto.crm.aud_lista_clientes` AS
SELECT email, phone, country_code
FROM `seu-projeto.crm.aud_contatos_base`
WHERE segmento = 'oportunidade_ganha';
