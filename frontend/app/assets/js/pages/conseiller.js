/* Conseiller : questions libres, réponses adaptées à la région, à la période et à la météo. */
(async function () {
  if (!Shell.init('conseiller')) return;
  const page = document.getElementById('page');
  const params = new URLSearchParams(window.location.search);
  let region = params.get('region') || await Shell.mainRegion();
  const PERIODES = ['De mars à juin', 'Juillet et août', 'De septembre à novembre', 'De décembre à février'];

  page.innerHTML = `
    <div class="page-head"><div><span class="k">Conseiller agricole</span><h1 class="title">Posez votre question</h1>
      <p class="lead">Les réponses tiennent compte de la région choisie, de la saison et de la météo du jour.</p></div>
      <button class="btn btn-sm" id="btn-clear">Effacer la conversation</button></div>
    <div class="row" style="flex-wrap:wrap;gap:12px;align-items:flex-end">
      <label class="field"><span class="label">Région</span><select class="select" id="region" style="min-width:240px"></select></label>
      <label class="field"><span class="label">Période</span><select class="select" id="periode" style="min-width:240px"></select></label>
    </div>
    <div class="chat" id="chat" aria-live="polite"></div>
    <div class="chips" id="chips">
      ${['Que puis-je cultiver en ce moment ?', 'Puis-je semer cette semaine ?', 'Quel engrais pour ce sol ?', 'Comment préparer la prochaine saison ?']
        .map((q) => `<button class="chip" data-q="${esc(q)}">${esc(q)}</button>`).join('')}
    </div>
    <form class="composer" id="composer">
      <label style="flex:1;display:flex"><span class="sr-only">Votre question</span>
        <textarea id="question" rows="1" maxlength="2000" placeholder="Votre question sur vos cultures, votre sol, la météo"></textarea></label>
      <button class="btn btn-primary" type="submit" id="btn-send">Envoyer</button>
    </form>`;

  const selR = document.getElementById('region');
  const selP = document.getElementById('periode');
  const chat = document.getElementById('chat');
  const data = await fillRegionSelect(selR, region).catch(() => null);
  const courante = data ? data.periode.code : 3;
  let periode = courante;
  selP.innerHTML = PERIODES.map((p, i) => `<option value="${i}" ${i === periode ? 'selected' : ''}>${p}${i === courante ? ' (en cours)' : ''}</option>`).join('');

  function bulle(role, html) {
    const d = document.createElement('div');
    d.className = `msg ${role === 'user' ? 'user' : 'bot'}`;
    d.innerHTML = html;
    chat.appendChild(d);
    d.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
    return d;
  }

  /* Synthèse locale affichée en tête : région, saison, météo et cultures possibles. */
  async function synthese() {
    document.getElementById('synthese')?.remove();
    const holder = document.createElement('div');
    holder.id = 'synthese';
    holder.className = 'msg bot';
    holder.innerHTML = '<div class="skeleton" style="height:80px;width:420px;max-width:100%"></div>';
    chat.prepend(holder);
    try {
      const f = await cached(`fiche-${region}-${periode}`, () => Api.region(region, periode));
      const m = f.meteo;
      holder.innerHTML = `<p>Dans la région <strong>${esc(f.nom)}</strong>, zone ${esc(f.zone.nom)}, la période ${esc(f.periode.libelle.toLowerCase())} correspond à : ${esc(f.periode.saison.toLowerCase())}.</p>
        ${m ? `<p><strong>Aujourd'hui à ${esc(f.chef_lieu)} :</strong> ${Math.round(m.temperature_max)}° / ${Math.round(m.temperature_min)}°, ${num(m.pluie_du_jour_mm)} mm de pluie, sol à ${m.humidite_sol_pct == null ? 'n.d.' : num(m.humidite_sol_pct, 0) + ' %'} d'humidité. ${esc(m.verdict.explication)}</p>` : ''}
        <p><strong>Ce que vous pouvez faire en cette période :</strong></p>
        <ul>${f.cultures_possibles.map((c) => `<li>${esc(c)}</li>`).join('')}</ul>
        <p class="small muted">Sol dominant : ${esc(f.sol.nom.toLowerCase())}. ${esc(f.sol.description)}</p>
        <div class="row" style="gap:8px;flex-wrap:wrap"><a class="btn btn-sm" href="calendrier.html?region=${region}">Voir le calendrier de la région</a><a class="btn btn-sm" href="meteo.html?region=${region}">Voir la météo</a></div>`;
    } catch (e) {
      holder.innerHTML = `<p>${esc(e.message)}</p>`;
    }
  }

  async function historique() {
    try {
      const h = await Api.history();
      h.forEach((m) => bulle(m.role, m.role === 'user' ? esc(m.content) : formatAnswer(m.content)));
    } catch (e) { toast(e.message, 'error'); }
  }

  async function envoyer(texte) {
    texte = texte.trim();
    if (!texte) return;
    bulle('user', esc(texte));
    const attente = bulle('bot', '<span class="row small muted"><span class="spinner" aria-hidden="true"></span>Le conseiller prépare sa réponse</span>');
    const btn = document.getElementById('btn-send');
    btn.disabled = true;
    try {
      const r = await Api.sendMessage(texte, region, periode);
      attente.innerHTML = formatAnswer(r.content);
    } catch (e) {
      attente.innerHTML = `<p>${esc(e.message)}</p>`;
    }
    btn.disabled = false;
  }

  selR.addEventListener('change', () => { region = selR.value; synthese(); });
  selP.addEventListener('change', () => { periode = Number(selP.value); synthese(); });
  document.getElementById('chips').addEventListener('click', (e) => { const b = e.target.closest('[data-q]'); if (b) envoyer(b.dataset.q); });
  const q = document.getElementById('question');
  q.addEventListener('keydown', (e) => { if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); document.getElementById('composer').requestSubmit(); } });
  q.addEventListener('input', () => { q.style.height = 'auto'; q.style.height = Math.min(q.scrollHeight, 160) + 'px'; });
  document.getElementById('composer').addEventListener('submit', (e) => { e.preventDefault(); const t = q.value; q.value = ''; q.style.height = 'auto'; envoyer(t); });
  document.getElementById('btn-clear').addEventListener('click', async () => {
    try { await Api.clearHistory(); chat.querySelectorAll('.msg:not(#synthese)').forEach((n) => n.remove()); toast('Conversation effacée.'); }
    catch (e) { toast(e.message, 'error'); }
  });

  await synthese();
  await historique();
})();
