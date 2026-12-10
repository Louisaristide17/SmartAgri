/* Météo agricole : météo réelle du chef-lieu de la région et verdict de semis. */
(async function () {
  if (!Shell.init('meteo')) return;
  const page = document.getElementById('page');
  const params = new URLSearchParams(window.location.search);
  let region = params.get('region') || await Shell.mainRegion();

  page.innerHTML = `
    <div class="page-head"><div><span class="k">Météo agricole</span><h1 class="title" id="titre">&nbsp;</h1>
      <p class="lead" id="sous-titre">&nbsp;</p></div>
      <label class="field"><span class="label">Région</span><select class="select" id="region" style="min-width:240px"></select></label></div>
    <div id="corps" style="display:flex;flex-direction:column;gap:20px"></div>`;
  const select = document.getElementById('region');
  await fillRegionSelect(select, region).catch((e) => toast(e.message, 'error'));
  select.addEventListener('change', () => { region = select.value; afficher(); history.replaceState(null, '', `?region=${region}`); });

  async function afficher() {
    const corps = document.getElementById('corps');
    corps.innerHTML = '<div class="skeleton" style="height:70px"></div><div class="skeleton" style="height:220px"></div>';
    let f;
    try { f = await cached(`fiche-${region}`, () => Api.region(region)); }
    catch (e) { corps.innerHTML = `<p class="empty">${esc(e.message)}</p>`; return; }
    document.getElementById('titre').textContent = `${f.chef_lieu}, ${f.nom}`;
    document.getElementById('sous-titre').textContent = `Prévisions sur 7 jours et repères de saison pour la zone ${f.zone.nom}.`;
    const mois = new Date().getMonth();
    const total = f.pluie_normale_mm.reduce((a, b) => a + b, 0);
    const normales = `<section class="card" style="flex:3 1 360px;min-width:0">
        <div class="card-head"><h2 class="h2">Pluies moyennes par mois</h2><span class="k">Environ ${num(total, 0)} mm par an</span></div>
        <div class="bars">${f.pluie_normale_mm.map((v, i) => `<div><span class="bar ${i === mois ? 'now' : ''}" style="height:${Math.max(3, Math.round(v / 500 * 120))}px" title="${MOIS_LONG[i]} : ${v} mm"></span><span class="k">${MOIS[i].charAt(0)}</span></div>`).join('')}</div>
        <span class="small muted">Normales indicatives pour la zone.</span></section>`;
    const saison = `<section class="card" style="flex:2 1 260px;min-width:0;background:var(--ochre-100);border-color:var(--ochre-100)">
        <h2 class="h2" style="color:var(--ochre-900)">En ce moment : ${esc(f.periode.saison.toLowerCase())}</h2>
        <span class="small" style="color:var(--ochre-900)">Cultures et travaux de la période :</span>
        <div class="chips">${f.cultures_possibles.map((c) => `<span class="tag" style="background:#fff">${esc(c)}</span>`).join('')}</div>
        <a href="conseiller.html?region=${region}" class="small" style="font-weight:600">Demander conseil pour cette région</a></section>`;

    if (!f.meteo) {
      corps.innerHTML = `<div class="alert alert-ochre">${ICONS.alert}<div><strong>Météo indisponible</strong><p class="small">Le service météo ne répond pas pour le moment. Réessayez dans quelques minutes.</p></div></div>
        <div class="row" style="flex-wrap:wrap;gap:16px;align-items:stretch">${normales}${saison}</div>`;
      return;
    }
    const m = f.meteo;
    const v = VERDICTS[m.verdict.code];
    const auj = m.previsions[0] || {};
    corps.innerHTML = `
      <div class="alert ${v.cls}">${ICONS.leaf}<div style="display:flex;flex-direction:column;gap:2px">
        <strong style="font-size:15px">Aujourd'hui : ${esc(m.verdict.libelle)}</strong><span class="small">${esc(m.verdict.explication)}</span></div></div>
      <div class="row" style="flex-wrap:wrap;gap:16px;align-items:stretch">
        <section class="wx-today">
          <span class="k">Aujourd'hui${auj.code_meteo != null ? ', ' + esc(weatherLabel(auj.code_meteo).toLowerCase()) : ''}</span>
          <div class="row" style="gap:16px"><span style="color:var(--ochre-300)">${weatherIcon(auj.code_meteo)}</span><span class="big">${Math.round(m.temperature_max)}°</span><span class="small" style="color:#C9D8CF">min. ${Math.round(m.temperature_min)}°</span></div>
          <div class="grid3">
            <div><span class="k">Humidité de l'air</span><div class="v" style="color:#fff">${m.humidite_air_pct ?? 'n.d.'} %</div></div>
            <div><span class="k">Humidité du sol</span><div class="v" style="color:#fff">${m.humidite_sol_pct == null ? 'n.d.' : num(m.humidite_sol_pct, 0) + ' %'}</div></div>
            <div><span class="k">Pluie du jour</span><div class="v" style="color:#fff">${num(m.pluie_du_jour_mm)} mm</div></div>
          </div>
        </section>
        <section class="card" style="flex:2 1 380px;min-width:0">
          <div class="card-head"><h2 class="h2">Prochains jours</h2><span class="k">Pluie des 7 derniers jours : ${num(m.pluie_7j_passes_mm, 0)} mm</span></div>
          <div class="days">${m.previsions.map((d) => `<div class="day"><span class="k">${dayLabel(d.date)}</span>
            <span style="color:var(--green-700)">${weatherIcon(d.code_meteo)}</span><span class="t">${Math.round(d.temperature_max)}°</span>
            <span class="small muted">${Math.round(d.temperature_min)}°</span><span class="rain ${d.pluie_mm > 0.5 ? 'wet' : ''}">${num(d.pluie_mm)} mm</span></div>`).join('')}</div>
          <span class="small muted">Source : Open-Meteo, données mises à jour toutes les 30 minutes.</span>
        </section>
      </div>
      <div class="row" style="flex-wrap:wrap;gap:16px;align-items:stretch">${normales}${saison}</div>`;
  }
  afficher();
})();
