/**
 * SmartAgri - carte agricole interactive de la Côte d'Ivoire.
 * Trois affichages : saisons (selon la période choisie), types de sols,
 * météo du jour avec le verdict de semis. Un clic sur une région la sélectionne.
 *
 * Utilisation :
 *   const carte = new CarteAgricole(element, { region: 'vallee', parcelles: [], onRegion: (id) => {} });
 *   await carte.init();
 */
const PERIODES_COURTES = ['Mars - juin', 'Juil. - août', 'Sept. - nov.', 'Déc. - févr.'];

class CarteAgricole {
  constructor(el, opts = {}) {
    this.el = el;
    this.region = opts.region || 'vallee';
    this.parcelles = opts.parcelles || [];
    this.onRegion = opts.onRegion || (() => {});
    this.mode = opts.mode || 'saisons';
    this.periode = null;
    this.periodeCourante = null;
    this.data = null;
    this.meteo = null;
    this.meteoErreur = false;
  }

  async init() {
    this.el.innerHTML = '<section class="card"><div class="skeleton" style="height:420px"></div></section>';
    const now = await cached('regions-now', () => Api.regions());
    this.periodeCourante = now.periode.code;
    this.periode = this.periodeCourante;
    this.data = now;
    this.render();
    this.loadMeteo();
  }

  async loadMeteo() {
    try {
      const m = await cached('meteo-regions', () => Api.meteoRegions());
      this.meteo = Object.fromEntries(m.regions.map((r) => [r.id, r]));
    } catch {
      this.meteoErreur = true;
    }
    this.render();
  }

  async setPeriode(p) {
    this.periode = p;
    this.data = await cached(`regions-${p}`, () => Api.regions(p));
    this.render();
    this.onRegion(this.region, this.periode);
  }

  setRegion(id, notify = true) {
    this.region = id;
    this.render();
    if (notify) this.onRegion(id, this.periode);
  }

  setParcelles(ps) { this.parcelles = ps; this.render(); }

  info(id) { return this.data.regions.find((r) => r.id === id); }

  couleur(r) {
    if (this.mode === 'sols') return SOLS_CARTE[r.sol.code];
    if (this.mode === 'meteo') {
      const m = this.meteo && this.meteo[r.id];
      return VERDICTS[m ? m.verdict.code : 'inconnu'];
    }
    return ETATS[r.periode.etat];
  }

  legende() {
    if (this.mode === 'sols') {
      return [['F', 'Ferrallitiques fortement désaturés'], ['M', 'Ferrallitiques moyennement désaturés'], ['T', 'Ferrugineux tropicaux']]
        .map(([k, l]) => [SOLS_CARTE[k].c, l]);
    }
    if (this.mode === 'meteo') return ['favorable', 'arrosage', 'deconseille'].map((k) => [VERDICTS[k].c, VERDICTS[k].l]);
    return ['P', 'p', 's', 'S'].map((k) => [ETATS[k].c, ETATS[k].l]);
  }

  svg() {
    const C = CARTE_CI;
    const paths = this.data.regions.map((r) => {
      const geo = C.regions[r.id];
      const col = this.couleur(r);
      return `<path class="region" data-region="${r.id}" d="${geo.d}" fill="${col.c}" tabindex="0" role="button" aria-label="${esc(r.nom)}" aria-pressed="${r.id === this.region}"><title>${esc(r.nom)}</title></path>`;
    }).join('');
    const labels = this.data.regions.map((r) => {
      const g = C.regions[r.id];
      const col = this.couleur(r);
      const w = r.id === this.region ? 700 : 500;
      if (g.label.length === 1) return `<text x="${g.lx}" y="${g.ly}" fill="${col.t}" font-weight="${w}" text-anchor="middle">${esc(g.label[0])}</text>`;
      return `<text x="${g.lx}" y="${g.ly - 5}" fill="${col.t}" font-weight="${w}" text-anchor="middle"><tspan x="${g.lx}">${esc(g.label[0])}</tspan><tspan x="${g.lx}" dy="12">${esc(g.label[1])}</tspan></text>`;
    }).join('');
    const sel = C.regions[this.region];
    const villes = `<g pointer-events="none">
      <circle cx="${C.villes.Abidjan[0]}" cy="${C.villes.Abidjan[1]}" r="3.5" fill="#1C2420" stroke="#fff" stroke-width="1.5"/>
      <text x="${C.villes.Abidjan[0] + 6}" y="${C.villes.Abidjan[1] - 6}" font-size="10" font-weight="600" fill="#1C2420">Abidjan</text>
      <rect x="${C.villes.Yamoussoukro[0] - 3.5}" y="${C.villes.Yamoussoukro[1] - 3.5}" width="7" height="7" fill="#1C2420" stroke="#fff" stroke-width="1.5"/>
      <text x="${C.villes.Yamoussoukro[0] + 7}" y="${C.villes.Yamoussoukro[1] + 12}" font-size="10" font-weight="600" fill="#1C2420">Yamoussoukro</text></g>`;
    const markers = this.parcelles.map((p, i) => {
      let xy;
      if (p.latitude != null && p.longitude != null) xy = projeterSurCarte(p.latitude, p.longitude);
      else if (p.region && C.regions[p.region]) xy = [C.regions[p.region].lx + (i % 3) * 7 - 7, C.regions[p.region].ly + 14 + Math.floor(i / 3) * 7];
      if (!xy) return '';
      return `<circle cx="${xy[0].toFixed(1)}" cy="${xy[1].toFixed(1)}" r="4.5" fill="#F5F3EC" stroke="#17352A" stroke-width="2"><title>${esc(p.nom)}</title></circle>`;
    }).join('');
    return `<svg viewBox="0 0 ${C.width} ${C.height}" role="group" aria-label="Carte des districts de Côte d'Ivoire">
      ${paths}<path d="${sel.d}" fill="none" stroke="#17352A" stroke-width="2.6" stroke-linejoin="round" pointer-events="none"/>
      ${labels}${villes}<g pointer-events="none">${markers}</g></svg>`;
  }

  blocMeteo(r) {
    if (this.meteoErreur) return '<div class="box"><span class="v">Météo du jour</span><span class="small muted">Service météo indisponible pour le moment.</span></div>';
    const m = this.meteo && this.meteo[r.id];
    if (!m) return '<div class="box"><span class="v">Météo du jour</span><div class="skeleton" style="height:40px"></div></div>';
    const v = VERDICTS[m.verdict.code];
    return `<div class="box">
      <div class="row" style="justify-content:space-between;flex-wrap:wrap"><span class="v">Météo du jour à ${esc(r.chef_lieu)}</span>
      <span class="pill" style="background:${v.c};color:${v.t}">${esc(m.verdict.libelle)}</span></div>
      <div class="wx-mini">
        <div><span class="k">Temp.</span><span class="v">${Math.round(m.temperature_max)}° / ${Math.round(m.temperature_min)}°</span></div>
        <div><span class="k">Pluie</span><span class="v">${num(m.pluie_du_jour_mm)} mm</span></div>
        <div><span class="k">Sol</span><span class="v">${m.humidite_sol_pct == null ? 'n.d.' : num(m.humidite_sol_pct, 0) + ' %'}</span></div>
        <div><span class="k">7 jours</span><span class="v">${num(m.pluie_7j_prevus_mm, 0)} mm</span></div>
      </div>
      <span class="small" style="color:var(--ink-2)">${esc(m.verdict.explication)}</span></div>`;
  }

  render() {
    if (!this.data) return;
    const r = this.info(this.region);
    const etat = ETATS[r.periode.etat];
    const sol = SOLS_CARTE[r.sol.code];
    const options = [...this.data.regions].sort((a, b) => a.nom.localeCompare(b.nom, 'fr'))
      .map((x) => `<option value="${x.id}" ${x.id === this.region ? 'selected' : ''}>${esc(x.nom)}</option>`).join('');
    this.el.innerHTML = `
    <section class="card" aria-label="Carte agricole">
      <div class="row" style="justify-content:space-between;flex-wrap:wrap;gap:10px">
        <div><h2 class="h2">Carte agricole</h2><span class="k">Côte d'Ivoire, 12 districts</span></div>
        <div class="segmented" role="group" aria-label="Affichage de la carte">
          <button data-mode="saisons" aria-pressed="${this.mode === 'saisons'}">Saisons</button>
          <button data-mode="sols" aria-pressed="${this.mode === 'sols'}">Sols</button>
          <button data-mode="meteo" aria-pressed="${this.mode === 'meteo'}">Météo du jour</button>
        </div>
      </div>
      <div class="periods" role="group" aria-label="Période">
        ${PERIODES_COURTES.map((p, i) => `<button data-periode="${i}" aria-pressed="${i === this.periode}" title="${i === this.periodeCourante ? 'Période en cours' : ''}">${p}</button>`).join('')}
      </div>
      <div class="map-wrap">${this.svg()}<span class="map-tip" hidden></span></div>
      <div class="legend">${this.legende().map(([c, l]) => `<span><span class="sw" style="background:${c}"></span>${esc(l)}</span>`).join('')}</div>
    </section>
    <section class="card">
      <div class="row" style="justify-content:space-between;align-items:flex-start">
        <div style="display:flex;flex-direction:column;gap:4px"><span class="k">Région sélectionnée</span>
        <span style="font-family:var(--font-title);font-size:20px;font-weight:700">${esc(r.nom)}</span></div>
        <label><span class="sr-only">Choisir une région</span><select class="select" data-select style="min-height:40px;font-size:13px;max-width:180px">${options}</select></label>
      </div>
      <div class="facts">
        <div><span class="k">Chef-lieu</span><span class="v">${esc(r.chef_lieu)}</span></div>
        <div><span class="k">Zone climatique</span><span class="v">${esc(r.zone.nom)}</span></div>
        <div><span class="k">Pluies annuelles</span><span class="v">${esc(r.pluie_annuelle)}</span></div>
        <div><span class="k">Sol dominant</span><span class="v row" style="gap:6px"><span class="sw" style="background:${sol.c}"></span>${esc(r.sol.court)}</span></div>
      </div>
      ${this.blocMeteo(r)}
      <p class="note"><strong style="color:var(--ink)">${esc(r.sol.nom)}.</strong> ${esc(r.sol.description)}</p>
      <div style="display:flex;flex-direction:column;gap:10px;padding-top:12px;border-top:1px solid var(--line-2)">
        <div class="row" style="justify-content:space-between;flex-wrap:wrap;gap:8px"><span class="v">${esc(r.periode.libelle)}</span>
        <span class="pill" style="background:${etat.c};color:${etat.t}">${esc(r.periode.saison)}</span></div>
        <span class="k">Cultures et travaux possibles</span>
        <div class="chips">${r.cultures_possibles.map((c) => `<span class="tag">${esc(c)}</span>`).join('')}</div>
      </div>
    </section>`;
    this.bind();
  }

  bind() {
    const tip = this.el.querySelector('.map-tip');
    this.el.querySelectorAll('path.region').forEach((p) => {
      const id = p.dataset.region;
      p.addEventListener('click', () => this.setRegion(id));
      p.addEventListener('keydown', (e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); this.setRegion(id); } });
      p.addEventListener('mouseenter', () => {
        const g = CARTE_CI.regions[id];
        tip.textContent = this.info(id).nom;
        tip.style.left = `${(g.lx / CARTE_CI.width) * 100}%`;
        tip.style.top = `${(g.ly / CARTE_CI.height) * 100}%`;
        tip.hidden = id === this.region;
      });
      p.addEventListener('mouseleave', () => { tip.hidden = true; });
    });
    this.el.querySelectorAll('[data-mode]').forEach((b) => b.addEventListener('click', () => { this.mode = b.dataset.mode; this.render(); }));
    this.el.querySelectorAll('[data-periode]').forEach((b) => b.addEventListener('click', () => this.setPeriode(Number(b.dataset.periode))));
    this.el.querySelector('[data-select]').addEventListener('change', (e) => this.setRegion(e.target.value));
  }
}
