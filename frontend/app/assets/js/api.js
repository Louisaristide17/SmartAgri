/**
 * SmartAgri - client de l'API et fonctions communes.
 * Adresse de l'API : le serveur local quand l'interface est ouverte sur ce poste,
 * le serveur en ligne sinon. window.SMARTAGRI_API, défini avant ce fichier, a priorité.
 */
const API_EN_LIGNE = 'https://smartagri-api.vercel.app';
const INTERFACE_LOCALE = ['localhost', '127.0.0.1', ''].includes(window.location.hostname);
const API_BASE = window.SMARTAGRI_API || (INTERFACE_LOCALE ? 'http://localhost:8000' : API_EN_LIGNE);

/* Installation possible comme application (manifeste et service worker à la racine de frontend). */
if ('serviceWorker' in navigator && window.location.protocol.startsWith('http') && document.currentScript) {
  const swUrl = new URL('../../../sw.js', document.currentScript.src);
  window.addEventListener('load', () => navigator.serviceWorker.register(swUrl).catch(() => {}));
}

/* ── Session ─────────────────────────────────────────────── */
const Auth = {
  getToken() { return localStorage.getItem('smartagri_token'); },
  setToken(t) { localStorage.setItem('smartagri_token', t); },
  getUser() {
    try { return JSON.parse(localStorage.getItem('smartagri_user')); } catch { return null; }
  },
  setUser(u) { localStorage.setItem('smartagri_user', JSON.stringify(u)); },
  isLoggedIn() { return !!this.getToken(); },
  logout() {
    localStorage.removeItem('smartagri_token');
    localStorage.removeItem('smartagri_user');
    window.location.replace(loginUrl());
  },
};

function loginUrl() {
  const href = window.location.href;
  return href.includes('/app/pages/') ? href.split('/app/pages/')[0] + '/login/index.html' : '../login/index.html';
}

/* ── Requêtes ────────────────────────────────────────────── */
async function request(method, path, body = null, auth = true) {
  const headers = { 'Content-Type': 'application/json' };
  if (auth) {
    const token = Auth.getToken();
    if (!token) { Auth.logout(); throw new Error('Session expirée.'); }
    headers.Authorization = `Bearer ${token}`;
  }
  let response;
  // En ligne, un incident réseau passager est réessayé avant d'abandonner.
  const essais = INTERFACE_LOCALE ? 1 : 3;
  for (let i = 1; ; i++) {
    try {
      response = await fetch(`${API_BASE}${path}`, { method, headers, body: body ? JSON.stringify(body) : undefined });
      break;
    } catch {
      if (i >= essais) throw new Error("Impossible de joindre le serveur SmartAgri. Vérifiez qu'il est démarré.");
      await new Promise((r) => setTimeout(r, 3000));
    }
  }
  if (response.status === 401 && auth) { Auth.logout(); throw new Error('Session expirée.'); }
  if (response.status === 204) return null;
  const data = await response.json().catch(() => null);
  if (!response.ok) {
    const detail = data && data.detail;
    throw new Error(Array.isArray(detail) ? detail.map((e) => e.msg.replace(/^Value error, /, '')).join(' ') : (detail || 'Une erreur est survenue.'));
  }
  return data;
}

const Api = {
  register: (payload) => request('POST', '/api/auth/register', payload, false),
  login: (email, password) => request('POST', '/api/auth/login', { email, password }, false),
  me: () => request('GET', '/api/auth/me'),

  parcelles: () => request('GET', '/api/parcelles/'),
  createParcelle: (p) => request('POST', '/api/parcelles/', p),
  updateParcelle: (id, p) => request('PUT', `/api/parcelles/${id}`, p),
  deleteParcelle: (id) => request('DELETE', `/api/parcelles/${id}`),

  predict: (p) => request('POST', '/api/prediction/', p),

  regions: (periode) => request('GET', `/api/carte/regions${periode == null ? '' : `?periode=${periode}`}`, null, false),
  region: (id, periode) => request('GET', `/api/carte/regions/${id}${periode == null ? '' : `?periode=${periode}`}`, null, false),
  meteoRegions: () => request('GET', '/api/carte/meteo', null, false),

  sendMessage: (content, region, periode) => request('POST', '/api/agribot/message', { content, region, periode }),
  history: () => request('GET', '/api/agribot/historique'),
  clearHistory: () => request('DELETE', '/api/agribot/historique'),
};

/* Cache en mémoire pour les données qui changent peu. */
const cache = {};
function cached(key, loader) {
  if (!cache[key]) cache[key] = loader().catch((e) => { delete cache[key]; throw e; });
  return cache[key];
}

/* ── Référentiels d'affichage ────────────────────────────── */
const CULTURES = {
  mais: 'Maïs', riz: 'Riz', arachide: 'Arachide', sorgho: 'Sorgho', mil: 'Mil', coton: 'Coton',
  manioc: 'Manioc', igname: 'Igname', cacao: 'Cacao', cafe: 'Café', anacarde: 'Anacarde',
  hevea: 'Hévéa', banane: 'Banane plantain', maraichage: 'Maraîchage', niebe: 'Niébé',
};
/* Mots qui relient une culture de parcelle aux lignes du calendrier cultural. */
const CULTURE_CALENDRIER = {
  mais: ['Maïs'], riz: ['Riz'], arachide: ['Arachide'], sorgho: ['Sorgho'], mil: ['mil', 'Sorgho et mil'],
  coton: ['Coton'], manioc: ['Manioc'], igname: ['Igname'], cacao: ['Cacao'], cafe: ['Café'],
  anacarde: ['Anacarde'], banane: ['Banane'], maraichage: ['Maraîchage', 'Oignon'], hevea: [], niebe: [],
};
const TYPES_SOL = { sableux: 'Sableux', argileux: 'Argileux', limoneux: 'Limoneux', lateritique: 'Latéritique' };
const STATUTS = { active: 'En culture', en_repos: 'En repos', recoltee: 'Récoltée' };
const MOIS = ['Janv.', 'Févr.', 'Mars', 'Avr.', 'Mai', 'Juin', 'Juil.', 'Août', 'Sept.', 'Oct.', 'Nov.', 'Déc.'];
const MOIS_LONG = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
const ETATS = {
  P: { c: '#2F6B4F', t: '#FFFFFF', l: 'Saison des pluies' },
  p: { c: '#9CC5AC', t: '#17352A', l: 'Pluies modérées' },
  s: { c: '#E9D6AC', t: '#3B2A12', l: 'Petite saison sèche' },
  S: { c: '#C98D45', t: '#1C2420', l: 'Saison sèche' },
};
const SOLS_CARTE = {
  F: { c: '#8E3B23', t: '#FFFFFF' },
  M: { c: '#CF8452', t: '#1C2420' },
  T: { c: '#EBCB96', t: '#1C2420' },
};
const VERDICTS = {
  favorable: { c: '#2F6B4F', t: '#FFFFFF', cls: 'alert-green', l: 'Favorable pour semer' },
  arrosage: { c: '#E2C48B', t: '#3B2A12', cls: 'alert-ochre', l: 'Possible avec arrosage' },
  deconseille: { c: '#A8552F', t: '#FFFFFF', cls: 'alert-red', l: 'Déconseillé sans irrigation' },
  inconnu: { c: '#D6D1C2', t: '#1C2420', cls: 'alert-ochre', l: 'Météo indisponible' },
};

/* ── Outils ──────────────────────────────────────────────── */
function esc(v) {
  return String(v ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}
function num(v, digits = 1) {
  return Number(v).toLocaleString('fr-FR', { maximumFractionDigits: digits });
}
function initials(u) {
  return ((u?.firstname?.[0] || '') + (u?.lastname?.[0] || '')).toUpperCase() || 'SA';
}
function todayLabel() {
  const s = new Date().toLocaleDateString('fr-FR', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
  return s.charAt(0).toUpperCase() + s.slice(1);
}
function dayLabel(iso) {
  const d = new Date(iso + 'T12:00:00');
  const s = d.toLocaleDateString('fr-FR', { weekday: 'short' });
  return s.charAt(0).toUpperCase() + s.slice(1);
}

/** Mise en forme légère d'un texte du conseiller : paragraphes, listes à tirets, gras. */
function formatAnswer(text) {
  const blocks = esc(text).replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>').split(/\n{2,}/);
  return blocks.map((b) => {
    const lines = b.split('\n');
    const items = lines.filter((l) => /^\s*([-*]|\d+[.)])\s+/.test(l));
    if (items.length && items.length >= lines.length - 1) {
      const head = lines.length > items.length ? `<p>${lines[0]}</p>` : '';
      return head + '<ul>' + items.map((l) => `<li>${l.replace(/^\s*([-*]|\d+[.)])\s+/, '')}</li>`).join('') + '</ul>';
    }
    return `<p>${lines.join('<br>')}</p>`;
  }).join('');
}

function toast(message, type = 'success') {
  let box = document.querySelector('.toasts');
  if (!box) { box = document.createElement('div'); box.className = 'toasts'; box.setAttribute('role', 'status'); document.body.appendChild(box); }
  const t = document.createElement('div');
  t.className = `toast ${type}`;
  t.textContent = message;
  box.appendChild(t);
  setTimeout(() => t.remove(), 4000);
}

function setLoading(btn, loading) {
  if (loading) { btn.dataset.label = btn.innerHTML; btn.disabled = true; btn.innerHTML = '<span class="spinner" aria-hidden="true"></span><span class="sr-only">Chargement</span>'; }
  else { btn.disabled = false; if (btn.dataset.label) btn.innerHTML = btn.dataset.label; }
}

/** Fenêtre modale simple. Renvoie l'élément de la fenêtre et une fonction de fermeture. */
function openModal(title, bodyHtml, footHtml) {
  const back = document.createElement('div');
  back.className = 'modal-back';
  back.innerHTML = `<div class="modal" role="dialog" aria-modal="true" aria-labelledby="modal-title">
    <div class="modal-head"><h2 class="h2" id="modal-title" style="font-size:18px">${esc(title)}</h2>
    <button class="btn btn-icon" data-close aria-label="Fermer">${ICONS.close}</button></div>
    <div class="modal-body">${bodyHtml}</div>${footHtml ? `<div class="modal-foot">${footHtml}</div>` : ''}</div>`;
  const close = () => { back.remove(); document.removeEventListener('keydown', onKey); };
  const onKey = (e) => { if (e.key === 'Escape') close(); };
  back.addEventListener('click', (e) => { if (e.target === back || e.target.closest('[data-close]')) close(); });
  document.addEventListener('keydown', onKey);
  document.body.appendChild(back);
  back.querySelector('input, select, textarea, button:not([data-close])')?.focus();
  return { el: back.querySelector('.modal'), close };
}

/* Pictogrammes au trait, sans dépendance externe. */
const svg = (d, size = 18) => `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${d}</svg>`;
const ICONS = {
  dashboard: svg('<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>'),
  parcelles: svg('<path d="M3 7l6-3 6 3 6-3v13l-6 3-6-3-6 3z"/><path d="M9 4v13M15 7v13"/>'),
  calendrier: svg('<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>'),
  meteo: svg('<path d="M7 18a5 5 0 1 1 1-9.9A6 6 0 0 1 19 10a4 4 0 0 1-1 8z"/>'),
  conseiller: svg('<path d="M4 5h16v11H9l-5 4z"/>'),
  logout: svg('<path d="M15 4h4v16h-4M10 8l-4 4 4 4M6 12h10"/>'),
  menu: svg('<path d="M4 6h16M4 12h16M4 18h16"/>'),
  close: svg('<path d="M6 6l12 12M18 6L6 18"/>'),
  plus: svg('<path d="M12 5v14M5 12h14"/>'),
  search: svg('<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/>', 16),
  leaf: svg('<path d="M12 22V12M12 12c0-5 3-8 8-8 0 5-3 8-8 8zM12 15c0-4-2.5-6.5-7-6.5 0 4 2.5 6.5 7 6.5z"/>', 22),
  alert: svg('<path d="M12 3l10 18H2z"/><path d="M12 10v5M12 18v.5"/>', 20),
  drop: svg('<path d="M12 3s6 7 6 11a6 6 0 0 1-12 0c0-4 6-11 6-11z"/>', 20),
  sun: svg('<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>', 26),
  cloud: svg('<path d="M7 18a5 5 0 1 1 1-9.9A6 6 0 0 1 19 10a4 4 0 0 1-1 8z"/>', 26),
  rain: svg('<path d="M7 15a5 5 0 1 1 1-9.9A6 6 0 0 1 19 7a4 4 0 0 1-1 8z"/><path d="M8 19l-1 2M12 19l-1 2M16 19l-1 2"/>', 26),
  storm: svg('<path d="M7 15a5 5 0 1 1 1-9.9A6 6 0 0 1 19 7a4 4 0 0 1-1 8z"/><path d="M12 15l-2 4h3l-2 4"/>', 26),
  send: svg('<path d="M5 12h14M13 6l6 6-6 6"/>'),
};
const LOGO = '<svg width="34" height="34" viewBox="0 0 32 32" aria-hidden="true"><rect width="32" height="32" rx="9" fill="#F5F3EC"/><path d="M8 22c6 0 10-3 12-10M8 22c0-6 4-11 14-12-1 8-5 12-14 12z" fill="none" stroke="#17352A" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>';

/** Pictogramme selon le code météo WMO. */
function weatherIcon(code) {
  if (code == null) return ICONS.cloud;
  if (code <= 1) return ICONS.sun;
  if (code <= 48) return ICONS.cloud;
  if (code >= 95) return ICONS.storm;
  return ICONS.rain;
}
function weatherLabel(code) {
  if (code == null) return '';
  if (code === 0) return 'Ciel dégagé';
  if (code <= 2) return 'Peu nuageux';
  if (code <= 3) return 'Couvert';
  if (code <= 48) return 'Brumeux';
  if (code <= 67) return 'Pluie';
  if (code <= 82) return 'Averses';
  return 'Orages';
}
