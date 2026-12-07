**Português** · **[English](en/operations.md)**

# Operação

## Ordem de criação (BigQuery)
1. `sql/customer-match/00_base_contatos.sql`
2. `sql/customer-match/01_ref_classificacao_motivos.sql`
3. `sql/customer-match/02_motivos_pessoa.sql`
4. Views de listas (`03` a `06`)
5. Views de conversões offline (`sql/conversoes-offline/01` e `02`)

## Configuração no Google Ads Data Manager
- **Conversões offline:** uma conexão por view, mapeando `transaction_id`, `gclid`, `email`, `phone_number`, `first_name`, `last_name`, `conversion_time` e, na venda, `conversion_value` e `currency`. Importação diária.
- **Customer Match:** uma conexão por lista, informando que os dados **não** estão em hash. `country_code` existe nas views, mas não é mapeado: mapeá-lo obriga a enviar nome, sobrenome e CEP.

## Permissões
As contas de serviço usadas pelo Data Manager precisam do papel **Leitor de dados do BigQuery** em toda a cadeia: marts, base, tabela de motivos, view por pessoa e cada view conectada. Sem isso, a conexão falha.

## Rotinas
| Rotina | Frequência | Ação |
|---|---|---|
| Motivos sem classificação | Mensal | Rodar a checagem B de `99_checagens.sql`. Se houver motivo novo, incluir em `01_ref_classificacao_motivos.sql` e recriar `01` a `04`. |
| Tamanho das classes | Mensal | Checagem A; variações bruscas indicam mudança de processo no CRM. |
| Diagnóstico de importação | Semanal | Conferir no Data Manager linhas rejeitadas e taxa de correspondência. |
