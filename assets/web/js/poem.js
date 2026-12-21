(async function () {
  'use strict';

  const section = document.getElementById('poems');
  const script = document.currentScript;
  const files = JSON.parse(script.dataset.poems || '[]');
  if (!section || !files.length) return;

  const { t } = await window.NigateI18n;
  section.innerHTML = `
    <h2 id="poems-heading"></h2>
    <article aria-labelledby="poem-title">
      <h3 id="poem-title" aria-live="polite"></h3>
      <div id="poem-text"></div>
      <button type="button" class="poem-toggle" aria-controls="poem-text" hidden></button>
      <button type="button" class="poem-retry" hidden></button>
    </article>
    <div class="poem-nav" hidden>
      <button type="button" class="poem-prev"></button>
      <span></span>
      <button type="button" class="poem-next"></button>
    </div>`;
  const title = section.querySelector('#poem-title');
  const text = section.querySelector('#poem-text');
  const toggle = section.querySelector('.poem-toggle');
  const retry = section.querySelector('.poem-retry');
  const nav = section.querySelector('.poem-nav');
  section.querySelector('h2').textContent = t('poems.heading', 'Modern Poetry');
  retry.textContent = t('poems.retry', 'Could not load the poem. Try again');

  // Count verse lines, not blank lines separating stanzas.
  const previewLength = 4;
  let index = 0;
  let lines = [];
  let request;

  function render(expanded) {
    let count = 0;
    const end = lines.findIndex(line => line.trim() && ++count > previewLength);
    const visible = !expanded && end !== -1 ? lines.slice(0, end) : lines;
    const stanzas = visible.join('\n').trimEnd().split(/\n(?:[ \t]*\n)+/);
    text.replaceChildren(...stanzas.map(stanza => {
      const p = document.createElement('p');
      p.textContent = stanza;
      return p;
    }));
    toggle.hidden = end === -1;
    toggle.setAttribute('aria-expanded', String(expanded));
    toggle.textContent = expanded ? t('poems.collapse', 'Show less') : t('poems.expand', 'Read full poem');
  }

  async function show(nextIndex) {
    index = (nextIndex + files.length) % files.length;
    const file = files[index];
    title.textContent = file.slice(0, -4);
    nav.querySelector('span').textContent = `${index + 1} / ${files.length}`;
    toggle.hidden = retry.hidden = true;
    text.textContent = t('poems.loading', 'Loading poem…');
    request?.abort();
    const controller = new AbortController();
    request = controller;
    try {
      const url = new URL('../poems/' + encodeURIComponent(file), script.src);
      const response = await fetch(url, { signal: controller.signal });
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      const poem = await response.text();
      if (controller.signal.aborted) return;
      if (!poem.trim()) throw new Error('Empty poem');
      lines = poem.replace(/\r\n?/g, '\n').split('\n');
      render(false);
    } catch (error) {
      if (controller.signal.aborted) return;
      text.textContent = '';
      retry.hidden = false;
      console.warn('Cannot load poem:', file, error);
    }
  }

  toggle.addEventListener('click', () => {
    const expand = toggle.getAttribute('aria-expanded') !== 'true';
    render(expand);
    if (expand || title.getBoundingClientRect().top < 0) section.scrollIntoView();
  });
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
  section.hidden = false;
  await show(0);
  if (location.hash === '#poems') section.scrollIntoView();
})();
