'use strict';
const $ = selector => document.querySelector(selector);
const reader = $('#reader'), layer = $('.layer'), sidebar = $('#sidebar');
const toggle = $('#toggle'), speed = $('#speed'), width = $('#width'), play = $('#play');
const reduced = matchMedia('(prefers-reduced-motion: reduce)');
const hints = {
  resize: '正文随分隔线逐帧重排，留意文字换行和卡片宽度。',
  fade: '正文跟随目录平移，排版变化时短暂交叉淡化。',
  scale: '在柔和过渡中加入 1.5% 的缩放，最后恢复原比例。'
};
const icons = ['16-plus','violence','blood','sexual-themes','bad-language','distress','substances','flashing-lights'];
for (const name of icons) {
  const img = new Image();
  img.alt = name;
  img.src = `../macos/Sources/Nigate/Resources/Help/cyberpunk2027/ratings/rating-${name}.svg`;
  $('.ratings').append(img);
}

const side = sidebar.offsetWidth;
const column = inset => Math.min(808, reader.clientWidth - inset);
const smooth = t => t * t * (3 - 2 * t);
let mode = 'fade', open = true, phase = 1, other = null;
let frame, lastTime, demoTimer, pin;

// 记录靠近视口顶端的正文块，不把旧布局的绝对 scrollTop 套到新布局。
const blocks = [...layer.querySelector('article').children];
function capture() {
  const top = reader.scrollTop;
  const block = blocks.findLast(el => el.offsetTop <= top + 32) || blocks[0];
  return { block, offset: block.offsetTop - top };
}
function move(el, x, scale = 1) {
  el.style.transform = `translateX(${x}px) scale(${scale})`;
}
function position(inset) {
  sidebar.style.transform = `translateX(${inset - side}px)`;
  move(layer, inset / 2);
}
function updateToggle() {
  const label = open ? '收起目录' : '展开目录';
  toggle.setAttribute('aria-expanded', String(open));
  toggle.setAttribute('aria-label', label);
  toggle.title = label + ' (B)';
  sidebar.inert = !open;
}
function settle() {
  cancelAnimationFrame(frame);
  frame = null;
  phase = Number(open);
  other?.remove();
  other = null;
  layer.style.width = column(phase * side) + 'px';
  position(phase * side);
  if (pin) reader.scrollTop = pin.block.offsetTop - pin.offset;
  pin = null;
}

// 二、三只排两次版：主层使用收起时的宽度，副层使用展开时的宽度。
// 两层以同一阅读块对齐。反向点击只改变播放方向，复用原来的两层。
function prepare() {
  pin = capture();
  if (mode === 'resize' || column(0) === column(side)) return;
  other = layer.cloneNode(true);
  other.inert = true;
  other.setAttribute('aria-hidden','true');
  reader.append(other);
  other.style.width = column(side) + 'px';
  layer.style.width = column(0) + 'px';
  const anchor = other.querySelector('article').children[blocks.indexOf(pin.block)];
  other.style.top = `${pin.block.offsetTop - anchor.offsetTop}px`;
  reader.scrollTop = pin.block.offsetTop - pin.offset;
  const origin = `${reader.scrollTop + reader.clientHeight / 2}px`;
  layer.style.transformOrigin = `center ${origin}`;
  other.style.transformOrigin = `center ${parseFloat(origin) - other.offsetTop}px`;
}
function draw() {
  const inset = side * smooth(phase);
  position(inset);
  if (mode === 'resize') {
    layer.style.width = column(inset) + 'px';
    reader.scrollTop = pin.block.offsetTop - pin.offset;
  } else if (other) {
    const scale = mode === 'scale' ? 1 - 0.015 * Math.sin(Math.PI * phase) : 1;
    move(layer, inset / 2, scale);
    move(other, inset / 2, scale);
    // 上层自带白色背景，底层保持不透明，避免中间帧闪白。
    other.style.opacity = smooth(Math.max(0, Math.min(1, (phase - .3) / .4)));
  }
}
function tick(time) {
  const step = Math.max(0, time - lastTime) * Number(speed.value) / (open ? 360 : 320);
  lastTime = time;
  phase = Math.min(1, Math.max(0, phase + (open ? step : -step)));
  if (phase === Number(open)) return settle();
  draw();
  frame = requestAnimationFrame(tick);
}
function flip() {
  open = !open;
  updateToggle();
  if (frame == null) {
    if (!Number(speed.value)) { pin = capture(); settle(); return; }
    prepare();
    draw();
  } else cancelAnimationFrame(frame);
  lastTime = performance.now();
  frame = requestAnimationFrame(tick);
}
function stopDemo() {
  clearTimeout(demoTimer);
  play.textContent = '▶ 演示开合';
  demoTimer = null;
}
function manual() { stopDemo(); flip(); }
function fit() {
  stopDemo();
  pin ??= capture();
  const w = Number(width.value);
  const factor = Math.min(1, (document.body.clientWidth - 32) / w);
  const h = Math.max(570, Math.min(810, (innerHeight - $('#stage').getBoundingClientRect().top - scrollY - 52) / factor));
  $('#window').style.width = w + 'px';
  $('#window').style.transform = `scale(${factor})`;
  $('#split').style.height = h - 167 + 'px';
  reader.style.setProperty('--space', `${reader.clientHeight - 110}px`);
  $('#stage').style.width = w * factor + 'px';
  $('#stage').style.height = h * factor + 'px';
  $('output').value = `${w} pt`;
  settle();
}
play.onclick = () => {
  if (demoTimer) { stopDemo(); return; }
  settle();
  play.textContent = '■ 停止演示';
  flip();
  demoTimer = setTimeout(() => { stopDemo(); flip(); }, 650 + (Number(speed.value) ? (open ? 360 : 320) / Number(speed.value) : 0));
};
for (const button of document.querySelectorAll('[data-mode]')) {
  button.onclick = () => {
    mode = button.dataset.mode;
    $('[aria-pressed=true]').setAttribute('aria-pressed', 'false');
    button.setAttribute('aria-pressed', 'true');
    $('#hint').textContent = hints[mode];
    fit();
  };
}
for (const button of sidebar.querySelectorAll('button')) {
  button.onclick = () => {
    stopDemo(); settle();
    sidebar.querySelector('.active').classList.remove('active');
    button.classList.add('active');
    reader.scrollTop = layer.querySelector(`[data-anchor="${button.dataset.section}"]`).offsetTop - 12;
  };
}
toggle.onclick = manual;
document.addEventListener('keydown', e => {
  if (e.code === 'KeyB' && !e.repeat && !e.metaKey && !e.ctrlKey && !e.altKey && !e.isComposing) manual();
});
reader.addEventListener('wheel', () => { if (frame != null) settle(); }, {passive:true});
speed.onchange = () => { stopDemo(); settle(); };
width.oninput = fit;
window.addEventListener('resize', fit);
reduced.onchange = () => { speed.value = reduced.matches ? '0' : '1'; speed.onchange(); };
if (reduced.matches) speed.value = '0';
$('#hint').textContent = hints[mode];
fit();
reader.scrollTop = $('[data-anchor=start]').offsetTop;
