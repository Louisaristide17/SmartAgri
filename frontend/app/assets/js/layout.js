/**
 * SmartAgri - structure commune des pages : menu latéral, barre supérieure,
 * contrôle de session et données partagées (parcelles, région principale).
 */
const NAV_ITEMS = [
  { id: 'dashboard', label: 'Tableau de bord', href: 'dashboard.html' },
  { id: 'parcelles', label: 'Parcelles', href: 'parcelles.html' },
  { id: 'calendrier', label: 'Calendrier cultural', href: 'calendrier.html' },
  { id: 'meteo', label: 'Météo', href: 'meteo.html' },
  { id: 'conseiller', label: 'Conseiller', href: 'conseiller.html' },
];
const ROLES = { agriculteur: 'Exploitant', cooperative: 'Coopérative', conseiller: 'Conseiller agricole', chercheur: 'Chercheur' };

const Shell = {
  init(active) {
    if (!Auth.isLoggedIn()) { window.location.replace(loginUrl()); return false; }
    const user = Auth.getUser() || {};
    const sidebar = document.getElementById('sidebar');
    sidebar.innerHTML = `
      <div class="brand">${LOGO}<div><span class="brand-name">SmartAgri</span><span class="brand-sub">Côte d'Ivoire</span></div></div>
      <nav class="nav" aria-label="Navigation principale">
        ${NAV_ITEMS.map((n) => `<a href="${n.href}" ${n.id === active ? 'aria-current="page"' : ''}>${ICONS[n.id]}${n.label}</a>`).join('')}
      </nav>
      <div class="season-box" id="season-box" aria-live="polite"><span class="k">Saison en cours</span><strong>&nbsp;</strong><span>&nbsp;</span></div>
      <div class="user-box">
        <div class="avatar" aria-hidden="true">${esc(initials(user))}</div>
        <div><span class="name">${esc(user.firstname || '')} ${esc((user.lastname || '').charAt(0))}.</span><span class="role">${esc(ROLES[user.role] || 'Exploitant')}</span></div>
        <button class="logout" id="btn-logout" aria-label="Se déconnecter" title="Se déconnecter">${ICONS.logout}</button>
      </div>`;
    document.getElementById('topbar').innerHTML = `
      <button class="btn btn-icon menu-toggle" id="menu-toggle" aria-label="Ouvrir le menu">${ICONS.menu}</button>
      <label class="search">${ICONS.search}<span class="sr-only">Rechercher une parcelle</span>
        <input id="global-search" type="search" placeholder="Rechercher une parcelle ou une culture"></label>
      <span class="date">${todayLabel()}</span>`;
    document.getElementById('btn-logout').addEventListener('click', () => Auth.logout());
    document.getElementById('menu-toggle').addEventListener('click', () => sidebar.classList.toggle('open'));
    document.getElementById('global-search').addEventListener('keydown', (e) => {
      if (e.key === 'Enter' && e.target.value.trim()) window.location.href = `parcelles.html?q=${encodeURIComponent(e.target.value.trim())}`;
    });
    this.fillSeason();
    return true;
  },

  parcelles() { return cached('parcelles', Api.parcelles); },
  resetParcelles() { delete cache.parcelles; },

  /** Région où l'utilisateur a le plus de surface ; Vallée du Bandama par défaut. */
  async mainRegion() {
    try {
      const ps = await this.parcelles();
      const area = {};
      ps.forEach((p) => { if (p.region) area[p.region] = (area[p.region] || 0) + p.superficie; });
      const best = Object.entries(area).sort((a, b) => b[1] - a[1])[0];
      return best ? best[0] : 'vallee';
    } catch { return 'vallee'; }
  },

  async fillSeason() {
    try {
      const [key, data] = await Promise.all([this.mainRegion(), cached('regions-now', () => Api.regions())]);
      const r = data.regions.find((x) => x.id === key);
      const box = document.getElementById('season-box');
      box.innerHTML = `<span class="k">Saison en cours, ${esc(r.nom)}</span><strong>${esc(r.periode.saison)}</strong><span>${esc(data.periode.libelle)}</span>`;
    } catch { document.getElementById('season-box').style.visibility = 'hidden'; }
  },
};

/** Remplit une liste déroulante avec les 12 régions, triées par nom. */
async function fillRegionSelect(select, selected) {
  const data = await cached('regions-now', () => Api.regions());
  const sorted = [...data.regions].sort((a, b) => a.nom.localeCompare(b.nom, 'fr'));
  select.innerHTML = sorted.map((r) => `<option value="${r.id}" ${r.id === selected ? 'selected' : ''}>${esc(r.nom)} (${esc(r.chef_lieu)})</option>`).join('');
  return data;
}
