(function () {
  'use strict';

  if (typeof window.APlayer !== 'function') return;

  // Resolve from this script so GitHub Pages project URLs keep their prefix.
  const base = new URL('../CD/', document.currentScript.src);
  const asset = path => new URL(path, base).href;
  const queen = '皇后大道東/罗大佑 - 皇后大道東 (feat. 蔣志光)';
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
    audio: [
      {
        name: '我爱台妹', artist: 'MC HotDog',
        url: asset('我爱台妹/我爱台妹.mp3'), lrc: asset('我爱台妹/我爱台妹.lrc'),
        cover: asset('我爱台妹/我爱台妹.jpg'),
      },
      {
        name: '空气中的视听与幻觉', artist: '苏打绿',
        url: asset('空气中的视听与幻觉/苏打绿 - 空气中的视听与幻觉.mp3'),
        lrc: asset('空气中的视听与幻觉/空气中的视听与幻觉.lrc'),
        cover: asset('空气中的视听与幻觉/空气中的视听与幻觉.jpg'),
      },
      {
        name: '皇后大道东', artist: '罗大佑 feat. 蒋志光',
        url: asset(`${queen}.mp3`), lrc: asset(`${queen}.lrc`),
        cover: asset('皇后大道東/皇后大道東.jpg'),
      },
    ],
  });
  document.body.classList.add('has-cd-player');

  // APlayer's icon-only controls don't provide localized accessible names.
  const lang = location.pathname.match(/README\.(en|ja)\b/)?.[1] || 'zh';
  const labels = {
    zh: ['音乐播放器', '播放', '暂停', '上一首', '下一首', '播放列表', '歌词', '播放顺序', '循环模式', '音量', '展开或收起播放器'],
    en: ['Music player', 'Play', 'Pause', 'Previous track', 'Next track', 'Playlist', 'Lyrics', 'Playback order', 'Repeat mode', 'Volume', 'Expand or collapse player'],
    ja: ['音楽プレーヤー', '再生', '一時停止', '前の曲', '次の曲', 'プレイリスト', '歌詞', '再生順序', 'リピート', '音量', 'プレーヤーを展開・縮小'],
  }[lang];
  const [title, play, pause, ...controls] = labels;
  container.lang = lang;
  container.setAttribute('aria-label', title);
  const get = selector => container.querySelector(selector);
  function label(element, text) {
    if (!element) return;
    element.title = text;
    element.setAttribute('aria-label', text);
  }
  ['back', 'forward', 'menu', 'lrc', 'order', 'loop', 'volume-down'].forEach((icon, index) => {
    label(get(`.aplayer-icon-${icon}`), controls[index]);
  });
  label(get('.aplayer-miniswitcher .aplayer-icon'), controls[7]);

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
    const playing = !player.audio.paused;
    container.classList.toggle('is-playing', playing);
    label(get('.aplayer-icon-play'), playing ? pause : play);
    label(get('.aplayer-pic'), `${playing ? pause : play} · ${player.list.audios[player.list.index].name}`);
  }
  ['play', 'pause', 'listswitch'].forEach(event => player.on(event, syncPlayback));
  syncPlayback();
})();
