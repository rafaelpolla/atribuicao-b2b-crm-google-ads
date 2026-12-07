-- =====================================================================
-- 01 | Classificação dos motivos de desqualificação e perda
-- Classes: exclusao | reativacao | neutro
-- Motivo que não estiver aqui é tratado como "neutro" (falha segura).
-- Para reclassificar, edite a linha e rode de novo os scripts 01 a 04.
-- Lista ilustrativa, por categoria: substitua pelos valores da picklist
-- do seu CRM.
-- =====================================================================
CREATE OR REPLACE TABLE `seu-projeto.crm.ref_classificacao_motivos` AS
SELECT origem, motivo, classe
FROM UNNEST([
  -- LEADS: exclusão (sem perfil, sem interesse, contato inválido)
  STRUCT('lead' AS origem, 'Sem perfil' AS motivo, 'exclusao' AS classe),
  ('lead', 'Sem interesse', 'exclusao'),
  ('lead', 'Contato inválido', 'exclusao'),
  ('lead', 'Sem retorno', 'exclusao'),
  ('lead', 'Assunto não comercial', 'exclusao'),
  ('lead', '(vazio)', 'exclusao'),

  -- LEADS: reativação (tem perfil, mas não é o momento)
  ('lead', 'Fora do momento de compra', 'reativacao'),
  ('lead', 'Pausado', 'reativacao'),

  -- LEADS: neutro
  ('lead', 'Duplicado', 'neutro'),

  -- OPORTUNIDADES: exclusão
  ('oportunidade', 'Sem aderência à solução', 'exclusao'),
  ('oportunidade', 'Sem interesse', 'exclusao'),
  ('oportunidade', 'Contato inválido', 'exclusao'),
  ('oportunidade', 'Desistência', 'exclusao'),
  ('oportunidade', 'Outro', 'exclusao'),
  ('oportunidade', '(vazio)', 'exclusao'),

  -- OPORTUNIDADES: reativação (momento, orçamento, preço, concorrência)
  ('oportunidade', 'Fora do momento de compra', 'reativacao'),
  ('oportunidade', 'Sem orçamento', 'reativacao'),
  ('oportunidade', 'Preço', 'reativacao'),
  ('oportunidade', 'Concorrência', 'reativacao'),

  -- OPORTUNIDADES: neutro
  ('oportunidade', 'Duplicada', 'neutro')
]);
