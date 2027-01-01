(async function () {
  'use strict';

  if (typeof window.APlayer !== 'function') return;

  // The page template discovers these entries from web/assets/CD at build time.
  // An empty list is intentional: no CD directory means no player UI.
  // Build systems pass only configured tracks, already in playlist order.
  const tracks = Array.isArray(window.NIGATE_CD_ASSETS)
    ? window.NIGATE_CD_ASSETS.filter(track => track && track.url)
    : [];
  if (!tracks.length) return;

  const base = new URL('../CD/', document.currentScript.src);
  const asset = path => new URL(path, base).href;
  const { lang, t } = await window.NigateI18n;

  const container = document.createElement('section');
  container.id = 'cd-player';
  document.body.appendChild(container);

  const player = new window.APlayer({
    container,
    fixed: true,
    mini: true,
    listFolded: true,
    autoplay: false,
    preload: 'none',
    loop: 'none',
    lrcType: 3, // Load each track's local LRC file.
    theme: 'var(--cd-accent)',
    storageName: 'nigate-aplayer',
    audio: tracks.map(track => ({
      name: track.name,
      artist: track.artist || '',
      url: asset(track.url),
      ...(track.lrc ? { lrc: asset(track.lrc) } : {}),
      ...(track.cover ? { cover: asset(track.cover) } : {}),
    })),
  });
  // APlayer 1.10.1 discards an LRC response if we switched away, but caches
  // its placeholder. `listswitch` runs before the incoming track's cache lookup.
  player.on('listswitch', ({ index }) => {
    const cached = player.lrc.parsed[index];
    if (cached?.[0]?.[0] === '00:00' && cached[0][1] === 'Loading') {
      player.lrc.parsed[index] = undefined;
    }
  });
  document.body.classList.add('has-cd-player');

  function currentTrack() {
    return player.list.audios[player.list.index];
  }
  // APlayer's icon-only controls don't provide localized accessible names.
  const play = t('player.play');
  const pause = t('player.pause');
  const restoreLyricsLabel = t('player.restoreLyrics');
  const closeLyricsLabel = t('player.hideLyrics');
  container.lang = lang;
  container.setAttribute('aria-label', t('player.title'));
  const get = selector => container.querySelector(selector);
  function label(element, text) {
    if (!element) return;
    element.setAttribute('aria-label', text);
  }

  const root = document.documentElement;
  const visualizer = window.createCDVisualizer?.(player.audio, t);
  if (visualizer) {
    // Capture the play gesture before APlayer calls audio.play(), including
    // clicks dispatched by the keyboard handlers below.
    container.addEventListener('click', event => {
      if (player.audio.paused && event.target.closest('.aplayer-pic, .aplayer-icon-play, .aplayer-list li')) {
        visualizer.prepare();
      }
    }, true);
  }
  let setLyricsMode;
  document.addEventListener('nigate:immersive', ({ detail: active }) => {
    visualizer?.setImmersive(active);
    setLyricsMode?.(active);
  });

  const lyrics = get('.aplayer-lrc');
  if (lyrics) {
    lyrics.title = t('player.moveLyrics');
    const actions = document.createElement('div');
    actions.className = 'cd-lyrics-actions';
    lyrics.appendChild(actions);

    function addAction(name, caption, path) {
      const button = document.createElement('button');
      button.type = 'button';
      button.className = `cd-lyrics-${name}`;
      button.title = caption;
      label(button, caption);
      button.innerHTML = `<svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor"
        stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="${path}"/></svg>`;
      actions.appendChild(button);
      return button;
    }
    const reset = addAction('reset', restoreLyricsLabel, 'M3 4v6h6 M3 10a9 9 0 1 1 2.3 8');
    const close = addAction('close', closeLyricsLabel, 'M6 6l12 12 M18 6L6 18');

    let hideTimer;
    function revealActions() {
      actions.classList.add('is-visible');
      clearTimeout(hideTimer);
      hideTimer = setTimeout(() => actions.classList.remove('is-visible'), 3000);
    }

    // Keep the original floating-lyrics key and remember each mode independently.
    function lyricLayout(key) {
      let position = null;
      try {
        const saved = JSON.parse(localStorage.getItem(key));
        if (Number.isFinite(saved?.x) && Number.isFinite(saved?.y)) position = saved;
      } catch {} // Storage may be unavailable in private browsing.
      return { key, position };
    }
    const floating = lyricLayout('nigate-aplayer-lyrics-position');
    const immersive = lyricLayout('nigate-aplayer-lyrics-position-immersive');
    let layout = floating;
    let drag = null;

    // Clip only the moving cues in immersive mode, never the action buttons.
    const contents = get('.aplayer-lrc-contents');
    const viewport = document.createElement('div');
    viewport.className = 'cd-lyrics-viewport';
    contents.replaceWith(viewport);
    viewport.appendChild(contents);

    // Follow APlayer's active cue. A wrapped line can span several rows, so the
    // fixed 16px steps in APlayer's inline transform aren't usable here.
    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
    const sweep = document.createElement('span');
    sweep.className = 'cd-lyric-sweep';
    let sweepFrame;
    let lastLine = null;

    function setSweep(line) {
      cancelAnimationFrame(sweepFrame);
      if (sweep.parentNode) sweep.replaceWith(...sweep.childNodes);
      if (!line || reducedMotion.matches) return;

      // APlayer can display the first cue before its timestamp. Match the actual
      // highlighted row, not the index left over from the previous song.
      const index = Array.prototype.indexOf.call(contents.children, line);
      const cues = player.lrc.current;
      const start = cues?.[index]?.[0];
      if (!Number.isFinite(start)) return; // Loading or missing lyrics.
      const next = cues[index + 1]?.[0];
      sweep.append(...line.childNodes);
      line.appendChild(sweep);

      // These LRCs only time whole lines. Interpolate against the audio clock
      // so seeking, playback speed changes and buffering don't cause drift.
      function paint() {
        const { currentTime, duration } = player.audio;
        const end = Math.min(next ?? Infinity, duration || Infinity);
        const progress = end > start ? (currentTime - start) / (end - start) : 0;
        sweep.style.setProperty('--cd-sung', `${Math.max(0, Math.min(1, progress)) * 100}%`);
        sweepFrame = requestAnimationFrame(paint);
      }
      paint();
    }
    reducedMotion.addEventListener('change', () => setSweep(lastLine));

    function centerLyrics() {
      const line = contents.querySelector('.aplayer-lrc-current');
      if (!line || !lyrics.clientHeight) {
        setSweep(null);
        lastLine = null;
        return;
      }
      if (line !== lastLine) setSweep(line);
      const offset = (lyrics.clientHeight - line.offsetHeight) / 2 - line.offsetTop;
      // Animate consecutive cues, not a seek across the song or a track switch.
      const adjacent = lastLine && (line.previousElementSibling === lastLine || line.nextElementSibling === lastLine);
      lyrics.classList.toggle('is-following', !!adjacent);
      lyrics.style.setProperty('--cd-lyric-offset', `${offset}px`);
      lastLine = line;
    }

    function placeLyrics() {
      const { position } = layout;
      lyrics.classList.toggle('is-positioned', !!position);
      reset.disabled = !position;
      if (!position) {
        lyrics.style.removeProperty('left');
        lyrics.style.removeProperty('top');
        lyrics.style.removeProperty('--cd-room-x');
        lyrics.style.removeProperty('--cd-room-y');
        return;
      }
      // Anchor the center: floating lines change width as the song plays.
      const { clientWidth, clientHeight } = root;
      const x = position.x * clientWidth;
      const y = position.y * clientHeight;
      const minTop = actions.offsetHeight + 12;
      if (layout === immersive) {
        // Near the edges, show fewer surrounding lines instead of pinning
        // the active cue to the middle of a nearly full-screen column.
        const roomX = Math.min(x - 8, clientWidth - x - 8);
        const roomY = Math.min(y - minTop, clientHeight - y - 8);
        lyrics.style.setProperty('--cd-room-x', `${2 * roomX}px`);
        lyrics.style.setProperty('--cd-room-y', `${2 * roomY}px`);
      }
      const { width, height } = lyrics.getBoundingClientRect();
      if (!width) return; // Hidden while paused or when lyrics are disabled.
      lyrics.style.left = `${Math.max(8, Math.min(x - width / 2, clientWidth - width - 8))}px`;
      lyrics.style.top = `${Math.max(minTop, Math.min(y - height / 2, clientHeight - height - 8))}px`;
    }

    function restoreLyrics() {
      layout.position = null;
      placeLyrics();
      try { localStorage.removeItem(layout.key); } catch {}
    }

    lyrics.addEventListener('pointerdown', event => {
      if (drag || event.button !== 0 || actions.contains(event.target)) return;
      event.preventDefault(); // Don't let a native text/image drag cancel pointer capture.
      const rect = lyrics.getBoundingClientRect();
      drag = {
        id: event.pointerId, startX: event.clientX, startY: event.clientY,
        x: rect.left + rect.width / 2, y: rect.top + rect.height / 2,
        moved: false,
      };
      lyrics.setPointerCapture(event.pointerId);
    });

    lyrics.addEventListener('pointermove', event => {
      if (event.pointerId !== drag?.id) return;
      const dx = event.clientX - drag.startX;
      const dy = event.clientY - drag.startY;
      if (!drag.moved) {
        if (Math.hypot(dx, dy) < 4) return;
        drag.moved = true;
        lyrics.classList.add('is-dragging');
      }
      const { clientWidth, clientHeight } = root;
      layout.position = { x: (drag.x + dx) / clientWidth, y: (drag.y + dy) / clientHeight };
      placeLyrics();
    });

    let lastGestureMoved = false;
    function finishDrag(event) {
      if (!drag || (event && event.pointerId !== drag.id)) return;
      lastGestureMoved = drag.moved;
      // Persist the actual center after clamping, even if the pointer left the page.
      if (drag.moved) {
        const rect = lyrics.getBoundingClientRect();
        if (rect.width && rect.height) {
          layout.position = {
            x: (rect.left + rect.width / 2) / root.clientWidth,
            y: (rect.top + rect.height / 2) / root.clientHeight,
          };
        }
        try { localStorage.setItem(layout.key, JSON.stringify(layout.position)); } catch {}
      }
      if (event?.type === 'pointerup' && (drag.moved || event.pointerType === 'touch')) revealActions();
      lyrics.classList.remove('is-dragging');
      drag = null;
    }
    lyrics.addEventListener('pointerup', finishDrag);
    lyrics.addEventListener('pointercancel', finishDrag);
    lyrics.addEventListener('lostpointercapture', finishDrag);
    lyrics.addEventListener('dblclick', event => {
      // Some touch browsers also send a double-click after a tap followed by a drag.
      if (!lastGestureMoved && !actions.contains(event.target)) restoreLyrics();
    });
    reset.addEventListener('click', restoreLyrics);
    close.addEventListener('click', () => {
      actions.classList.remove('is-visible');
      get('.aplayer-icon-lrc').click();
    });

    // Ignore the inline wrapper we move between cues; only APlayer's row
    // changes and replacement of the track's contents should trigger scrolling.
    const cueObserver = new MutationObserver(records => {
      if (records.some(record => record.target === contents || record.type === 'attributes')) centerLyrics();
    });
    function updateLyrics() {
      placeLyrics();
      if (layout === immersive) centerLyrics();
    }
    setLyricsMode = active => {
      finishDrag();
      layout = active ? immersive : floating;
      actions.classList.remove('is-visible');
      if (active) {
        cueObserver.observe(contents, { childList: true, subtree: true, attributeFilter: ['class'] });
      } else {
        cueObserver.disconnect();
        setSweep(null);
        lastLine = null;
        lyrics.classList.remove('is-following');
        lyrics.style.removeProperty('--cd-lyric-offset');
      }
      updateLyrics();
    };
    window.addEventListener('resize', updateLyrics);
    new ResizeObserver(updateLyrics).observe(lyrics);
  }

  label(get('.aplayer-icon-back'), t('player.previous'));
  label(get('.aplayer-icon-forward'), t('player.next'));
  label(get('.aplayer-icon-menu'), t('player.playlist'));
  label(get('.aplayer-icon-lrc'), t('player.lyrics'));
  label(get('.aplayer-icon-order'), t('player.order'));
  label(get('.aplayer-icon-loop'), t('player.loop'));
  label(get('.aplayer-icon-volume-down'), t('player.volume'));
  label(get('.aplayer-miniswitcher .aplayer-icon'), t('player.toggle'));

  // Reuse APlayer's click handlers for controls rendered as divs, spans or list items.
  const buttons = container.querySelectorAll('.aplayer-pic, .aplayer-icon:not(button), .aplayer-list li');
  for (const button of buttons) {
    button.setAttribute('role', 'button');
    button.tabIndex = 0;
    button.addEventListener('keydown', event => {
      if (event.key !== 'Enter' && event.key !== ' ') return;
      event.preventDefault();
      if (!event.repeat) button.click();
    });
  }

  function syncPlayback() {
    const track = currentTrack();
    const playing = !player.audio.paused;
    container.classList.toggle('is-playing', playing);
    label(get('.aplayer-icon-play'), playing ? pause : play);
    label(get('.aplayer-pic'), `${playing ? pause : play} · ${track.name}`);
  }
  ['play', 'pause', 'listswitch'].forEach(event => player.on(event, syncPlayback));
  syncPlayback();
})();
