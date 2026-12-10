/**
 * SmartAgri - calendrier cultural et travaux à prévoir.
 */

/** Grille du calendrier cultural d'une région (fiche renvoyée par /api/carte/regions/{id}). */
function calendrierHtml(fiche) {
  const mois = new Date().getMonth(); // 0 à 11
  const head = MOIS.map((m, i) => `<span class="m ${i === mois ? 'now' : ''}">${m}</span>`).join('');
  const band = fiche.saisons_par_mois.map((s) => `<span class="bandcell" title="${MOIS_LONG[s.mois - 1]} : ${esc(s.libelle)}" style="background:${ETATS[s.etat].c}"></span>`).join('');
  const rows = fiche.calendrier.map((c) => `
    <div class="cal-row">
      <span class="lbl">${esc(c.culture)}</span>
      <span class="today" style="grid-column:${mois + 2} / span 1"></span>
      ${c.phases.map((p) => {
        const long = p.fin - p.debut >= 1;
        return `<span class="seg ${p.type}" style="grid-column:${p.debut + 1} / span ${p.fin - p.debut + 1}" title="${p.type === 'semis' ? 'Semis ou plantation' : 'Récolte'} : ${MOIS_LONG[p.debut - 1]} à ${MOIS_LONG[p.fin - 1]}">${long ? (p.type === 'semis' ? 'Semis' : 'Récolte') : ''}</span>`;
      }).join('')}
    </div>`).join('');
  return `<div class="scroll-x"><div class="cal">
    <div class="cal-row head"><span></span>${head}</div>
    <div class="cal-row band"><span class="k">Saisons</span>${band}</div>
    ${rows}</div></div>`;
}

function legendeCalendrier() {
  return `<div class="legend">
    <span><span class="sw" style="background:var(--green-700)"></span>Semis ou plantation</span>
    <span><span class="sw" style="background:var(--ochre-500)"></span>Récolte</span>
    <span><span class="sw" style="background:#F1EEE4;border:1px solid var(--line)"></span>Mois en cours</span></div>`;
}

/** Lignes du calendrier qui concernent la culture d'une parcelle. */
function lignesCalendrier(fiche, culture) {
  const mots = CULTURE_CALENDRIER[culture] || [];
  return fiche.calendrier.filter((c) => mots.some((m) => c.culture.toLowerCase().includes(m.toLowerCase())));
}

/**
 * Travaux à prévoir pour les parcelles sur le mois en cours et le suivant.
 * fiches : objet { regionId: fiche }.
 */
function travauxAPrevoir(parcelles, fiches) {
  const m = new Date().getMonth() + 1;
  const suivant = (m % 12) + 1;
  const out = [];
  parcelles.filter((p) => p.statut !== 'en_repos').forEach((p) => {
    const fiche = fiches[p.region];
    if (!fiche) return;
    lignesCalendrier(fiche, p.culture).forEach((ligne) => {
      ligne.phases.forEach((ph) => {
        const enCours = m >= ph.debut && m <= ph.fin;
        const aVenir = !enCours && suivant === ph.debut;
        if (!enCours && !aVenir) return;
        out.push({
          parcelle: p,
          type: ph.type,
          titre: `${ph.type === 'semis' ? 'Semis ou plantation' : 'Récolte'} : ${ligne.culture.toLowerCase()}`,
          quand: ph.debut === ph.fin ? `en ${MOIS_LONG[ph.debut - 1]}` : `de ${MOIS_LONG[ph.debut - 1]} à ${MOIS_LONG[ph.fin - 1]}`,
          enCours,
        });
      });
    });
  });
  return out.sort((a, b) => Number(b.enCours) - Number(a.enCours));
}

/** Charge les fiches des régions où se trouvent les parcelles. */
async function fichesRegions(parcelles) {
  const ids = [...new Set(parcelles.map((p) => p.region).filter(Boolean))];
  const fiches = await Promise.all(ids.map((id) => cached(`fiche-${id}`, () => Api.region(id)).catch(() => null)));
  return Object.fromEntries(ids.map((id, i) => [id, fiches[i]]).filter(([, f]) => f));
}
