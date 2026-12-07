**[Português](../operacao.md)** · **English**

# Operations

## Creation order (BigQuery)
1. `sql/customer-match/00_base_contatos.sql`
2. `sql/customer-match/01_ref_classificacao_motivos.sql`
3. `sql/customer-match/02_motivos_pessoa.sql`
4. List views (`03` to `06`)
5. Offline conversion views (`sql/conversoes-offline/01` and `02`)

## Google Ads Data Manager setup
- **Offline conversions:** one connection per view, mapping `transaction_id`, `gclid`, `email`, `phone_number`, `first_name`, `last_name`, `conversion_time` and, for the sale, `conversion_value` and `currency`. Daily import.
- **Customer Match:** one connection per list, stating that the data is **not** hashed. `country_code` exists in the views but is not mapped: mapping it requires sending first name, last name and postal code.

## Permissions
The service accounts used by Data Manager need the **BigQuery Data Viewer** role across the whole chain: marts, base view, reason table, per-person view and each connected view. Without it, the connection fails.

## Routines
| Routine | Frequency | Action |
|---|---|---|
| Unclassified reasons | Monthly | Run check B in `99_checagens.sql`. If a new reason appears, add it to `01_ref_classificacao_motivos.sql` and recreate `01` to `04`. |
| Class sizes | Monthly | Check A; sudden swings point to a process change in the CRM. |
| Import diagnostics | Weekly | Review rejected rows and match rate in Data Manager. |
