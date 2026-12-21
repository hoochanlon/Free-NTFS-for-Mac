(function () {
  'use strict';

  // Wave.js 2.0.5 starts a perpetual animation loop when given an audio source.
  // Use its drawing components only: the player owns the audio graph and frame.
  function createRenderer(canvas, ctx, analyser, effect) {
    const { Lines, Wave, Shine, Circles } = new window.Wave(null, canvas).animations;
    const radial = effect === 'shine' || effect === 'glow';
    const count = effect === 'wave' ? 24 : (radial || innerWidth >= 768 ? 120 : 60);
    // Wave.js uses the canvas dimensions and 0–255 magnitudes as drawing units.
    // Keep a whole number of pixels per column and let CSS fit the viewport.
    const density = Math.min(devicePixelRatio || 1, 2);
    canvas.width = radial ? 640 : Math.ceil(innerWidth * density / count) * count;
    canvas.height = radial ? 640 : 255;
    const { width, height } = canvas;
    const options = { frequencyBand: false, rounded: true, count, lineColor: '#fff' };
    const gradient = ctx.createLinearGradient(0, 0, width, radial ? height : 0);
    gradient.addColorStop(0, '#60eaff');
    gradient.addColorStop(.35, '#d3c4ff');
    gradient.addColorStop(.65, '#ffb7dd');
    gradient.addColorStop(1, '#ffe093');

    // Spread out low frequencies and mirror them around the center. Wave and
    // Lines sample the last point inclusively, so supply count + 1 samples.
    const bins = new Uint8Array(analyser.frequencyBinCount);
    const levels = new Uint8Array(count + 1);
    const binHz = analyser.context.sampleRate / analyser.fftSize;
    const frequencies = Uint16Array.from(levels, (_, i) => {
      const x = Math.abs(i * 2 / count - 1);
      return Math.min(bins.length - 1, Math.round((55 + 8000 * x * x) / binHz));
    });

    let paint;
    if (effect === 'bars') {
      const bars = new Lines({ ...options, lineWidth: width / count * .53 });
      paint = () => bars.draw(levels, ctx);
    } else if (effect === 'wave') {
      const wave = new Wave({ ...options, lineWidth: 3, fillColor: 'rgba(255,255,255,.2)' });
      const points = new Uint8Array(count + 1);
      paint = time => {
        for (let layer = 0; layer < 3; layer++) {
          ctx.globalAlpha = .9 - layer * .2;
          for (let i = 0; i <= count; i++) {
            const phase = i * .48 + time * (1 + layer * .3) + layer * 2;
            points[i] = levels[i] * (.65 + .28 * Math.sin(phase));
          }
          wave.draw(points, ctx);
        }
      };
    } else if (effect === 'shine') {
      const rays = new Shine({ ...options, diameter: 302, lineWidth: 4, rotate: 90 });
      paint = () => rays.draw(levels, ctx);
    } else {
      const rings = new Circles({ ...options, count: 8, diameter: 216, lineWidth: 2 });
      const halo = new Circles({ ...options, count: 1, diameter: 216, lineWidth: 5 });
      paint = () => {
        const bass = levels[count / 2];
        const radius = (216 + bass) / 2;
        const light = ctx.createRadialGradient(320, 320, 0, 320, 320, radius + 80);
        light.addColorStop(0, 'transparent');
        light.addColorStop(radius / (radius + 80), 'rgba(255,255,255,.4)');
        light.addColorStop(1, 'transparent');
        ctx.fillStyle = light;
        ctx.fillRect(0, 0, width, height);
        ctx.globalAlpha = .28;
        rings.draw(levels, ctx);
        ctx.globalAlpha = .95;
        halo.draw(levels.subarray(count / 2), ctx);
      };
    }

    return time => {
      analyser.getByteFrequencyData(bins);
      for (let i = 0; i <= count; i++) levels[i] = bins[frequencies[i]];
      ctx.clearRect(0, 0, width, height);
      ctx.save();
      paint(time);
      ctx.globalAlpha = 1;
      ctx.globalCompositeOperation = 'source-in';
      ctx.fillStyle = gradient;
      ctx.fillRect(0, 0, width, height);
      ctx.restore();
    };
  }

  function bindAudio(audio, canvas, ctx, select) {
    let context, source, analyser, frame;
    let immersive = false;

    function stop() {
      cancelAnimationFrame(frame);
      canvas.hidden = true;
      if (analyser) {
        source.disconnect(analyser);
        analyser = null;
      }
    }

    function disable(error) {
      stop();
      console.warn('Music visualization unavailable:', error);
      select.parentElement.hidden = true;
      select.value = 'off';
    }

    // Redirecting an already audible element through Web Audio can cause a gap.
    // Set up the permanent output on the play gesture, not on entering immersive
    // mode. APlayer reuses this element across tracks, even with effects off.
    async function prepare() {
      if (select.parentElement.hidden || (source && context.state === 'running')) return;
      try {
        if (!context) {
          context = new AudioContext();
          context.addEventListener('statechange', sync);
        }
        // Leave native playback alone if the browser blocks Web Audio startup.
        if (context.state !== 'running') await context.resume();
        if (source || context.state !== 'running') return;
        source = context.createMediaElementSource(audio);
        source.connect(context.destination);
        sync();
      } catch (error) {
        disable(error);
      }
    }

    function sync() {
      stop();
      if (!source || audio.paused || audio.ended) return;
      const effect = select.value;
      try {
        if (context.state !== 'running') {
          context.resume().catch(() => {});
          return;
        }
        if (!immersive || effect === 'off' || document.hidden || audio.readyState < 3) return;

        // Only the parallel analyser is attached and detached with the canvas.
        analyser = context.createAnalyser();
        analyser.fftSize = 2048;
        analyser.smoothingTimeConstant = .8;
        source.connect(analyser);
        const draw = createRenderer(canvas, ctx, analyser, effect);
        canvas.dataset.effect = effect;
        canvas.hidden = false;
        function paint() {
          draw(audio.currentTime);
          frame = requestAnimationFrame(paint);
        }
        paint();
      } catch (error) {
        disable(error);
      }
    }

    // Also cover playback that did not originate from a player button.
    audio.addEventListener('play', () => { if (!context) prepare(); });
    audio.addEventListener('playing', sync);
    for (const event of ['pause', 'ended', 'emptied', 'waiting', 'error']) {
      audio.addEventListener(event, stop);
    }
    document.addEventListener('visibilitychange', sync);
    window.addEventListener('resize', () => { if (!canvas.hidden) sync(); });
    select.addEventListener('change', sync);
    return {
      prepare,
      setImmersive(active) {
        immersive = active;
        sync();
      },
    };
  }

  window.createCDVisualizer = function (audio, t) {
    const toolbar = document.querySelector('.theme-toggle-wrap');
    if (!toolbar || !window.AudioContext || !window.AnalyserNode || typeof window.Wave !== 'function') return;
    const canvas = document.createElement('canvas');
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    canvas.className = 'cd-visualizer';
    canvas.setAttribute('aria-hidden', 'true');
    canvas.hidden = true;
    document.body.appendChild(canvas);

    const picker = document.createElement('label');
    picker.className = 'cd-visualizer-picker';
    picker.innerHTML = `<svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor"
      stroke-width="2" stroke-linecap="round"><path d="M3 10v4m4.5-9v14M12 2v20m4.5-15v10M21 9v6"/></svg>`;
    const select = document.createElement('select');
    select.setAttribute('aria-label', t('visualizer.title'));
    const effects = ['bars', 'wave', 'shine', 'glow', 'off'];
    effects.forEach(effect => select.add(new Option(t(`visualizer.${effect}`), effect)));
    const key = 'nigate-aplayer-visualizer';
    const reduced = matchMedia('(prefers-reduced-motion: reduce)');
    let saved;
    try { saved = localStorage.getItem(key); } catch {}
    select.value = effects.includes(saved) ? saved : (reduced.matches ? 'off' : 'bars');
    select.addEventListener('change', () => {
      try { localStorage.setItem(key, select.value); } catch {}
    });
    picker.appendChild(select);
    toolbar.prepend(picker);
    return bindAudio(audio, canvas, ctx, select);
  };
})();
