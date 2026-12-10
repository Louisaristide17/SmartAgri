/* Parcelles : liste, création, modification, suppression, estimation de rendement, carte. */
(async function () {
  if (!Shell.init('parcelles')) return;
  const page = document.getElementById('page');
  const params = new URLSearchParams(window.location.search);
  let parcelles = [];
  let filtre = params.get('q') || '';
  let carte;

  page.innerHTML = `
    <div class="page-head"><div><span class="k">Parcelles</span><h1 class="title">Mes parcelles</h1>
      <p class="lead" id="resume">Chargement de vos parcelles.</p></div>
      <button class="btn btn-primary" id="btn-new">${ICONS.plus}Nouvelle parcelle</button></div>
    <label class="search" style="flex:none;max-width:420px">${ICONS.search}<span class="sr-only">Filtrer les parcelles</span>
      <input id="filtre" type="search" placeholder="Filtrer par nom, culture ou ville" value="${esc(filtre)}"></label>
    <div class="grid-auto" id="cards" style="grid-template-columns:repeat(auto-fill,minmax(260px,1fr))"></div>`;

  document.getElementById('btn-new').addEventListener('click', () => formulaire());
  document.getElementById('filtre').addEventListener('input', (e) => { filtre = e.target.value; afficher(); });

  const regionsData = await cached('regions-now', () => Api.regions()).catch(() => ({ regions: [] }));
  const nomRegion = (id) => (regionsData.regions.find((r) => r.id === id) || {}).nom || 'Région non renseignée';

  async function charger() {
    Shell.resetParcelles();
    try { parcelles = await Shell.parcelles(); } catch (e) { toast(e.message, 'error'); parcelles = []; }
    afficher();
    if (carte) carte.setParcelles(parcelles);
  }

  function afficher() {
    const surface = parcelles.reduce((s, p) => s + p.superficie, 0);
    document.getElementById('resume').textContent = parcelles.length
      ? `${parcelles.length} parcelle${parcelles.length > 1 ? 's' : ''}, ${num(surface)} ha. Choisissez une parcelle pour voir sa région sur la carte.`
      : 'Ajoutez votre première parcelle pour recevoir un calendrier et des conseils adaptés à votre région.';
    const f = filtre.trim().toLowerCase();
    const liste = parcelles.filter((p) => !f || [p.nom, CULTURES[p.culture], p.ville, nomRegion(p.region)].join(' ').toLowerCase().includes(f));
    const el = document.getElementById('cards');
    if (!liste.length) { el.innerHTML = `<p class="empty" style="grid-column:1/-1">${parcelles.length ? 'Aucune parcelle ne correspond à ce filtre.' : 'Aucune parcelle pour le moment.'}</p>`; return; }
    el.innerHTML = liste.map((p) => {
      const sel = carte && p.region === carte.region;
      return `<article class="card" style="gap:10px;${sel ? 'border-color:var(--green-900);box-shadow:inset 0 0 0 1px var(--green-900)' : ''}">
        <button class="row" data-pick="${p.id}" style="all:unset;cursor:pointer;display:flex;flex-direction:column;gap:6px" aria-label="Voir ${esc(p.nom)} sur la carte">
          <span class="row" style="justify-content:space-between;width:100%"><span style="font-size:16px;font-weight:600">${esc(p.nom)}</span><span class="k">${num(p.superficie)} ha</span></span>
          <span class="small" style="color:var(--ink-2)">${esc(CULTURES[p.culture] || p.culture)}${p.ville ? ', ' + esc(p.ville) : ''}</span>
        </button>
        <div class="chips"><span class="pill pill-green">${esc(nomRegion(p.region))}</span><span class="pill pill-ochre">Sol ${esc((TYPES_SOL[p.type_sol] || p.type_sol).toLowerCase())}</span>
          <span class="pill" style="background:var(--surface-3);color:var(--ink-2)">${esc(STATUTS[p.statut] || p.statut)}</span></div>
        <div class="row" style="gap:8px;flex-wrap:wrap;padding-top:10px;border-top:1px solid var(--line-2)">
          <button class="btn btn-sm" data-estimer="${p.id}">Estimer le rendement</button>
          <button class="btn btn-sm" data-edit="${p.id}">Modifier</button>
          <button class="btn btn-sm btn-danger" data-del="${p.id}">Supprimer</button>
        </div></article>`;
    }).join('');
    el.querySelectorAll('[data-pick]').forEach((b) => b.addEventListener('click', () => {
      const p = parcelles.find((x) => x.id == b.dataset.pick);
      if (p.region && carte) carte.setRegion(p.region);
    }));
    el.querySelectorAll('[data-edit]').forEach((b) => b.addEventListener('click', () => formulaire(parcelles.find((x) => x.id == b.dataset.edit))));
    el.querySelectorAll('[data-del]').forEach((b) => b.addEventListener('click', () => supprimer(parcelles.find((x) => x.id == b.dataset.del))));
    el.querySelectorAll('[data-estimer]').forEach((b) => b.addEventListener('click', () => estimer(parcelles.find((x) => x.id == b.dataset.estimer))));
  }

  function options(obj, val) { return Object.entries(obj).map(([k, l]) => `<option value="${k}" ${k === val ? 'selected' : ''}>${esc(l)}</option>`).join(''); }

  function formulaire(p) {
    const edit = !!p;
    p = p || { statut: 'active', type_sol: 'limoneux', culture: 'mais', region: carte ? carte.region : 'vallee' };
    const regionOpts = [...regionsData.regions].sort((a, b) => a.nom.localeCompare(b.nom, 'fr'))
      .map((r) => `<option value="${r.id}" ${r.id === p.region ? 'selected' : ''}>${esc(r.nom)}</option>`).join('');
    const { el, close } = openModal(edit ? 'Modifier la parcelle' : 'Nouvelle parcelle', `
      <form id="f" class="form-grid" novalidate>
        <div class="field full"><label for="f-nom">Nom de la parcelle</label><input class="input" id="f-nom" name="nom" required maxlength="150" value="${esc(p.nom || '')}"></div>
        <div class="field"><label for="f-culture">Culture</label><select class="select" id="f-culture" name="culture">${options(CULTURES, p.culture)}</select></div>
        <div class="field"><label for="f-sup">Surface (ha)</label><input class="input" id="f-sup" name="superficie" type="number" min="0.01" step="0.01" required value="${p.superficie ?? ''}"></div>
        <div class="field"><label for="f-region">Région</label><select class="select" id="f-region" name="region">${regionOpts}</select></div>
        <div class="field"><label for="f-ville">Localité</label><input class="input" id="f-ville" name="ville" maxlength="100" value="${esc(p.ville || '')}"></div>
        <div class="field"><label for="f-sol">Type de sol</label><select class="select" id="f-sol" name="type_sol">${options(TYPES_SOL, p.type_sol)}</select></div>
        <div class="field"><label for="f-statut">Statut</label><select class="select" id="f-statut" name="statut">${options(STATUTS, p.statut)}</select></div>
        <div class="field"><label for="f-lat">Latitude (facultatif)</label><input class="input" id="f-lat" name="latitude" type="number" step="0.0001" min="4" max="11" value="${p.latitude ?? ''}"></div>
        <div class="field"><label for="f-lon">Longitude (facultatif)</label><input class="input" id="f-lon" name="longitude" type="number" step="0.0001" min="-9" max="-2" value="${p.longitude ?? ''}"></div>
        <div class="field full"><label for="f-desc">Notes</label><textarea class="textarea" id="f-desc" name="description" rows="2">${esc(p.description || '')}</textarea></div>
        <p class="small full" id="f-err" role="alert" style="color:var(--red-700)"></p>
      </form>`, `<button class="btn" data-close>Annuler</button><button class="btn btn-primary" id="f-save">${edit ? 'Enregistrer' : 'Ajouter la parcelle'}</button>`);
    el.querySelector('#f-save').addEventListener('click', async (ev) => {
      const btn = ev.currentTarget;
      const fd = Object.fromEntries(new FormData(el.querySelector('#f')).entries());
      const err = el.querySelector('#f-err');
      if (!fd.nom.trim()) { err.textContent = 'Indiquez le nom de la parcelle.'; return; }
      if (!(Number(fd.superficie) > 0)) { err.textContent = 'Indiquez une surface supérieure à zéro.'; return; }
      const payload = {
        nom: fd.nom.trim(), culture: fd.culture, superficie: Number(fd.superficie), region: fd.region, ville: fd.ville.trim() || null,
        type_sol: fd.type_sol, statut: fd.statut, description: fd.description.trim() || null,
        latitude: fd.latitude === '' ? null : Number(fd.latitude), longitude: fd.longitude === '' ? null : Number(fd.longitude),
      };
      setLoading(btn, true);
      try {
        if (edit) await Api.updateParcelle(p.id, payload); else await Api.createParcelle(payload);
        close();
        toast(edit ? 'Parcelle enregistrée.' : 'Parcelle ajoutée.');
        await charger();
        if (carte) carte.setRegion(payload.region, false);
      } catch (e) { err.textContent = e.message; setLoading(btn, false); }
    });
  }

  function supprimer(p) {
    const { el, close } = openModal('Supprimer la parcelle', `<p>La parcelle <strong>${esc(p.nom)}</strong> et ses estimations seront supprimées. Cette action est définitive.</p>`,
      '<button class="btn" data-close>Annuler</button><button class="btn btn-primary" id="d-ok" style="background:var(--red-700);border-color:var(--red-700)">Supprimer</button>');
    el.querySelector('#d-ok').addEventListener('click', async (ev) => {
      const btn = ev.currentTarget;
      setLoading(btn, true);
      try { await Api.deleteParcelle(p.id); close(); toast('Parcelle supprimée.'); await charger(); }
      catch (e) { toast(e.message, 'error'); setLoading(btn, false); }
    });
  }

  async function estimer(p) {
    let pluie = 1200, temp = 28;
    try {
      const f = await cached(`fiche-${p.region}`, () => Api.region(p.region));
      pluie = f.pluie_normale_mm.reduce((a, b) => a + b, 0);
      if (f.meteo) temp = Math.round((f.meteo.temperature_max + f.meteo.temperature_min) / 2);
    } catch { /* valeurs par défaut */ }
    const { el } = openModal(`Estimer le rendement, ${p.nom}`, `
      <form id="e" class="form-grid" novalidate>
        <p class="small muted full">Valeurs proposées à partir des normales de votre région. Modifiez-les si vous avez vos propres relevés.</p>
        <div class="field"><label for="e-pluie">Pluie sur la campagne (mm)</label><input class="input" id="e-pluie" type="number" min="0" max="3000" value="${pluie}"></div>
        <div class="field"><label for="e-temp">Température moyenne (°C)</label><input class="input" id="e-temp" type="number" min="10" max="45" value="${temp}"></div>
        <div class="field"><label for="e-engrais">Engrais apporté (kg/ha)</label><input class="input" id="e-engrais" type="number" min="0" max="1000" value="100"></div>
        <div class="field"><span class="label">Parcelle</span><span class="v" style="min-height:44px;display:flex;align-items:center">${esc(CULTURES[p.culture] || p.culture)}, ${num(p.superficie)} ha</span></div>
        <div class="full" id="e-res" aria-live="polite"></div>
      </form>`, '<button class="btn" data-close>Fermer</button><button class="btn btn-primary" id="e-go">Calculer</button>');
    el.querySelector('#e-go').addEventListener('click', async (ev) => {
      const btn = ev.currentTarget;
      setLoading(btn, true);
      try {
        const r = await Api.predict({
          culture: p.culture, superficie: p.superficie, type_sol: p.type_sol, parcelle_id: p.id,
          pluviometrie: Number(el.querySelector('#e-pluie').value), temperature: Number(el.querySelector('#e-temp').value),
          engrais_kg: Number(el.querySelector('#e-engrais').value),
        });
        el.querySelector('#e-res').innerHTML = `<div class="alert alert-green">${ICONS.leaf}<div style="display:flex;flex-direction:column;gap:2px">
          <strong>${num(r.rendement_predit, 2)} t/ha, soit environ ${num(r.rendement_predit * p.superficie)} t sur la parcelle</strong>
          <span class="small">Indice de confiance : ${num(r.confiance ?? 0, 0)} %. Estimation indicative, à comparer avec vos récoltes passées.</span></div></div>`;
      } catch (e) { toast(e.message, 'error'); }
      setLoading(btn, false);
    });
  }

  await charger();
  carte = new CarteAgricole(document.getElementById('carte'), {
    region: (parcelles[0] && parcelles[0].region) || await Shell.mainRegion(),
    parcelles,
    onRegion: () => afficher(),
  });
  await carte.init().catch((e) => { document.getElementById('carte').innerHTML = `<p class="empty">${esc(e.message)}</p>`; });
  afficher();
  if (params.get('nouvelle')) formulaire();
})();
