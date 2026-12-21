// One catalog request shared by all deferred page scripts.
window.NigateI18n = (async function () {
  'use strict';

  const script = document.currentScript;
  const url = new URL('../i18n.json', script.src);
  const requested = script.hasAttribute('data-auto-lang')
    ? new URLSearchParams(location.search).get('lang') || navigator.language
    : document.documentElement.lang || navigator.language;

  function resolveLanguage(catalog) {
    const tag = requested.trim().replace(/_/g, '-').toLowerCase();
    const base = tag.split('-')[0];
    const supported = Object.keys(catalog);
    const exact = supported.find(code => code.toLowerCase() === tag);
    if (exact) return exact;
    if (base === 'zh') return /^zh-(hant|tw|hk|mo)\b/.test(tag) ? 'zh-TW' : 'zh-CN';
    return supported.find(code => code.toLowerCase() === base) || 'en';
  }

  let catalog = {};
  try {
    const response = await fetch(url, { cache: 'no-cache', signal: AbortSignal.timeout(4000) });
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    const data = await response.json();
    if (!data?.en) throw new Error('Missing English fallback');
    catalog = data;
  } catch (error) {
    // Keep controls and downloads usable even if the translation file is unavailable.
    console.warn('Cannot load Nigate translations:', error);
  }

  const lang = resolveLanguage(catalog);
  const messages = catalog[lang] || {};
  const readme = messages.readme;
  const home = !readme || readme === 'README.md' ? './' : './' + readme.replace(/\.md$/, '.html');
  document.documentElement.lang = lang;

  function t(key, fallback) {
    const [section, name] = key.split('.');
    return messages[section]?.[name] || catalog.en?.[section]?.[name] || fallback || name;
  }

  // Asset overrides are specific to this locale; unlisted files use the originals.
  return { lang, home, t, assets: messages.assets || {} };
})();
