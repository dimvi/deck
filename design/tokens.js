/* ════════════════════════════════════════════════════════════════
   Single source of design tokens. These objects generate both the CSS variables and the documentation tables.
   tools/gen-tokens.mjs turns them into Sources/DeckApp/Design/Tokens.swift.
   ════════════════════════════════════════════════════════════════ */

// Layer 1 · primitive tokens
const PRIMITIVE = {
  'n-0':'#FFFFFF','n-25':'#FAFAFA','n-50':'#F4F4F4','n-100':'#EBEBEB','n-150':'#E0E0E0','n-200':'#D4D4D4',
  'n-300':'#A3A3A3','n-400':'#8A8A8A','n-500':'#6F6F6F','n-600':'#525252','n-700':'#3A3A3A','n-800':'#2A2A2A',
  'n-850':'#212121','n-900':'#181818','n-950':'#111111','n-1000':'#0A0A0A',
  'y-50':'#FFFBE6','y-100':'#FFF4C2','y-200':'#FFE98A','y-300':'#FFDD47','y-400':'#FFD000',
  'y-500':'#EBBC00','y-600':'#C29A00','y-700':'#8F7100','y-800':'#5C4900','y-900':'#2E2500',
  'r-50':'#FFF1F1','r-400':'#FF6369','r-500':'#E5484D','r-900':'#3B1214',
  'g-50':'#EFFBF4','g-400':'#3DD68C','g-500':'#2F9E62','g-900':'#0F2E1E',
};

// Layer 2 · semantic tokens [light, dark, usage]
const SEMANTIC = {
  'bg-chrome':      ['n-50','n-950','window background, sidebar'],
  'bg-surface':     ['n-0','n-900','web page card, system pages'],
  'bg-raised':      ['n-0','n-800','popovers, sheets, toasts, tooltips (one step lighter in dark mode so they stand out from dark pages)'],
  'bg-elevated':    ['n-0','n-800','active tab, selected segment'],
  'bg-field':       ['rgba(0,0,0,.045)','rgba(255,255,255,.06)','text fields, chips'],
  'bg-hover':       ['rgba(0,0,0,.04)','rgba(255,255,255,.05)','hovered item'],
  'bg-pressed':     ['rgba(0,0,0,.075)','rgba(255,255,255,.09)','pressed'],
  'bg-highlight':   ['y-100','rgba(255,208,0,.14)','keyboard-selected item, agent activity tile'],
  'bg-scrim':       ['rgba(0,0,0,.22)','rgba(0,0,0,.58)','scrim behind sheets'],
  'border-subtle':  ['rgba(0,0,0,.07)','rgba(255,255,255,.07)','dividers'],
  'border-default': ['rgba(0,0,0,.12)','rgba(255,255,255,.12)','secondary buttons, keycap borders'],
  'text-primary':   ['n-900','n-100','body text'],
  'text-secondary': ['n-500','n-300','secondary text, sleeping tabs'],
  'text-tertiary':  ['n-400','n-500','section titles, metadata, placeholders'],
  'primary':        ['y-400','y-400','primary buttons, progress, toggles'],
  'primary-hover':  ['y-300','y-300','primary button hover'],
  'primary-pressed':['y-500','y-500','primary button pressed'],
  'primary-fg':     ['n-1000','n-1000','text on yellow (always black)'],
  'primary-text':   ['y-700','y-300','yellow used as text (contrast 4.5:1 or more)'],
  'agent':          ['y-400','y-400','agent badge, target outline'],
  'agent-halo':     ['rgba(255,208,0,.30)','rgba(255,208,0,.24)','glow around the agent target'],
  'agent-edge':     ['y-400','rgba(255,208,0,.6)','border of a page an agent is acting on'],
  'agent-glow':     ['rgba(255,196,0,.32)','rgba(255,208,0,.12)','inner glow of a page an agent is acting on'],
  'focus-border':   ['y-600','y-400','focus ring inner line'],
  'focus-halo':     ['rgba(255,208,0,.42)','rgba(255,208,0,.30)','focus ring glow'],
  'danger':         ['r-500','r-400','errors, insecure connections'],
  'danger-subtle':  ['r-50','r-900','error background'],
  'success':        ['g-500','g-400','success'],
  'selection':      ['y-200','y-800','text selection, find results'],
  'secret':         ['#7C3AED','#A78BFA','private tab icon, private chip text'],
  'secret-soft':    ['rgba(124,58,237,.10)','rgba(167,139,250,.14)','private tab row background, private chip background'],
  'secret-chrome':  ['#ECE8F5','#17131F','window background (sidebar, toolbar) while a private tab is shown'],
  'secret-field':   ['rgba(124,58,237,.09)','rgba(167,139,250,.12)','address bar background while a private tab is shown'],
  'shadow-xs':      ['0 1px 2px rgba(0,0,0,.07), 0 0 0 .5px rgba(0,0,0,.07)','0 1px 2px rgba(0,0,0,.5), inset 0 .5px 0 rgba(255,255,255,.08)','active tab, selected segment'],
  'shadow-1':       ['0 10px 28px -8px rgba(0,0,0,.16), 0 0 0 .5px rgba(0,0,0,.09)','0 12px 32px -8px rgba(0,0,0,.7), 0 0 0 .5px rgba(255,255,255,.16)','popovers, find bar, toasts'],
  'shadow-2':       ['0 24px 56px -12px rgba(0,0,0,.28), 0 0 0 .5px rgba(0,0,0,.12)','0 28px 64px -12px rgba(0,0,0,.85), 0 0 0 .5px rgba(255,255,255,.16)','sheets, windows'],
};

// Colors used only in docs and sample web pages (not part of the design system, not listed in tables)
const DOCONLY = {
  'stage':['linear-gradient(160deg,#E7E6E3,#D9D8D4)','linear-gradient(160deg,#1A1A1A,#0C0C0C)'],
  'p-bg':['#FFFFFF','#18191B'],'p-text':['#1F2328','#E6E8EA'],'p-muted':['#6B7280','#9AA0A6'],
  'p-line':['#EEF0F2','#26282B'],'p-accent':['#0F766E','#1F6B63'],'p-accent-fg':['#FFFFFF','#E6F4F1'],'p-soft':['#F3F5F6','#212326'],
};

// macOS materials [NSVisualEffectView.Material, blendingMode, solid fallback semantic token, usage]
// The solid fallback is used in HTML mockups and with Reduce Transparency. Text on materials and the active tab use semantic tokens directly.
const MATERIAL = {
  'mat-chrome':  ['.sidebar','.behindWindow','bg-chrome','window frame, sidebar'],
  'mat-popover': ['.popover','.withinWindow','bg-raised','address suggestions, downloads popover'],
  'mat-tooltip': ['.toolTip','.withinWindow','bg-raised','tooltips'],
};

const TYPE = { // [font, letter-spacing, usage]
  'clock':      ['200 96px/96px var(--font-ui)','-0.04em','new tab clock'],
  'display':    ['600 24px/30px var(--font-ui)','-0.02em','system page title'],
  'title':      ['600 15px/21px var(--font-ui)','-0.01em','sheet title'],
  'body':       ['400 13px/18px var(--font-ui)','-0.005em','tab titles, menus, default text'],
  'body-strong':['600 13px/18px var(--font-ui)','-0.005em','emphasis, buttons'],
  'small':      ['400 12px/17px var(--font-ui)','0','descriptions, secondary info'],
  'caption':    ['500 11px/14px var(--font-ui)','0','metadata, status'],
  'label':      ['600 11px/14px var(--font-ui)','0','section titles'],
  'mono':       ['500 11px/14px var(--font-mono)','0','agent refs (@e12), error codes'],
};
const SPACE  = {'s-0-5':'2px','s-1':'4px','s-1-5':'6px','s-2':'8px','s-2-5':'10px','s-3':'12px','s-4':'16px','s-5':'20px','s-6':'24px','s-8':'32px','s-10':'40px'};
const RADIUS = {'r-xs':'6px','r-sm':'10px','r-md':'12px','r-lg':'16px','r-xl':'22px','r-full':'999px'};
const MOTION = {'dur-fast':'120ms','dur-base':'180ms','dur-slow':'260ms','dur-spin':'800ms','dur-pulse':'1800ms',
  'ease':'cubic-bezier(.2,0,0,1)','ease-out':'cubic-bezier(0,0,.2,1)'};

// Layer 3 · component tokens (reference semantic tokens only)
const COMPONENT = {
  'window-radius':'20px','top-bar-height':'40px','sidebar-width':'240px','sidebar-pad':'var(--s-2-5)',
  'page-inset':'var(--s-2)','page-radius':'var(--r-md)',
  'tab-height':'32px','tab-radius':'var(--r-sm)','tab-bg-hover':'var(--bg-hover)','tab-bg-active':'var(--bg-elevated)','tab-shadow-active':'var(--shadow-xs)',
  'fav-size':'16px','fav-radius':'4px',
  'field-height':'32px','field-radius':'var(--r-sm)','field-bg':'var(--bg-field)',
  'btn-height-sm':'24px','btn-height-md':'30px','btn-height-lg':'36px','btn-radius':'var(--r-sm)',
  'icon-btn':'28px','icon-sm':'12px','icon-md':'16px',
  'popover-radius':'var(--r-lg)','popover-pad':'var(--s-1-5)','sheet-radius':'var(--r-xl)',
  'focus-shadow':'0 0 0 1px var(--focus-border), 0 0 0 4px var(--focus-halo)',
  'agent-badge':'18px','agent-target':'0 0 0 2px var(--agent), 0 0 0 7px var(--agent-halo)',
  'agent-page-glow':'inset 0 0 0 1.5px var(--agent-edge), inset 0 0 24px var(--agent-glow)',
  'progress-height':'3px',
};

(function inject(){
  const raw = v => /^(#|rgba|[0-9]|inset|linear)/.test(v);
  const ref = v => raw(v) ? v : `var(--${v})`;
  const decl = o => Object.entries(o).map(([k,v]) => `--${k}:${v};`).join('');
  const root = decl(PRIMITIVE) + decl(SPACE) + decl(RADIUS) + decl(MOTION)
    + '--font-ui:"Pretendard Variable",Pretendard,-apple-system,BlinkMacSystemFont,sans-serif;'
    + '--font-mono:ui-monospace,"SF Mono",Menlo,monospace;'
    + Object.entries(TYPE).map(([k,[f,ls]]) => `--type-${k}:${f};--ls-${k}:${ls};`).join('');
  const theme = i => Object.entries(SEMANTIC).map(([k,v]) => `--${k}:${ref(v[i])};`).join('')
    + Object.entries(DOCONLY).map(([k,v]) => `--${k}:${v[i]};`).join('') + decl(COMPONENT);
  document.head.insertAdjacentHTML('beforeend',
    `<style>:root{${root}}.t-light{${theme(0)}color-scheme:light}.t-dark{${theme(1)}color-scheme:dark}</style>`);
})();
