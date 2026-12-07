/**
 * Captura e persistência de atribuição (UTM + GCLID) para formulários Web-to-Lead
 * ---------------------------------------------------------------------------
 * Versão de portfólio, anonimizada. Domínios, IDs de campos do CRM e
 * endpoints são exemplos e devem ser trocados pelos reais.
 *
 * O que faz:
 *  1. Lê UTMs e GCLID da URL e, SOMENTE COM CONSENTIMENTO, grava em cookies
 *     first-party de domínio amplo (30 dias), para o primeiro contato
 *     sobreviver à navegação entre páginas, sessões e subdomínios.
 *     Sem consentimento, os valores ficam só em memória na página atual e
 *     nada é gravado no navegador. Se a pessoa aceitar depois, o banner chama
 *     window.onAttributionConsent() e os valores da página são persistidos.
 *  2. Prioriza o GCLID: se existe, a origem é mídia paga do Google Ads.
 *     Sem UTM e vindo de um buscador, a origem é orgânica.
 *  3. Decora links para os outros domínios da empresa, levando os parâmetros.
 *  4. Ao copiar a URL, inclui os parâmetros (atribuição no compartilhamento).
 *  5. Preenche os campos ocultos do formulário (UTMs, GCLID, origem do lead,
 *     URL de conversão) antes do envio ao CRM.
 *  6. No envio, publica os dados do usuário no dataLayer para as conversões
 *     otimizadas do Google Ads (o hash é feito pelo Google/GTM).
 *
 * Pré-requisito: Consent Mode v2 com estado padrão "denied" declarado no
 * <head> antes do GTM, atualizado pelo banner de cookies.
 */
(function () {
  'use strict';

  // ---------- Configuração (exemplos) ----------
  var CONFIG = {
    cookieDomain: '.example.com',               // domínio principal
    crossDomains: ['example.com', 'example.net'],
    cookieDays: 30,
    // cookie gravado pelo banner de consentimento ('granted' ou 'denied')
    consentCookie: 'consent_choice',
    params: ['utm_source', 'utm_medium', 'utm_campaign', 'utm_term', 'utm_content', 'gclid'],
    // id do campo oculto no formulário do CRM para cada parâmetro
    fieldMap: {
      utm_source:   'crm_utm_source',
      utm_medium:   'crm_utm_medium',
      utm_campaign: 'crm_utm_campaign',
      utm_term:     'crm_utm_term',
      utm_content:  'crm_utm_content',
      gclid:        'crm_gclid'
    },
    leadSourceField: 'lead_source',
    conversionUrlField: 'crm_conversion_url',
    // utm_source normalizada -> valor da picklist "Origem do lead" no CRM
    leadSourceMap: {
      google_ads: 'Google Ads',
      google: 'Site orgânico',
      linkedin_ads: 'LinkedIn Ads',
      linkedin: 'LinkedIn Ads',
      linkedin_organico: 'LinkedIn orgânico',
      meta_ads: 'Meta Ads',
      facebook: 'Meta Ads',
      instagram: 'Meta Ads'
    },
    defaultLeadSource: 'Site orgânico',
    // origens definidas no próprio HTML que o script não deve sobrescrever
    protectedLeadSources: ['Indicação de parceiro']
  };

  // ---------- Cookies ----------
  function setCookie(name, value, days) {
    var d = new Date();
    d.setTime(d.getTime() + days * 864e5);
    var onDomain = location.hostname.indexOf(CONFIG.cookieDomain.replace(/^\./, '')) !== -1;
    document.cookie = name + '=' + encodeURIComponent(value) +
      ';expires=' + d.toUTCString() + ';path=/' +
      (onDomain ? ';domain=' + CONFIG.cookieDomain : '') + ';SameSite=Lax';
  }

  function getCookie(name) {
    var parts = document.cookie.split(';');
    for (var i = 0; i < parts.length; i++) {
      var c = parts[i].trim();
      if (c.indexOf(name + '=') === 0) return decodeURIComponent(c.substring(name.length + 1));
    }
    return null;
  }

  function hasConsent() {
    return getCookie(CONFIG.consentCookie) === 'granted';
  }

  // ---------- 1. Captura ----------
  var url = new URLSearchParams(location.search);
  var attribution = {};
  var fromUrl = {}; // parâmetros desta página, que podem ser persistidos após o aceite

  CONFIG.params.forEach(function (p) {
    if (url.has(p)) {
      attribution[p] = fromUrl[p] = url.get(p);
    } else if (hasConsent()) {
      var saved = getCookie(p);
      if (saved) attribution[p] = saved;
    }
  });

  // ---------- 2. Regras de origem ----------
  if (attribution.gclid) {
    attribution.utm_source = fromUrl.utm_source = 'google_ads';
    attribution.utm_medium = fromUrl.utm_medium = 'cpc';
  } else if (!attribution.utm_campaign && !attribution.utm_source && /google\./i.test(document.referrer)) {
    attribution.utm_source = fromUrl.utm_source = 'google';
    attribution.utm_medium = fromUrl.utm_medium = 'organic';
  }

  // ---------- Persistência condicionada ao consentimento ----------
  function persist() {
    Object.keys(fromUrl).forEach(function (k) {
      setCookie(k, fromUrl[k], CONFIG.cookieDays);
    });
  }
  if (hasConsent()) persist();

  // o banner chama esta função quando a pessoa clica em "Aceitar"
  window.onAttributionConsent = function () {
    persist();
    decorateLinks();
  };

  function queryString() {
    return Object.keys(attribution)
      .filter(function (k) { return attribution[k]; })
      .map(function (k) { return k + '=' + encodeURIComponent(attribution[k]); })
      .join('&');
  }

  function isCompanyDomain(href) {
    return CONFIG.crossDomains.some(function (d) { return href.indexOf(d) !== -1; });
  }

  // ---------- 3. Links cross-domain ----------
  function decorateLinks() {
    var links = document.getElementsByTagName('a');
    for (var i = 0; i < links.length; i++) {
      var href = links[i].href;
      if (!href || !isCompanyDomain(href) || href.indexOf(location.hostname) !== -1) continue;
      try {
        var u = new URL(href);
        Object.keys(attribution).forEach(function (k) {
          if (attribution[k]) u.searchParams.set(k, attribution[k]);
        });
        links[i].href = u.toString();
      } catch (e) { /* link inválido: ignora */ }
    }
  }

  // ---------- 4. Copiar URL com atribuição ----------
  document.addEventListener('copy', function (e) {
    var sel = String(window.getSelection());
    var qs = queryString();
    if (qs && (!sel || isCompanyDomain(sel))) {
      e.clipboardData.setData('text/plain', location.href.split('?')[0] + '?' + qs);
      e.preventDefault();
    }
  });

  // ---------- 5. Campos ocultos do formulário ----------
  function byIdOrName(id) {
    return document.getElementById(id) || document.querySelector('[name="' + id + '"]');
  }

  function fillForm() {
    Object.keys(CONFIG.fieldMap).forEach(function (p) {
      var el = byIdOrName(CONFIG.fieldMap[p]);
      if (el && attribution[p]) el.value = attribution[p];
    });

    var ls = byIdOrName(CONFIG.leadSourceField);
    if (ls && CONFIG.protectedLeadSources.indexOf(ls.value) === -1) {
      var key = (attribution.utm_source || '').toLowerCase().replace(/-/g, '_');
      ls.value = attribution.gclid ? CONFIG.leadSourceMap.google_ads
        : (CONFIG.leadSourceMap[key] || CONFIG.defaultLeadSource);
    }

    var conv = byIdOrName(CONFIG.conversionUrlField);
    if (conv && !conv.value) conv.value = location.href;
  }

  // ---------- 6. Dados do usuário para conversões otimizadas ----------
  window.pushUserData = function (form) {
    function val(name) {
      var el = form.querySelector('[name="' + name + '"]');
      return el ? el.value.trim() : '';
    }
    var phone = val('mobile').replace(/\D/g, '');
    window.dataLayer = window.dataLayer || [];
    window.dataLayer.push({
      event: 'lead_form_submit',
      form_location: location.pathname,
      user_data: {
        email: val('email').toLowerCase(),
        phone_number: phone ? '+55' + phone : '',
        address: { first_name: val('first_name').toLowerCase(), last_name: val('last_name').toLowerCase() }
      }
    });
  };

  function init() { decorateLinks(); fillForm(); }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
  else init();
})();
