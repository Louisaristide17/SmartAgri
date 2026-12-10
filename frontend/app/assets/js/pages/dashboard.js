/* Tableau de bord : synthèse des parcelles, travaux du moment, météo et vigilance. */
(async function () {
  if (!Shell.init('dashboard')) return;
  const page = document.getElementById('page');
  const user = Auth.getUser() || {};
  page.innerHTML = `
    <div class="page-head"><div><span class="k">${todayLabel()}</span>
      <h1 class="title">Bonjour ${esc(user.firstname || '')}</h1>
      <p class="lead">Voici ce qui demande votre attention sur vos parcelles.</p></div>
      <a class="btn btn-primary" href="parcelles.html?nouvelle=1">${ICONS.plus}Nouvelle parcelle</a></div>
    <section class="grid-auto" id="stats" aria-label="Indicateurs">${'<div class="stat"><div class="skeleton" style="height:70px"></div></div>'.repeat(4)}</section>
    <div class="row" style="align-items:flex-start;flex-wrap:wrap;gap:20px">
      <section class="card" style="flex:3 1 420px;min-width:0" id="travaux"><h2 class="h2">Travaux du moment</h2><div class="skeleton" style="height:120px"></div></section>
      <section class="card" style="flex:2 1 280px;min-width:0" id="vigilance"><h2 class="h2">Semer aujourd'hui ?</h2><div class="skeleton" style="height:120px"></div></section>
    </div>
    <section class="card" id="liste"><h2 class="h2">Mes parcelles</h2><div class="skeleton" style="height:120px"></div></section>`;

  let parcelles = [];
  try { parcelles = await Shell.parcelles(); } catch (e) { toast(e.message, 'error'); }
  const [fiches, mainId] = await Promise.all([fichesRegions(parcelles), Shell.mainRegion()]);
  const main = fiches[mainId] || await cached(`fiche-${mainId}`, () => Api.region(mainId)).catch(() => null);

  /* Indicateurs */
  const surface = parcelles.reduce((s, p) => s + p.superficie, 0);
  const actives = parcelles.filter((p) => p.statut === 'active').length;
  const m = main && main.meteo;
  document.getElementById('stats').innerHTML = `
    <div class="stat"><span class="k">Surface suivie</span><span class="num">${num(surface)} ha</span><span class="k">${parcelles.length} parcelle${parcelles.length > 1 ? 's' : ''}</span></div>
    <div class="stat"><span class="k">Parcelles en culture</span><span class="num">${actives}</span><span class="k">${parcelles.length - actives} en repos ou récoltée${parcelles.length - actives > 1 ? 's' : ''}</span></div>
    <div class="stat"><span class="k">Pluie attendue sur 7 jours</span><span class="num">${m ? num(m.pluie_7j_prevus_mm, 0) + ' mm' : 'n.d.'}</span><span class="k">${main ? esc(main.chef_lieu) : ''}</span></div>
    <div class="stat"><span class="k">Saison en cours</span><span class="num" style="font-size:20px;line-height:1.3">${main ? esc(main.periode.saison) : 'n.d.'}</span><span class="k">${main ? esc(main.zone.nom) : ''}</span></div>`;

  /* Travaux du moment, tirés du calendrier cultural de chaque région */
  const travaux = travauxAPrevoir(parcelles, fiches);
  document.getElementById('travaux').innerHTML = `
    <div class="card-head"><h2 class="h2">Travaux du moment</h2><a href="calendrier.html" class="small" style="font-weight:600">Voir le calendrier</a></div>
    ${travaux.length ? `<ul class="list">${travaux.slice(0, 6).map((t) => `
      <li><span class="pill ${t.type === 'semis' ? 'pill-green' : 'pill-ochre'}" style="min-width:76px;justify-content:center">${t.enCours ? 'En cours' : 'Mois prochain'}</span>
      <div style="flex:1;min-width:0;display:flex;flex-direction:column;gap:2px"><span class="v">${esc(t.titre)}</span>
      <span class="small muted">${esc(t.parcelle.nom)}, ${num(t.parcelle.superficie)} ha, ${esc(t.quand)}</span></div></li>`).join('')}</ul>`
      : '<p class="empty">Aucun semis ni récolte prévu ce mois-ci ou le mois prochain pour vos cultures.</p>'}`;

  /* Verdict de semis par région des parcelles */
  const regions = Object.values(fiches);
  document.getElementById('vigilance').innerHTML = `<h2 class="h2">Semer aujourd'hui ?</h2>
    ${regions.length ? regions.map((f) => {
      if (!f.meteo) return `<div class="alert alert-ochre">${ICONS.alert}<div><strong>${esc(f.nom)}</strong><p class="small">Météo indisponible pour le moment.</p></div></div>`;
      const v = VERDICTS[f.meteo.verdict.code];
      return `<div class="alert ${v.cls}">${ICONS.leaf}<div style="display:flex;flex-direction:column;gap:2px"><strong>${esc(f.nom)} : ${esc(f.meteo.verdict.libelle)}</strong><span class="small">${esc(f.meteo.verdict.explication)}</span></div></div>`;
    }).join('') : '<p class="empty">Ajoutez une parcelle et sa région pour recevoir ces indications.</p>'}
    <a href="meteo.html" class="small" style="font-weight:600">Voir la météo détaillée</a>`;

  /* Liste des parcelles */
  const noms = Object.fromEntries((await cached('regions-now', () => Api.regions()).catch(() => ({ regions: [] }))).regions.map((r) => [r.id, r.nom]));
  document.getElementById('liste').innerHTML = `
    <div class="card-head"><h2 class="h2">Mes parcelles</h2><a href="parcelles.html" class="small" style="font-weight:600">Gérer les parcelles</a></div>
    ${parcelles.length ? `<div class="scroll-x"><table class="table"><thead><tr><th>Parcelle</th><th>Culture</th><th>Surface</th><th>Région</th><th>Sol</th><th>Statut</th></tr></thead><tbody>
      ${parcelles.map((p) => `<tr><td style="font-weight:600">${esc(p.nom)}</td><td>${esc(CULTURES[p.culture] || p.culture)}</td><td>${num(p.superficie)} ha</td>
      <td>${esc(noms[p.region] || 'Non renseignée')}</td><td>${esc(TYPES_SOL[p.type_sol] || p.type_sol)}</td>
      <td><span class="pill ${p.statut === 'active' ? 'pill-green' : 'pill-ochre'}">${esc(STATUTS[p.statut] || p.statut)}</span></td></tr>`).join('')}
    </tbody></table></div>` : '<p class="empty">Vous n\'avez pas encore de parcelle. <a href="parcelles.html?nouvelle=1">Ajouter une parcelle</a></p>'}`;
})();
