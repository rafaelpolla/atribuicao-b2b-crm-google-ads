-- 04 | Lista de REATIVAÇÃO: tinha perfil, parou por momento, orçamento,
-- preço ou concorrência. Uso: observação e base para campanha de
-- reativação. Duração da associação: 540 dias.
CREATE OR REPLACE VIEW `seu-projeto.crm.aud_lista_reativacao` AS
SELECT email, phone, country_code
FROM `seu-projeto.crm.aud_classe_por_pessoa`
WHERE classe_final = 'reativacao';
