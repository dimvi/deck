import WebKit

/// Page script for agent actions. Runs in a separate content world so it does not mix with the page's code.
/// Elements get @e1, @e2 … via a data-deck-ref attribute, and a ref, once assigned, stays until the page changes.
enum AgentScript {
    static let world = WKContentWorld.world(name: "deck")

    static var userScript: WKUserScript {
        WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: world)
    }

    static let source = #"""
    (() => {
      if (window.__deck) return;
      let seq = 0;
      const SEL = 'a[href],button,input:not([type=hidden]),textarea,select,summary,[role=button],[role=link],[role=checkbox],[role=radio],[role=tab],[role=menuitem],[role=option],[role=switch],[role=combobox],[role=textbox],[role=searchbox],[contenteditable=""],[contenteditable=true],[onclick],[tabindex]:not([tabindex="-1"])';
      const clip = (s, n) => { s = (s || '').replace(/\s+/g, ' ').trim(); return s.length > n ? s.slice(0, n - 1) + '…' : s; };
      const visible = el => {
        const r = el.getBoundingClientRect();
        if (r.width < 1 || r.height < 1) return false;
        const cs = getComputedStyle(el);
        return cs.visibility !== 'hidden' && cs.display !== 'none' && +cs.opacity > 0;
      };
      const role = el => {
        const r = el.getAttribute('role'); if (r) return r;
        const t = el.tagName.toLowerCase();
        if (t === 'a') return 'link';
        if (t === 'input') { const ty = (el.type || 'text').toLowerCase();
          return ({checkbox:'checkbox',radio:'radio',submit:'button',button:'button',reset:'button',search:'searchbox',file:'file',range:'slider'})[ty] || 'textbox'; }
        if (t === 'textarea') return 'textbox';
        if (t === 'select') return 'combobox';
        if (el.isContentEditable) return 'textbox';
        return t === 'button' || t === 'summary' ? 'button' : t;
      };
      const label = el => {
        const id = el.getAttribute('aria-labelledby');
        const byId = id ? id.split(' ').map(i => document.getElementById(i)?.innerText || '').join(' ') : '';
        const lab = el.labels && el.labels[0] ? el.labels[0].innerText : '';
        return clip(el.getAttribute('aria-label') || byId || lab || (el.tagName === 'INPUT' ? '' : el.innerText) || el.getAttribute('placeholder') || el.getAttribute('title') || el.getAttribute('alt') || el.querySelector?.('img[alt]')?.alt || el.getAttribute('name') || '', 80);
      };
      const ref = el => { if (!el.dataset.deckRef) el.dataset.deckRef = 'e' + (++seq); return el.dataset.deckRef; };
      const byRef = r => {
        r = String(r).replace(/^@/, '');
        let el = document.querySelector(`[data-deck-ref="${CSS.escape(r)}"]`);
        // If the page has never been read, assign refs in the same order as read does, then look again
        if (!el && !document.querySelector('[data-deck-ref]')) { window.__deck.snapshot({ maxElements: 1000 }); el = document.querySelector(`[data-deck-ref="${CSS.escape(r)}"]`); }
        if (!el) throw new Error(`Element @${r} not found. The page may have changed; run deck read again.`);
        return el;
      };

      // Briefly shows a yellow ring and the action name on screen
      const mark = (el, text) => {
        try {
          const r = el.getBoundingClientRect();
          const host = document.createElement('div');
          host.setAttribute('data-deck-overlay', '');
          host.style.cssText = `position:fixed;left:${r.left - 4}px;top:${r.top - 4}px;width:${r.width + 8}px;height:${r.height + 8}px;border-radius:12px;box-shadow:0 0 0 2px #FFD000,0 0 0 7px rgba(255,208,0,.30);pointer-events:none;z-index:2147483647;transition:opacity .26s`;
          const tag = document.createElement('div');
          tag.textContent = text;
          const below = r.top < 30;
          tag.style.cssText = `position:absolute;left:0;${below ? 'top:calc(100% + 8px)' : 'bottom:calc(100% + 8px)'};background:#FFD000;color:#0A0A0A;font:600 11px/14px -apple-system,sans-serif;padding:3px 8px;border-radius:999px;white-space:nowrap`;
          host.appendChild(tag);
          document.documentElement.appendChild(host);
          setTimeout(() => { host.style.opacity = '0'; setTimeout(() => host.remove(), 300); }, 1100);
        } catch (_) {}
      };

      const pageText = () => {
        const t = (document.body?.innerText || '').replace(/[ \t]+/g, ' ').replace(/\n\s*\n+/g, '\n').trim();
        return t;
      };

      window.__deck = {
        snapshot(opts) {
          const els = [];
          for (const el of document.querySelectorAll(SEL)) {
            if (!visible(el)) continue;
            const e = { ref: '@' + ref(el), role: role(el), name: label(el) };
            if ('value' in el && el.tagName !== 'BUTTON' && el.type !== 'submit') {
              if (el.type === 'checkbox' || el.type === 'radio') e.checked = el.checked;
              else if (el.type !== 'file') e.value = clip(String(el.value ?? ''), 80);
            }
            if (el.tagName === 'A') e.href = el.getAttribute('href');
            if (el.disabled) e.disabled = true;
            if (el.tagName === 'SELECT') e.options = [...el.options].slice(0, 20).map(o => clip(o.text, 30));
            const r = el.getBoundingClientRect();
            e.inView = r.bottom > 0 && r.top < innerHeight;
            els.push(e);
            if (els.length >= opts.maxElements) break;
          }
          return { url: location.href, title: document.title, text: pageText(), elements: els,
                   scroll: { y: Math.round(scrollY), height: document.documentElement.scrollHeight, viewport: innerHeight } };
        },
        text() { return pageText(); },
        count(q) {
          const t = pageText().toLowerCase(), s = q.toLowerCase();
          let n = 0, i = -1, snippets = [];
          while ((i = t.indexOf(s, i + 1)) !== -1) {
            n++;
            if (snippets.length < 3) snippets.push(clip(pageText().slice(Math.max(0, i - 40), i + s.length + 40), 120));
          }
          return { count: n, snippets };
        },
        rect(r) {
          const el = byRef(r);
          el.scrollIntoView({ block: 'center', inline: 'center', behavior: 'instant' });
          const b = el.getBoundingClientRect();
          return { x: b.left + b.width / 2, y: b.top + b.height / 2, w: innerWidth, h: innerHeight };
        },
        click(r, label) {
          const el = byRef(r);
          el.scrollIntoView({ block: 'center', inline: 'center', behavior: 'instant' });
          mark(el, label);
          const b = el.getBoundingClientRect();
          const o = { bubbles: true, cancelable: true, composed: true, view: window, clientX: b.left + b.width / 2, clientY: b.top + b.height / 2, button: 0 };
          // A click that opens an alert etc. would pause the script, so return the result first and click on the next tick
          setTimeout(() => {
            el.dispatchEvent(new PointerEvent('pointerdown', o));
            el.dispatchEvent(new MouseEvent('mousedown', o));
            if (typeof el.focus === 'function') el.focus({ preventScroll: true });
            el.dispatchEvent(new PointerEvent('pointerup', o));
            el.dispatchEvent(new MouseEvent('mouseup', o));
            el.click();
          }, 0);
          return true;
        },
        type(r, text, clear, submit, label) {
          const el = byRef(r);
          el.scrollIntoView({ block: 'center', behavior: 'instant' });
          mark(el, label);
          el.focus({ preventScroll: true });
          if (el.isContentEditable) {
            if (clear) document.execCommand('selectAll');
            document.execCommand('insertText', false, text);
          } else if ('value' in el) {
            const proto = el.tagName === 'TEXTAREA' ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype;
            const set = Object.getOwnPropertyDescriptor(proto, 'value').set;
            set.call(el, (clear ? '' : el.value) + text);
            el.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'insertText', data: text }));
            el.dispatchEvent(new Event('change', { bubbles: true }));
          } else {
            throw new Error(`Element @${String(r).replace(/^@/, '')} does not accept text input.`);
          }
          if (submit) setTimeout(() => {
            const k = { key: 'Enter', code: 'Enter', keyCode: 13, which: 13, bubbles: true, cancelable: true };
            const go = el.dispatchEvent(new KeyboardEvent('keydown', k));
            el.dispatchEvent(new KeyboardEvent('keypress', k));
            el.dispatchEvent(new KeyboardEvent('keyup', k));
            if (go && el.form) el.form.requestSubmit ? el.form.requestSubmit() : el.form.submit();
          }, 0);
          return true;
        },
        select(r, value, label) {
          const el = byRef(r);
          if (el.tagName !== 'SELECT') throw new Error('Not a select element.');
          mark(el, label);
          const opt = [...el.options].find(o => o.value === value || o.text.trim() === value);
          if (!opt) throw new Error(`No option "${value}". Options: ${[...el.options].map(o => o.text.trim()).join(', ')}`);
          el.value = opt.value;
          el.dispatchEvent(new Event('input', { bubbles: true }));
          el.dispatchEvent(new Event('change', { bubbles: true }));
          return opt.text.trim();
        },
        press(key, r) {
          const el = r ? byRef(r) : (document.activeElement || document.body);
          const codes = { Enter: 13, Escape: 27, Tab: 9, Backspace: 8, Space: 32, ArrowUp: 38, ArrowDown: 40, ArrowLeft: 37, ArrowRight: 39, PageUp: 33, PageDown: 34, Home: 36, End: 35, Delete: 46 };
          const k = { key: key === 'Space' ? ' ' : key, code: key, keyCode: codes[key] || 0, which: codes[key] || 0, bubbles: true, cancelable: true };
          setTimeout(() => { el.dispatchEvent(new KeyboardEvent('keydown', k)); el.dispatchEvent(new KeyboardEvent('keyup', k)); }, 0);
          return true;
        },
        scroll(arg) {
          if (/^@?e\d+$/.test(arg)) byRef(arg).scrollIntoView({ block: 'center', behavior: 'instant' });
          else if (arg === 'top') scrollTo(0, 0);
          else if (arg === 'bottom') scrollTo(0, document.documentElement.scrollHeight);
          else if (arg === 'up') scrollBy(0, -innerHeight * 0.8);
          else if (arg === 'down') scrollBy(0, innerHeight * 0.8);
          else scrollBy(0, +arg || 0);
          return { y: Math.round(scrollY), height: document.documentElement.scrollHeight, viewport: innerHeight };
        },
        icon() {
          const l = document.querySelector('link[rel~="icon"][sizes="32x32"],link[rel~="icon"],link[rel="apple-touch-icon"]');
          return l ? l.href : new URL('/favicon.ico', location.href).href;
        },
      };
    })();
    """#
}
