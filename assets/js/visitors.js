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
  const key = 'nigate-visit';
  const idleLimit = 30 * 60 * 1000;
  const isReload = performance.getEntriesByType('navigation')[0]?.type === 'reload';

  function validTotals(record) {
    return Number.isSafeInteger(record?.visitors) && record.visitors > 0 &&
      Number.isSafeInteger(record.views) && record.views >= record.visitors;
  }

  async function countVisit() {
    // The provider increments on every POST, even when we just want to read.
    let storage;
    try { storage = window.localStorage; } catch { storage = window.sessionStorage; }
    let last;
    try { last = JSON.parse(storage.getItem(key)); } catch {}
    const now = Date.now();
    const age = now - last?.time;
    if (validTotals(last) && (isReload || (age >= 0 && age < idleLimit))) {
      last.time = now;
      storage.setItem(key, JSON.stringify(last));
      return last;
    }

    // Reserve the visit before sending: a reload may interrupt the response.
    // A short expiry allows recovery after a failed request.
    if (last?.pending && age >= 0 && age < 10000) throw new Error('Visit pending');
    storage.setItem(key, JSON.stringify({ time: now, pending: true }));
    const response = await fetch('https://cdn.busuanzi.cc/api.php', {
      method: 'POST',
      body: JSON.stringify({ url }),
      credentials: 'omit',
      referrerPolicy: 'no-referrer',
      signal: AbortSignal.timeout(5000),
    });
    if (!response.ok) throw new Error(`Counter HTTP ${response.status}`);
    const { busuanzi_page_uv: visitors, busuanzi_page_pv: views } = await response.json();
    const totals = { time: now, visitors, views };
    if (!validTotals(totals)) throw new Error('Invalid visit totals');
    // Direct downloads share this visit even though they have no counter UI.
    storage.setItem(key, JSON.stringify(totals));
    return totals;
  }

  function metric(label, count) {
    const item = document.createElement('div');
    item.className = 'visit-stat';
    const value = document.createElement('strong');
    value.textContent = count.toLocaleString(lang);
    item.append(label + ' ', value);
    return item;
  }

  try {
    // Serialize the initial check and POST across simultaneously opened tabs.
    const { visitors, views } = navigator.locks
      ? await navigator.locks.request(key, countVisit)
      : await countVisit();
    if (!counter) return;
    const stats = document.createElement('div');
    stats.className = 'visit-stats';
    stats.append(
      metric(t('visits.visitors', 'Unique visitors'), visitors),
      metric(t('visits.views', 'Visits'), views),
    );
    counter.replaceChildren(stats);
  } catch {
    if (counter) counter.textContent = t('visits.unavailable', 'Visitor statistics temporarily unavailable');
  }
})();
