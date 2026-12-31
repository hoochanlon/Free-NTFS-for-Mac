/* GitHub Pages 兼容增强：callout、裸 URL 自动链接、代码块复制与高亮。 */
window.NigateI18n.then(function ({ t }) {
  var MARKER = /^\s*\[!(NOTE|TIP|IMPORTANT|WARNING|CAUTION|WARN)\]\s*/i;
  var URL_RE = /\bhttps?:\/\/[^\s<>"'`]+/gi;
  var ICONS = {
    NOTE: 'M0 8a8 8 0 1 1 16 0A8 8 0 0 1 0 8Zm8-6.5a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13ZM6.5 7.75A.75.75 0 0 1 7.25 7h1a.75.75 0 0 1 .75.75v2.75h.25a.75.75 0 0 1 0 1.5h-2a.75.75 0 0 1 0-1.5h.25v-2h-.25a.75.75 0 0 1-.75-.75ZM8 6a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z',
    TIP: 'M8 1.5c-2.363 0-4 1.69-4 3.75 0 .984.424 1.625.984 2.304l.214.253c.10.0.2.3.428.651.124.183.179.313.221.425.039.111.06.235.06.367 0 .22-.087.42-.26.577a.75.75 0 1 0 1.06 1.06c.51-.51.79-1.16.79-1.89a3.09 3.09 0 0 0-.112-.582 4.197 4.197 0 0 0-.31-.583c-.136-.199-.328-.438-.541-.8l-.217-.256C5.706 6.089 5.5 5.758 5.5 5.25c0-1.11.89-2.25 2.5-2.25s2.5 1.14 2.5 2.25c0 .507-.206.838-.537 1.237l-.217.256c-.213.362-.405.601-.541.8a4.197 4.197 0 0 0-.31.583 3.09 3.09 0 0 0-.112.582c0 .73.28 1.38.79 1.89a.75.75 0 0 0 1.06-1.06c-.173-.157-.26-.357-.26-.577 0-.132.021-.256.06-.367.042-.112.097-.242.221-.425.154-.226.307-.45.428-.651.192-.232.425-.545.639-.926.214-.381.345-.77.345-1.228C12 3.19 10.363 1.5 8 1.5ZM5.75 14.5a.75.75 0 0 1 0-1.5h4.5a.75.75 0 0 1 0 1.5Z',
    IMPORTANT: 'M0 1.75C0 .784.784 0 1.75 0h12.5C15.216 0 16 .784 16 1.75v9.5A1.75 1.75 0 0 1 14.25 13H8.06l-2.573 2.573A1.458 1.458 0 0 1 3 14.543V13H1.75A1.75 1.75 0 0 1 0 11.25ZM1.75 1.5a.25.25 0 0 0-.25.25v9.5c0 .138.112.25.25.25h2a.75.75 0 0 1 .75.75v2.19l2.72-2.72a.749.749 0 0 1 .53-.22h6.5a.25.25 0 0 0 .25-.25v-9.5a.25.25 0 0 0-.25-.25Zm7 2.25v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 9a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z',
    WARNING: 'M6.457 1.047c.659-1.234 2.427-1.234 3.086 0l6.082 11.378A1.75 1.75 0 0 1 14.082 15H1.918a1.75 1.75 0 0 1-1.543-2.575Zm1.763.707a.25.25 0 0 0-.44 0L1.698 13.132a.25.25 0 0 0 .22.368h12.164a.25.25 0 0 0 .22-.368Zm.53 3.996v2.5a.75.75 0 0 1-1.5 0v-2.5a.75.75 0 0 1 1.5 0ZM9 11a1 1 0 1 1-2 0 1 1 0 0 1 2 0Z',
    CAUTION: 'M4.47.22A.749.749 0 0 1 5 0h6c.199 0 .389.079.53.22l4.25 4.25c.141.14.22.331.22.53v6a.749.749 0 0 1-.22.53l-4.25 4.25A.749.749 0 0 1 11 16H5a.749.749 0 0 1-.53-.22L.22 11.53A.749.749 0 0 1 0 11V5c0-.199.079-.389.22-.53Zm.84 1.28L1.5 5.31v5.38l3.81 3.81h5.38l3.81-3.81V5.31L10.69 1.5ZM8 4a.75.75 0 0 1 .75.75v3.5a.75.75 0 0 1-1.5 0v-3.5A.75.75 0 0 1 8 4Zm0 8a1 1 0 1 1 0-2 1 1 0 0 1 0 2Z',
    COPY: 'M0 6.75C0 5.784.784 5 1.75 5h1.5a.75.75 0 0 1 0 1.5h-1.5a.25.25 0 0 0-.25.25v7.5c0 .138.112.25.25.25h7.5a.25.25 0 0 0 .25-.25v-1.5a.75.75 0 0 1 1.5 0v1.5A1.75 1.75 0 0 1 9.25 16h-7.5A1.75 1.75 0 0 1 0 14.25ZM5 1.75C5 .784 5.784 0 6.75 0h7.5C15.216 0 16 .784 16 1.75v7.5A1.75 1.75 0 0 1 14.25 11h-7.5A1.75 1.75 0 0 1 5 9.25Zm1.75-.25a.25.25 0 0 0-.25.25v7.5c0 .138.112.25.25.25h7.5a.25.25 0 0 0 .25-.25v-7.5a.25.25 0 0 0-.25-.25Z',
    CHECK: 'M13.78 4.22a.75.75 0 0 1 0 1.06l-7.25 7.25a.75.75 0 0 1-1.06 0L2.22 9.28a.751.751 0 0 1 .018-1.042.751.751 0 0 1 1.042-.018L6 10.94l6.72-6.72a.75.75 0 0 1 1.06 0Z'
  };

  function svgIcon(kind) {
    var svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    svg.setAttribute('viewBox', '0 0 16 16');
    svg.setAttribute('width', '16');
    svg.setAttribute('height', '16');
    svg.setAttribute('aria-hidden', 'true');
    var path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    path.setAttribute('d', ICONS[kind]);
    svg.appendChild(path);
    return svg;
  }

  function kindFrom(marker) {
    var kind = marker.toUpperCase();
    return kind === 'WARN' ? 'WARNING' : kind;
  }

  function stripMarker(el) {
    var walker = document.createTreeWalker(el, NodeFilter.SHOW_TEXT, null);
    var textNode = walker.nextNode();
    if (textNode) {
      textNode.textContent = textNode.textContent.replace(MARKER, '');
    }
    if (!(el.textContent || '').trim()) {
      el.remove();
    }
  }

  function enhanceAlert(quote) {
    var first = quote.firstElementChild;
    if (!first) return;
    var match = (first.textContent || '').match(MARKER);
    if (!match) return;

    var kind = kindFrom(match[1]);
    stripMarker(first);

    var box = document.createElement('div');
    box.className = 'markdown-alert markdown-alert-' + kind.toLowerCase();
    box.setAttribute('role', 'note');

    var title = document.createElement('p');
    title.className = 'markdown-alert-title';
    title.appendChild(svgIcon(kind));
    title.appendChild(document.createTextNode(t('markdown.' + kind.toLowerCase())));
    box.appendChild(title);

    while (quote.firstChild) {
      box.appendChild(quote.firstChild);
    }
    quote.replaceWith(box);
  }

  function trimUrl(raw) {
    return raw.replace(/[.,;:!?]+$/g, '');
  }

  function linkifyTextNode(textNode) {
    var text = textNode.nodeValue;
    URL_RE.lastIndex = 0;
    var match;
    var last = 0;
    var frag = document.createDocumentFragment();
    var found = false;
    while ((match = URL_RE.exec(text))) {
      var raw = match[0];
      var url = trimUrl(raw);
      if (!url) continue;
      found = true;
      if (match.index > last) {
        frag.appendChild(document.createTextNode(text.slice(last, match.index)));
      }
      var link = document.createElement('a');
      link.href = url;
      link.textContent = url;
      link.rel = 'noopener noreferrer';
      frag.appendChild(link);
      if (raw.length > url.length) {
        frag.appendChild(document.createTextNode(raw.slice(url.length)));
      }
      last = match.index + raw.length;
    }
    if (!found) return;
    if (last < text.length) {
      frag.appendChild(document.createTextNode(text.slice(last)));
    }
    textNode.parentNode.replaceChild(frag, textNode);
  }

  function autolink(root) {
    var walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT, {
      acceptNode: function (node) {
        if (!node.nodeValue || !/https?:\/\//i.test(node.nodeValue)) {
          return NodeFilter.FILTER_REJECT;
        }
        var parent = node.parentElement;
        if (!parent) return NodeFilter.FILTER_REJECT;
        if (parent.closest('a, pre, code, script, style, textarea, button, .markdown-alert-title')) {
          return NodeFilter.FILTER_REJECT;
        }
        return NodeFilter.FILTER_ACCEPT;
      }
    });
    var nodes = [];
    while (walker.nextNode()) nodes.push(walker.currentNode);
    nodes.forEach(linkifyTextNode);
  }

  function openExternalLinksInNewTab(root) {
    root.querySelectorAll('a[href]:not([download])').forEach(function (link) {
      if (link.protocol !== 'http:' && link.protocol !== 'https:') return;
      if (link.origin === location.origin) return;
      link.target = '_blank';
      link.relList.add('noopener', 'noreferrer');
    });
  }

  function copyText(text) {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      return navigator.clipboard.writeText(text);
    }
    return new Promise(function (resolve, reject) {
      var area = document.createElement('textarea');
      area.value = text;
      area.setAttribute('readonly', '');
      area.style.position = 'fixed';
      area.style.left = '-9999px';
      document.body.appendChild(area);
      area.select();
      try {
        document.execCommand('copy') ? resolve() : reject();
      } catch (err) {
        reject(err);
      } finally {
        area.remove();
      }
    });
  }

  function setButtonIcon(button, kind) {
    button.replaceChildren(svgIcon(kind));
  }

  var SHELL_LANG = { sh: 1, bash: 1, shell: 1, zsh: 1, console: 1, fish: 1 };
  var TEXT_LANG = { text: 1, plaintext: 1, txt: 1 };
  var SHELL_KEYWORD = {
    if: 1, then: 1, else: 1, elif: 1, fi: 1, for: 1, while: 1, until: 1,
    do: 1, done: 1, case: 1, esac: 1, in: 1, function: 1, select: 1
  };
  var SHELL_BUILTIN = {
    cd: 1, echo: 1, export: 1, test: 1, exec: 1, eval: 1, set: 1, unset: 1,
    source: 1, exit: 1, pwd: 1, printf: 1, read: 1, trap: 1, wait: 1, alias: 1,
    true: 1, false: 1, shift: 1, continue: 1, break: 1, return: 1, local: 1,
    declare: 1, let: 1, command: 1, type: 1, hash: 1, jobs: 1, fg: 1, bg: 1,
    kill: 1, time: 1, umask: 1
  };

  function escapeHtml(s) {
    return s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
  }

  function tok(kind, text) {
    return '<span class="hljs-' + kind + '">' + escapeHtml(text) + '</span>';
  }

  function fenceLang(wrap, code) {
    var cls = ((wrap && wrap.className) || '') + ' ' + ((code && code.className) || '');
    var found = cls.match(/language-([a-z0-9_+-]+)/i);
    return found ? found[1].toLowerCase() : '';
  }

  function highlightShellLine(line) {
    var out = '';
    var i = 0;
    var n = line.length;
    var firstWord = true;
    while (i < n) {
      var rest = line.slice(i);
      var ch = rest.charAt(0);
      var m;
      if (ch === ' ' || ch === '\t') {
        m = rest.match(/^[ \t]+/)[0];
        out += m;
        i += m.length;
        continue;
      }
      if (ch === '#') {
        out += tok('comment', rest);
        break;
      }
      if (ch === "'" || ch === '"') {
        m = ch === "'" ? rest.match(/^'[^']*'/) : rest.match(/^"(?:\\.|[^"\\])*"/);
        if (m) {
          out += tok('string', m[0]);
          i += m[0].length;
          firstWord = false;
          continue;
        }
      }
      if (ch === '\\') {
        out += escapeHtml(rest.slice(0, 2));
        i += rest.length > 1 ? 2 : 1;
        continue;
      }
      m = rest.match(/^[A-Za-z_][A-Za-z0-9_]*=/);
      if (m) {
        out += tok('variable', m[0].slice(0, -1)) + '=';
        i += m[0].length;
        firstWord = false;
        continue;
      }
      m = rest.match(/^\$\{[^}]*\}|^\$[A-Za-z_]\w*/);
      if (m) {
        out += tok('variable', m[0]);
        i += m[0].length;
        firstWord = false;
        continue;
      }
      m = rest.match(/^https?:\/\/[^\s"'\\]+/);
      if (m) {
        out += tok('string', m[0]);
        i += m[0].length;
        firstWord = false;
        continue;
      }
      m = rest.match(/^--?[A-Za-z][\w-]*/);
      if (m) {
        out += tok('attr', m[0]);
        i += m[0].length;
        firstWord = false;
        continue;
      }
      m = rest.match(/^\d+\b/);
      if (m) {
        out += tok('number', m[0]);
        i += m[0].length;
        firstWord = false;
        continue;
      }
      m = rest.match(/^[A-Za-z_./~][\w./+-]*/);
      if (m) {
        var word = m[0];
        if (SHELL_KEYWORD[word]) out += tok('keyword', word);
        else if (firstWord && SHELL_BUILTIN[word]) out += tok('built_in', word);
        else if (firstWord) out += tok('title', word);
        else out += escapeHtml(word);
        i += word.length;
        firstWord = false;
        continue;
      }
      out += escapeHtml(ch);
      i += 1;
      if (/[;&|]/.test(ch)) firstWord = true;
    }
    return out;
  }

  function highlightShell(text) {
    return text.split('\n').map(highlightShellLine).join('\n');
  }

  function highlightTree(text) {
    return text.split('\n').map(function (line) {
      var found = line.match(/^([ \t]*)(\S.*?)( {2,})(\S.*)$/);
      if (found) {
        return (
          escapeHtml(found[1]) +
          tok('attr', found[2]) +
          escapeHtml(found[3]) +
          tok('comment', found[4])
        );
      }
      found = line.match(/^([ \t]*)(\S.*)$/);
      if (found) return escapeHtml(found[1]) + tok('attr', found[2]);
      return escapeHtml(line);
    }).join('\n');
  }

  function highlightCode(root) {
    var nodes = root.querySelectorAll('pre code');
    Array.prototype.forEach.call(nodes, function (code) {
      if (code.getAttribute('data-nigate-hl') === '1') return;
      var wrap = code.closest('.highlighter-rouge') || code.parentElement;
      var lang = fenceLang(wrap, code);
      var html = null;
      if (SHELL_LANG[lang]) html = highlightShell(code.textContent);
      else if (TEXT_LANG[lang]) html = highlightTree(code.textContent);
      if (html === null) return;
      code.innerHTML = html;
      code.setAttribute('data-nigate-hl', '1');
    });
  }

  function addCopyButtons(root) {
    var blocks = root.querySelectorAll('.highlighter-rouge');
    Array.prototype.forEach.call(blocks, function (block) {
      if (block.querySelector('.copy-code')) return;
      var pre = block.querySelector('pre');
      if (!pre) return;

      block.classList.add('has-copy-code');
      var button = document.createElement('button');
      button.type = 'button';
      button.className = 'copy-code';
      button.setAttribute('aria-label', t('markdown.copy'));
      setButtonIcon(button, 'COPY');

      button.addEventListener('click', function () {
        var text = (pre.innerText || '').replace(/\n$/, '');
        copyText(text).then(function () {
          button.classList.add('copied');
          button.setAttribute('aria-label', t('markdown.copied'));
          setButtonIcon(button, 'CHECK');
          window.setTimeout(function () {
            button.classList.remove('copied');
            button.setAttribute('aria-label', t('markdown.copy'));
            setButtonIcon(button, 'COPY');
          }, 1600);
        });
      });

      block.insertBefore(button, block.firstChild);
    });
  }

  function dropDuplicateSiteTitle() {
    var root = document.querySelector('.markdown-body') || document.body;
    var first = root.querySelector(':scope > h1');
    if (!first || first.id) return;
    first.remove();
    var heading = root.querySelector(':scope > h1');
    if (!heading) return;
    var text = (heading.textContent || '').replace(/\s+/g, ' ').trim();
    if (text) document.title = text;
  }

  function disableTooltips() {
    // 浏览器气泡来自 title，不改图片 alt、控件标签或网页标题。
    function clearTip(element) {
      element.removeAttribute('title');
      if (element.matches('svg title')) {
        var icon = element.parentElement;
        if (!icon.hasAttribute('aria-label') && !icon.hasAttribute('aria-labelledby')) {
          icon.setAttribute('aria-label', element.textContent);
        }
        element.remove();
      }
    }

    function scan(element) {
      if (element.nodeType !== Node.ELEMENT_NODE) return;
      clearTip(element);
      element.querySelectorAll('[title], svg title').forEach(clearTip);
    }

    scan(document.body);
    // 播放器和歌词控件会在页面初始化后动态生成。
    new MutationObserver(function (changes) {
      changes.forEach(function (change) {
        if (change.type === 'childList') change.addedNodes.forEach(scan);
        else if (change.target.hasAttribute('title')) clearTip(change.target);
      });
    }).observe(document.body, { subtree: true, childList: true, attributeFilter: ['title'] });
  }

  function run() {
    dropDuplicateSiteTitle();
    var root = document.querySelector('.markdown-body') || document.querySelector('.main-content') || document.body;
    Array.prototype.forEach.call(root.querySelectorAll('blockquote'), enhanceAlert);
    autolink(root);
    openExternalLinksInNewTab(root);
    highlightCode(root);
    addCopyButtons(root);
    if (document.documentElement.dataset.tooltips === 'false') disableTooltips();
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', run);
  } else {
    run();
  }
});
