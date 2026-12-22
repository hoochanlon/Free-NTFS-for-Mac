(async function () {
  'use strict';

  // Use one page key for all translations and direct downloads. Site totals
  // would also include unrelated projects on the same github.io host.
  const url = 'https://hoochanlon.github.io/Free-NTFS-for-Mac/';
  if (new URL('./', location.href).href !== url) return;
  if (navigator.webdriver || /bot\b|crawler|spider|preview/i.test(navigator.userAgent)) return;

  const { redirecting, lang, t } = await window.NigateI18n;
  if (redirecting) return;
  if (document.hidden) {
    await new Promise(resolve => document.addEventListener('visibilitychange', resolve, { once: true }));
  }

  const counter = document.getElementById('visit-counts');
  if (counter) counter.textContent = `${t('visits.visitors', 'Unique visitors')} … · ${t('visits.views', 'Page views')} …`;

  try {
    // The provider's embed also sends document.referrer and the entire URL.
    const response = await fetch('https://cdn.busuanzi.cc/api.php', {
      method: 'POST',
      body: JSON.stringify({ url }),
      credentials: 'omit',
      referrerPolicy: 'no-referrer',
      signal: AbortSignal.timeout(5000),
    });
    if (!counter) return;
    if (!response.ok) throw new Error(`Counter HTTP ${response.status}`);
    const { busuanzi_page_uv: visitors, busuanzi_page_pv: views } = await response.json();
    if (!Number.isSafeInteger(visitors) || !Number.isSafeInteger(views) || visitors < 1 || views < visitors) {
      throw new Error('Invalid visit totals');
    }

    counter.textContent = `${t('visits.visitors', 'Unique visitors')} ${visitors.toLocaleString(lang)} · ` +
      `${t('visits.views', 'Page views')} ${views.toLocaleString(lang)}`;
  } catch {
    if (counter) counter.textContent = t('visits.unavailable', 'Visitor statistics temporarily unavailable');
  }
})();
