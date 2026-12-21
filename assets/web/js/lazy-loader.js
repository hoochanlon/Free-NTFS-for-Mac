(function () {
  'use strict';

  var images = document.querySelectorAll('img[loading="lazy"][width][height]');

  images.forEach(function (image) {
    if (image.closest('.lazy-image-frame')) return;

    var width = Number(image.getAttribute('width'));
    var height = Number(image.getAttribute('height'));
    if (!width || !height) return;

    var frame = document.createElement('span');
    frame.className = 'lazy-image-frame is-loading';
    frame.style.width = width + 'px';
    frame.style.aspectRatio = width + ' / ' + height;
    frame.setAttribute('aria-busy', 'true');

    var indicator = document.createElement('span');
    indicator.className = 'lazy-image-indicator';
    indicator.setAttribute('aria-hidden', 'true');

    var loader = document.createElement('span');
    loader.className = 'loader';
    indicator.appendChild(loader);

    function finish(state) {
      frame.classList.remove('is-loading');
      frame.classList.add(state === 'error' ? 'is-error' : 'is-loaded');
      frame.setAttribute('aria-busy', 'false');
    }

    image.addEventListener('load', function () { finish('loaded'); }, { once: true });
    image.addEventListener('error', function () { finish('error'); }, { once: true });

    frame.appendChild(indicator);
    image.parentNode.insertBefore(frame, image);
    frame.appendChild(image);

    // Cached images may have completed before their listeners were attached.
    if (image.complete) finish(image.naturalWidth > 0 ? 'loaded' : 'error');
  });
})();
