/* Calendrier cultural : semis et récoltes de la région choisie sur la carte. */
(async function () {
  if (!Shell.init('calendrier')) return;
  const page = document.getElementById('page');
  const params = new URLSearchParams(window.location.search);
  const parcelles = await Shell.parcelles().catch(() => []);
  let region = params.get('region') || await Shell.mainRegion();

  async function afficher(id) {
    region = id;
    page.innerHTML = '<div class="skeleton" style="height:60px"></div><div class="card"><div class="skeleton" style="height:320px"></div></div>';
    let f;
    try { f = await cached(`fiche-${id}`, () => Api.region(id)); }
    catch (e) { page.innerHTML = `<p class="empty">${esc(e.message)}</p>`; return; }
    const ici = parcelles.filter((p) => p.region === id);
    const travaux = travauxAPrevoir(ici, { [id]: f });
    page.innerHTML = `
      <div class="page-head"><div><span class="k">Calendrier cultural</span><h1 class="title">${esc(f.nom)}</h1>
        <p class="lead">Zone ${esc(f.zone.nom)}. ${esc(f.zone.description)}</p></div>
        <a class="btn btn-primary" href="conseiller.html?region=${id}">Demander conseil</a></div>
      <section class="card">
        <div class="card-head"><h2 class="h2">Périodes de semis et de récolte</h2>${legendeCalendrier()}</div>
        ${calendrierHtml(f)}
        <p class="small muted">Les dates exactes dépendent de l'installation des pluies dans votre localité. Consultez la météo du jour avant de semer.</p>
      </section>
      <section class="card">
        <div class="card-head"><h2 class="h2">Mes parcelles dans cette région</h2><span class="k">${ici.length} parcelle${ici.length > 1 ? 's' : ''}</span></div>
        ${ici.length ? `<ul class="list">${ici.map((p) => {
          const t = travaux.filter((x) => x.parcelle.id === p.id);
          return `<li><div style="flex:1;min-width:0;display:flex;flex-direction:column;gap:2px"><span class="v">${esc(p.nom)}</span>
            <span class="small muted">${esc(CULTURES[p.culture] || p.culture)}, ${num(p.superficie)} ha</span></div>
            <span class="small" style="text-align:right">${t.length ? t.map((x) => `${esc(x.titre)}, ${esc(x.quand)}`).join('<br>') : 'Pas de semis ni de récolte ce mois-ci'}</span></li>`;
        }).join('')}</ul>` : '<p class="empty">Aucune de vos parcelles n\'est dans cette région.</p>'}
      </section>`;
  }

  await afficher(region);
  const carte = new CarteAgricole(document.getElementById('carte'), { region, parcelles, onRegion: (id) => { if (id !== region) afficher(id); } });
  carte.init().catch((e) => { document.getElementById('carte').innerHTML = `<p class="empty">${esc(e.message)}</p>`; });
})();
