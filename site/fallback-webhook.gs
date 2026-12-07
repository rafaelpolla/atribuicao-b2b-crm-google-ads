/**
 * Webhook de contingência (Google Apps Script, implantado como app da web).
 * Recebe a cópia do formulário via Beacon API e grava numa planilha, para
 * nenhum lead se perder caso o envio ao CRM falhe.
 *
 * - A aba é escolhida pelo parâmetro "aba" (uma por site/formulário).
 * - As colunas são casadas pelo cabeçalho: novas colunas não exigem mudar o código.
 * Nomes de campos são ilustrativos.
 */
var HEADERS = [
  'Data/Hora', 'Nome', 'Sobrenome', 'E-mail', 'Celular', 'Empresa', 'CNPJ',
  'UTM Source', 'UTM Medium', 'UTM Campaign', 'UTM Term', 'UTM Content',
  'GCLID', 'Origem do Lead', 'Tipo de Entrada', 'URL de Conversão', 'UF'
];

// cabeçalho da planilha (minúsculo) -> "name" do campo no formulário
var LABEL_TO_PARAM = {
  'nome': 'first_name',
  'sobrenome': 'last_name',
  'e-mail': 'email',
  'celular': 'mobile',
  'empresa': 'company',
  'cnpj': 'crm_cnpj',
  'utm source': 'crm_utm_source',
  'utm medium': 'crm_utm_medium',
  'utm campaign': 'crm_utm_campaign',
  'utm term': 'crm_utm_term',
  'utm content': 'crm_utm_content',
  'gclid': 'crm_gclid',
  'origem do lead': 'lead_source',
  'tipo de entrada': 'crm_tipo_entrada',
  'url de conversão': 'crm_conversion_url',
  'uf': 'crm_uf'
};

function doPost(e) {
  try {
    var ss = SpreadsheetApp.getActiveSpreadsheet();
    var tab = (e.parameter && e.parameter.aba) || 'leads_site';
    var sheet = ss.getSheetByName(tab) || ss.insertSheet(tab);

    if (sheet.getLastColumn() === 0) sheet.appendRow(HEADERS);

    var headers = sheet.getRange(1, 1, 1, sheet.getLastColumn()).getValues()[0];
    var row = headers.map(function (h) {
      var key = String(h).trim().toLowerCase();
      if (key === 'data/hora') return new Date();
      var param = LABEL_TO_PARAM[key];
      return param ? (e.parameter[param] || '') : '';
    });

    sheet.appendRow(row);
    return json({ status: 'success', aba: tab });
  } catch (err) {
    return json({ status: 'error', message: String(err) });
  }
}

function json(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}
