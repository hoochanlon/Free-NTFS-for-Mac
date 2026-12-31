/* 夜间模式和壁纸共用右上角的工具栏。 */
const themeScript = document.currentScript;
const wallpaperKey = 'nigate-wallpaper';

// 每个文档只选一次。随机和指定模式不读写访客手动保存的偏好。
function initialWallpaper(choices, start) {
  if (start?.mode === 'random') {
    return choices[Math.floor(Math.random() * choices.length)].file;
  }
  let file;
  if (start?.mode === 'fixed') {
    file = start.file;
  } else {
    try { file = localStorage.getItem(wallpaperKey); } catch {}
  }
  return choices.find(item => item.file === file)?.file || choices[0].file;
}

window.NigateI18n.then(function ({ t, assets }) {
  var KEY = 'nigate-theme';

  function isDark() {
    return document.documentElement.getAttribute('data-theme') === 'dark';
  }

  function currentTheme() {
    try {
      var saved = localStorage.getItem(KEY);
      if (saved === 'dark' || saved === 'light') return saved;
    } catch (err) {}
    return window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';
  }

  function syncButton(button, theme) {
    var dark = theme === 'dark';
    button.classList.toggle('theme-toggle--toggled', dark);
    button.setAttribute('aria-label', t(dark ? 'theme.toLight' : 'theme.toDark'));
  }

  function apply(theme, button) {
    document.documentElement.setAttribute('data-theme', theme);
    try {
      localStorage.setItem(KEY, theme);
    } catch (err) {}
    if (button) syncButton(button, theme);
  }

  function reducedMotion() {
    return window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  }

  function toggle(event, button) {
    var next = isDark() ? 'light' : 'dark';
    var paint = function () {
      apply(next, button);
    };

    if (reducedMotion() || typeof document.startViewTransition !== 'function') {
      paint();
      return;
    }

    var x = event.clientX;
    var y = event.clientY;
    if (!x && !y) {
      var box = button.getBoundingClientRect();
      x = box.left + box.width / 2;
      y = box.top + box.height / 2;
    }
    var radius = Math.hypot(
      Math.max(x, innerWidth - x),
      Math.max(y, innerHeight - y)
    );

    var transition = document.startViewTransition(paint);
    transition.ready
      .then(function () {
        document.documentElement.animate(
          {
            clipPath: [
              'circle(0px at ' + x + 'px ' + y + 'px)',
              'circle(' + radius + 'px at ' + x + 'px ' + y + 'px)'
            ]
          },
          {
            duration: 480,
            easing: 'ease-in-out',
            pseudoElement: '::view-transition-new(root)'
          }
        );
      })
      .catch(function () {});
  }

  // 只接受站点配置中列出的壁纸，旧版保存的其他图片自动回到默认值。
  function mountWallpapers(wrap) {
    const choices = JSON.parse(themeScript.dataset.wallpapers || '[]');
    if (!choices?.length) return;
    const root = document.documentElement;
    const defaultFile = choices[0].file;
    const base = new URL('../wallpapers/', themeScript.src);
    const url = file => new URL(encodeURIComponent(file), base).href;
    const start = JSON.parse(themeScript.dataset.wallpaperStart || 'null');
    const initialFile = initialWallpaper(choices, start);

    // 独立下载页不挂载工具栏，图片加载成功后再替换背景。
    if (!wrap) {
      const image = new Image();
      image.onload = () => {
        root.style.setProperty('--wallpaper', `url("${image.src}")`);
        root.dataset.wallpaper = initialFile === defaultFile ? 'default' : initialFile;
        root.dataset.wallpaperTone = initialFile === defaultFile ? 'light' : 'dark';
      };
      image.src = url(initialFile);
      return;
    }
    let layer;

    function iconButton(className) {
      const button = document.createElement('button');
      button.type = 'button';
      button.className = className;
      button.innerHTML = `<svg aria-hidden="true" width="1em" height="1em" viewBox="0 0 24 24"
        fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path/></svg>`;
      return button;
    }

    const focus = iconButton('wallpaper-focus');
    const toggle = iconButton('wallpaper-reset');
    toggle.setAttribute('aria-label', t('wallpaper.choose'));
    toggle.querySelector('path').setAttribute('d',
      'M5 3h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2ZM3 17l5-5 4 4 5-6 4 5M10 8a1.5 1.5 0 1 1-3 0 1.5 1.5 0 1 1 3 0');
    const picker = document.createElement('div');
    picker.id = picker.className = 'wallpaper-picker';
    picker.hidden = true;
    picker.setAttribute('role', 'group');
    picker.setAttribute('aria-label', t('wallpaper.choose'));
    toggle.setAttribute('aria-controls', picker.id);
    toggle.setAttribute('aria-expanded', 'false');
    wrap.prepend(focus, toggle, picker);

    function setImmersive(active) {
      root.classList.toggle('is-immersive', active);
      focus.setAttribute('aria-label', t(active ? 'wallpaper.exitFocus' : 'wallpaper.enterFocus'));
      focus.querySelector('path').setAttribute('d', active
        ? 'M3 8h5V3m8 0v5h5m0 8h-5v5m-8 0v-5H3'
        : 'M3 8V3h5m8 0h5v5m0 8v5h-5m-8 0H3v-5');
      document.dispatchEvent(new CustomEvent('nigate:immersive', { detail: active }));
    }

    function select(file) {
      const isDefault = file === defaultFile;
      const name = isDefault ? 'default' : file;
      if (layer?.dataset.scene === name) return;
      focus.hidden = isDefault;
      if (isDefault && root.classList.contains('is-immersive')) setImmersive(false);
      root.dataset.wallpaper = name;
      root.dataset.wallpaperTone = isDefault ? 'light' : 'dark';
      const previous = layer;
      const next = document.createElement('div');
      next.className = 'page-wallpaper';
      next.dataset.scene = name;
      next.style.backgroundImage = `url("${url(file)}")`;
      if (previous) next.classList.add('page-wallpaper--next');
      document.body.appendChild(next);
      layer = next;
      if (!previous) return;
      requestAnimationFrame(() => next.classList.add('is-visible'));
      window.setTimeout(() => {
        previous.remove();
        next.classList.remove('page-wallpaper--next');
      }, 760);
    }

    function showPicker(open) {
      if (open && !picker.childElementCount) {
        for (const { file, name } of choices) {
          const button = document.createElement('button');
          button.type = 'button';
          button.value = file;
          const image = document.createElement('img');
          image.alt = '';
          image.loading = 'lazy';
          image.src = url(file);
          button.append(image, assets.wallpapers?.[file] || name?.trim() || file.replace(/\.[^.]+$/, ''));
          button.addEventListener('click', () => {
            select(file);
            try { localStorage.setItem(wallpaperKey, file); } catch {}
            showPicker(false);
            toggle.focus();
          });
          picker.appendChild(button);
        }
      }
      picker.hidden = !open;
      toggle.setAttribute('aria-expanded', String(open));
      if (open) {
        const selected = focus.hidden ? defaultFile : root.dataset.wallpaper;
        for (const button of picker.children) {
          button.setAttribute('aria-pressed', String(button.value === selected));
        }
        picker.querySelector('[aria-pressed="true"]')?.focus();
      }
    }

    toggle.addEventListener('click', () => showPicker(picker.hidden));
    focus.addEventListener('click', () => setImmersive(!root.classList.contains('is-immersive')));
    document.addEventListener('click', event => {
      if (!picker.hidden && !picker.contains(event.target) && !toggle.contains(event.target)) showPicker(false);
    });
    document.addEventListener('keydown', event => {
      if (event.key !== 'Escape') return;
      if (!picker.hidden) {
        showPicker(false);
        toggle.focus();
      } else if (root.classList.contains('is-immersive')) {
        setImmersive(false);
      }
    });

    setImmersive(false);
    select(initialFile);
    import('./download.js').then(({ bindDownloads }) => bindDownloads(t, () => setImmersive(false)))
      .catch(error => console.warn('Using standalone download links:', error));
  }

  function mount() {
    if (document.getElementById('download-page')) {
      mountWallpapers(null);
      return;
    }
    if (document.querySelector('.theme-toggle-wrap')) return;

    var wrap = document.createElement('div');
    wrap.className = 'theme-toggle-wrap';

    var button = document.createElement('button');
    button.type = 'button';
    button.className = 'theme-toggle';
    button.innerHTML =
      '<svg xmlns="http://www.w3.org/2000/svg" aria-hidden="true" width="1em" height="1em" fill="currentColor" class="theme-toggle__around" viewBox="0 0 32 32">' +
      '<clipPath id="theme-toggle__around__cutout"><path d="M0 0h42v30a1 1 0 00-16 13H0Z"/></clipPath>' +
      '<g clip-path="url(#theme-toggle__around__cutout)">' +
      '<circle cx="16" cy="16" r="8.4"/>' +
      '<g>' +
      '<circle cx="16" cy="3.3" r="2.3"/>' +
      '<circle cx="27" cy="9.7" r="2.3"/>' +
      '<circle cx="27" cy="22.3" r="2.3"/>' +
      '<circle cx="16" cy="28.7" r="2.3"/>' +
      '<circle cx="5" cy="22.3" r="2.3"/>' +
      '<circle cx="5" cy="9.7" r="2.3"/>' +
      '</g></g></svg>';

    apply(currentTheme(), button);
    button.addEventListener('click', function (event) {
      toggle(event, button);
    });

    wrap.appendChild(button);
    document.body.appendChild(wrap);
    if (document.getElementById('nigate-home')) mountWallpapers(wrap);
  }

  apply(currentTheme(), null);

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', mount);
  } else {
    mount();
  }
});
