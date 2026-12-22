// One catalog request shared by all deferred page scripts.
window.NigateI18n = (async function () {
  'use strict';

  const script = document.currentScript;
  const url = new URL('../i18n.json', script.src);
  const auto = script.hasAttribute('data-auto-lang');
  const switcher = document.querySelector('.language-switcher');
  const isEntry = switcher && /\/(?:index\.html|_preview\.html)?$/.test(location.pathname);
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

  const supported = Object.keys(catalog);
  const preferred = auto || isEntry ? preferredLanguage(supported) : null;
  const lang = auto ? preferred : document.documentElement.lang || 'en';

  function homeFor(code) {
    const readme = catalog[code]?.readme;
    if (!readme) return './';
    // The Traditional Chinese page doubles as the automatic entry point.
    return readme === 'README.md' ? `./?lang=${code}` : './' + readme.replace(/\.md$/, '.html');
  }

  if (isEntry && preferred !== lang && catalog[preferred]?.readme) {
    const target = new URL(homeFor(preferred), location.href);
    target.search = location.search;
    target.hash = location.hash;
    location.replace(target.href);
  }

  // Only a deliberate selection, not a shared link, changes the saved preference.
  for (const link of switcher?.querySelectorAll('a[href]') || []) {
    const file = link.pathname.split('/').pop().replace(/\.html$/, '.md');
    const readme = !file || file === 'index.md' ? 'README.md' : file;
    const code = supported.find(key => catalog[key].readme === readme);
    if (!code) continue;
    link.href = homeFor(code);
    link.addEventListener('click', () => {
      try { localStorage.setItem(preferenceKey, code); } catch {}
    });
  }

  const messages = catalog[lang] || {};
  const home = homeFor(lang);
  document.documentElement.lang = lang;

  function t(key, fallback) {
    const [section, name] = key.split('.');
    return messages[section]?.[name] || catalog.en?.[section]?.[name] || fallback || name;
  }

  // Asset overrides are specific to this locale; unlisted files use the originals.
  return { lang, home, t, assets: messages.assets || {} };
})();
