-- 03 | Lista de EXCLUSÃO: sem perfil, sem interesse ou contato inválido.
-- Uso: exclusão em todas as campanhas. Duração da associação: 90 dias
-- (o Data Manager só adiciona; quem sai da view expira sozinho).
-- Dados sem hash: o Data Manager aplica SHA-256.
CREATE OR REPLACE VIEW `seu-projeto.crm.aud_lista_exclusao` AS
SELECT email, phone, country_code
FROM `seu-projeto.crm.aud_classe_por_pessoa`
WHERE classe_final = 'exclusao';
