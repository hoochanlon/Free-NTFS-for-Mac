// Both the standalone page and the player use the same release selection rules.
export async function showDownload(page, { home, t }, start = url => location.replace(url)) {
  const lite = new URLSearchParams(location.search).get('edition') === 'lite';
  const title = page.querySelector('h1');
  if (lite) {
    title.textContent = 'Nigate Lite for macOS';
    const icon = page.querySelector('#brand-icon');
    icon.alt = 'Nigate Lite app icon';
    icon.style.filter = 'hue-rotate(188deg) saturate(.88)';
  }
  document.title = title.textContent;
  const message = page.querySelector('#message');
  const file = page.querySelector('#file');
  const releaseLink = page.querySelector('#release');
  const websiteLink = page.querySelector('#website');
  const projectLink = page.querySelector('#project');
  message.textContent = t('download.loading', '…');
  releaseLink.textContent = t('download.release', releaseLink.textContent);
  page.querySelector('#website-label').textContent = t('download.website', websiteLink.textContent);
  websiteLink.href = home;
  page.querySelector('#project-label').textContent = t('download.project', projectLink.textContent);
  const nav = page.querySelector('.return-links');
  nav.setAttribute('aria-label', t('download.navigation', nav.getAttribute('aria-label')));

  const repo = 'hoochanlon/Free-NTFS-for-Mac';
  try {
    const response = await fetch(`https://api.github.com/repos/${repo}/releases/latest`, {
      cache: 'no-store',
      signal: AbortSignal.timeout(10000),
    });
    if (!response.ok) throw new Error(`GitHub HTTP ${response.status}`);
    const release = await response.json();
    if (release.draft || release.prerelease) throw new Error('Not a stable release');

    // Never substitute the other edition when only one DMG is available.
    const version = release.tag_name.replace(/^v/i, '');
    const expected = `Nigate${lite ? '-Lite' : ''}-${version}.dmg`;
    const dmg = release.assets.find(asset => asset.state === 'uploaded' && asset.name === expected);
    if (!dmg) {
      message.textContent = t(lite ? 'download.missingLite' : 'download.missingFull', `${expected} unavailable`);
      return;
    }
    if (!dmg.browser_download_url.startsWith(`https://github.com/${repo}/releases/download/`)) {
      throw new Error('Invalid download URL');
    }
    file.href = dmg.browser_download_url;
    page.querySelector('#file-name').textContent = dmg.name;
    file.hidden = false;
    message.textContent = t('download.ready', 'Download:');
    start(file.href);
  } catch {
    message.textContent = t('download.fallback', 'Download manually via GitHub Releases.');
  }
}

// Import only the download content and scoped styles, not a second document's
// scripts, theme or player. The standalone URL stays usable without this view.
async function loadTemplate(url) {
  const response = await fetch(url, { signal: AbortSignal.timeout(5000) });
  if (!response.ok) throw new Error(`Download page HTTP ${response.status}`);
  const html = new DOMParser().parseFromString(await response.text(), 'text/html');
  const style = html.getElementById('download-style');
  const page = html.getElementById('download-page');
  if (!style || !page) throw new Error('Missing download template');
  document.head.append(style);
  return page;
}

function plainClick(event) {
  return !event.defaultPrevented && event.button === 0 &&
    !event.metaKey && !event.ctrlKey && !event.shiftKey && !event.altKey;
}

export function bindDownloads(t, exitImmersive) {
  const content = document.querySelector('.markdown-body');
  const buttons = content?.querySelector('.download-buttons');
  if (!buttons) return;
  const endpoint = new URL('../../download.html', import.meta.url);
  const homeTitle = document.title;
  let template, page, trigger;
  let navigation = 0;

  function displayDownload() {
    exitImmersive();
    content.hidden = true;
    content.after(page);
    const heading = page.querySelector('h1');
    document.title = heading.textContent;
    heading.tabIndex = -1;
    heading.focus({ preventScroll: true });
  }

  // Back/Forward only restores a view. Never replay the download request or
  // let an earlier release lookup start a download after the user has left.
  window.addEventListener('popstate', event => {
    ++navigation;
    if (event.state?.nigateDownload && page) {
      displayDownload();
    } else if (page?.isConnected) {
      exitImmersive();
      page.querySelector('iframe')?.remove();
      page.remove();
      content.hidden = false;
      document.title = homeTitle;
      trigger.focus({ preventScroll: true });
    }
  });

  buttons.addEventListener('click', async event => {
    const link = event.target.closest('a[href]');
    if (!link || !plainClick(event) || link.target || link.hasAttribute('download')) return;
    if (link.origin !== endpoint.origin || link.pathname !== endpoint.pathname) return;
    event.preventDefault();
    const home = location.href;
    const request = ++navigation;
    try {
      template ??= loadTemplate(endpoint);
      const view = (await template).cloneNode(true);
      if (navigation !== request) return;
      trigger = link;
      page = view;
      page.querySelector('#website').addEventListener('click', event => {
        if (!plainClick(event)) return;
        event.preventDefault();
        history.back();
      });
      for (const anchor of page.querySelectorAll('#file, #release, #project')) {
        anchor.target = '_blank';
        anchor.rel = 'noopener';
      }
      history.pushState({ nigateDownload: true }, '', link.href);
      showDownload(view, { t, home }, url => {
        // Don't navigate the playing tab even if GitHub returns an error page.
        if (navigation !== request || !view.isConnected) return;
        const transfer = document.createElement('iframe');
        transfer.hidden = true;
        transfer.src = url;
        view.append(transfer);
      });
      displayDownload();
      window.scrollTo(0, 0);
    } catch {
      if (navigation !== request) return;
      template = null;
      location.assign(link.href);
    }
  });
}
