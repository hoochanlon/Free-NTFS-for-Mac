// One catalog request shared by all deferred page scripts.
window.NigateI18n = (async function () {
  'use strict';

  const script = document.currentScript;
  const url = script.src ? new URL('../i18n.json', script.src) : './assets/i18n.json';
  const auto = script.hasAttribute('data-auto-lang');
  const preferenceKey = 'nigate-language';

  function preferredLanguage(supported) {
    let saved;
    try { saved = localStorage.getItem(preferenceKey); } catch {}
    const explicit = new URLSearchParams(location.search).get('lang');
    const browser = navigator.languages?.length ? navigator.languages : [navigator.language];
    for (const value of [explicit, saved, ...browser]) {
      if (!value) continue;
      const tag = value.trim().replace(/_/g, '-').toLowerCase();
      const base = tag.split('-')[0];
      const exact = supported.find(code => code.toLowerCase() === tag);
      if (exact) return exact;
      const locale = base === 'zh'
        ? (/^zh-(hant|tw|hk|mo)\b/.test(tag) ? 'zh-TW' : 'zh-CN')
        : base;
      if (supported.includes(locale)) return locale;
    }
    return 'en';
  }

  // The homepage inlines this script before stylesheets and third-party scripts.
  // Route using its alternate links, without waiting for the catalog or the body.
  const pages = new Map();
  for (const link of document.querySelectorAll('link[rel="alternate"][hreflang]')) {
    if (link.hreflang === 'x-default') continue;
    const file = new URL(link.href).pathname.split('/').pop();
    pages.set(link.hreflang, file);
  }
  const isEntry = pages.size && /\/(?:index\.html|_preview\.html)?$/.test(location.pathname);
  const target = isEntry && pages.get(preferredLanguage([...pages.keys()]));
  // The Traditional Chinese alternate is the entry directory itself (no filename).
  if (target) location.replace(target + location.search + location.hash);

  // Bind the switcher once the body exists, even if the catalog is still loading.
  if (pages.size) document.addEventListener('DOMContentLoaded', () => {
    for (const link of document.querySelectorAll('.language-switcher a[href]')) {
      const file = link.pathname.split('/').pop().replace(/\.md$/, '.html');
      const name = file === 'README.html' || file === 'index.html' ? '' : file;
      const code = [...pages.keys()].find(key => pages.get(key) === name);
      if (!code) continue;
      link.href = name || `./?lang=${code}`;
      link.addEventListener('click', () => {
        try { localStorage.setItem(preferenceKey, code); } catch {}
      });
    }
  });

  async function loadCatalog() {
    try {
      const response = await fetch(url, { cache: 'no-cache', signal: AbortSignal.timeout(4000) });
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      const data = await response.json();
      if (!data?.en) throw new Error('Missing English fallback');
      return data;
    } catch (error) {
      // Keep controls and downloads usable even if the translation file is unavailable.
      console.warn('Cannot load Nigate translations:', error);
      return {};
    }
  }

  const catalog = target ? {} : await loadCatalog();
  const lang = auto ? preferredLanguage(Object.keys(catalog)) : document.documentElement.lang || 'en';

  function homeFor(code) {
    const readme = catalog[code]?.readme;
    if (!readme) return './';
    // The Traditional Chinese page doubles as the automatic entry point.
    return readme === 'README.md' ? `./?lang=${code}` : './' + readme.replace(/\.md$/, '.html');
  }

  const messages = catalog[lang] || {};
  const home = homeFor(lang);
  document.documentElement.lang = lang;

  function t(key, fallback) {
    const [section, name] = key.split('.');
    return messages[section]?.[name] || catalog.en?.[section]?.[name] || fallback || name;
  }

  // Asset overrides are specific to this locale; unlisted files use the originals.
  return { lang, home, t, assets: messages.assets || {}, redirecting: Boolean(target) };
})();
