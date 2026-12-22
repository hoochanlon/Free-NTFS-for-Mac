(async function () {
  'use strict';

  const script = document.currentScript;
  const files = JSON.parse(script.dataset.poems || '[]');
  const home = document.getElementById('nigate-home');
  const reader = document.getElementById('poems');
  if (!home || !reader || !files.length) return;

  const { lang, t, assets } = await window.NigateI18n;
  const toolbar = document.querySelector('.theme-toggle-wrap');
  if (!toolbar) return;

  const homeTitle = document.title;
  const heading = t('poems.heading', 'Modern Poetry');
  const toggle = document.createElement('button');
  toggle.type = 'button';
  toggle.className = 'poems-open';
  toggle.setAttribute('aria-label', heading);
  toggle.setAttribute('aria-controls', reader.id);
  toggle.innerHTML = `
    <svg aria-hidden="true" width="1em" height="1em" viewBox="0 0 24 24" fill="none"
         stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">
      <path d="M12 6C9 4 5.5 3.5 2 4.5v14C5.5 17.5 9 18 12 20c3-2 6.5-2.5 10-1.5v-14C18.5 3.5 15 4 12 6Zm0 0v14"/>
    </svg>`;
  toolbar.prepend(toggle);

  reader.innerHTML = `
    <h1 id="poems-heading" tabindex="-1"></h1>
    <article aria-labelledby="poem-title">
      <h2 id="poem-title" aria-live="polite"></h2>
      <div id="poem-text"></div>
      <button type="button" class="poem-retry" hidden></button>
    </article>
    <div class="poem-nav" hidden>
      <button type="button" class="poem-prev"></button>
      <span></span>
      <button type="button" class="poem-next"></button>
    </div>`;
  const headingElement = reader.querySelector('h1');
  const title = reader.querySelector('#poem-title');
  const text = reader.querySelector('#poem-text');
  const retry = reader.querySelector('.poem-retry');
  const nav = reader.querySelector('.poem-nav');
  headingElement.textContent = heading;
  retry.textContent = t('poems.retry', 'Could not load the poem. Try again');

  let index = 0;
  let request;
  async function show(nextIndex) {
    index = (nextIndex + files.length) % files.length;
    // Match the same scene across translations using the original filename.
    reader.dataset.poem = files[index];
    const translation = assets.poems?.[files[index]];
    const file = translation || files[index];
    title.textContent = file.slice(0, -4);
    nav.querySelector('span').textContent = `${index + 1} / ${files.length}`;
    retry.hidden = true;
    text.textContent = t('poems.loading', 'Loading poem…');
    window.scrollTo(0, 0);
    request?.abort();
    const controller = new AbortController();
    request = controller;
    try {
      const folder = translation ? `../poems/${lang}/` : '../poems/';
      const url = new URL(folder + encodeURIComponent(file), script.src);
      const response = await fetch(url, { signal: controller.signal });
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      const poem = await response.text();
      if (controller.signal.aborted) return;
      if (!poem.trim()) throw new Error('Empty poem');
      const stanzas = poem.replace(/\r\n?/g, '\n').trimEnd().split(/\n(?:[ \t]*\n)+/);
      text.replaceChildren(...stanzas.map(stanza => {
        const p = document.createElement('p');
        p.textContent = stanza;
        return p;
      }));
    } catch (error) {
      if (controller.signal.aborted) return;
      text.textContent = '';
      retry.hidden = false;
      console.warn('Cannot load poem:', file, error);
    }
  }

  retry.addEventListener('click', () => show(index));
  if (files.length > 1) {
    const prev = nav.querySelector('.poem-prev');
    const next = nav.querySelector('.poem-next');
    prev.textContent = '‹ ' + t('poems.previous', 'Previous poem');
    next.textContent = t('poems.next', 'Next poem') + ' ›';
    prev.addEventListener('click', () => show(index - 1));
    next.addEventListener('click', () => show(index + 1));
    nav.hidden = false;
  }

  // Keep the player and wallpaper mounted while switching between the two pages.
  let homeScroll = 0;
  function syncPage() {
    const reading = location.hash === '#poems';
    toggle.setAttribute('aria-expanded', String(reading));
    if (document.documentElement.dataset.tooltips !== 'false') {
      toggle.title = reading ? t('poems.back', 'Back to homepage') : heading;
    }
    if (reading === !reader.hidden) return;
    home.hidden = reading;
    reader.hidden = !reading;
    document.title = reading ? `${heading} · ${homeTitle}` : homeTitle;
    if (reading) {
      if (document.activeElement !== toggle) headingElement.focus({ preventScroll: true });
      show(index);
    } else {
      request?.abort();
      toggle.focus({ preventScroll: true });
      window.scrollTo(0, homeScroll);
    }
  }

  toggle.addEventListener('click', () => {
    if (reader.hidden) {
      homeScroll = window.scrollY;
      history.pushState({ fromNigateHome: true }, '', '#poems');
    } else if (history.state?.fromNigateHome) {
      history.back();
      return; // hashchange will sync the page after navigation.
    } else {
      // A shared #poems link has no homepage entry to go back to.
      history.replaceState(null, '', location.pathname + location.search);
    }
    syncPage();
  });
  window.addEventListener('hashchange', syncPage);
  syncPage();
})();
