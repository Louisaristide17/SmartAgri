/**
 * SmartAgri - page de chargement entre la connexion et le tableau de bord.
 * Vérifie la session auprès du serveur, charge les parcelles et la saison de la région
 * principale, puis ouvre le tableau de bord.
 */
(function () {
  const DASHBOARD = 'dashboard.html';
  const DUREE_MIN = 1200;   // ms : la page reste lisible, même quand tout répond vite

  if (!Auth.isLoggedIn()) { window.location.replace(loginUrl()); return; }

  const items = Array.from(document.querySelectorAll('#loader-steps li'));
  const fill = document.getElementById('loader-fill');
  const bar = fill.parentElement;
  const lead = document.getElementById('loader-lead');
  const errBox = document.getElementById('loader-error');

  function etape(i, etat, detail) {
    const li = items[i];
    li.dataset.state = etat;
    if (detail !== undefined) li.querySelector('.det').textContent = detail;
    const fait = items.filter((x) => x.dataset.state === 'done').length;
    const pct = Math.round(((fait + (etat === 'active' ? 0.5 : 0)) / items.length) * 100);
    fill.style.width = pct + '%';
    bar.setAttribute('aria-valuenow', String(pct));
  }

  function avecDelai(promesse, ms) {
    return Promise.race([promesse, new Promise((_, rej) => setTimeout(() => rej(new Error('délai')), ms))]);
  }

  function regionPrincipale(parcelles) {
    const surfaces = {};
    parcelles.forEach((p) => { if (p.region) surfaces[p.region] = (surfaces[p.region] || 0) + Number(p.superficie || 0); });
    return Object.keys(surfaces).sort((a, b) => surfaces[b] - surfaces[a])[0] || 'vallee';
  }

  async function demarrer() {
    const debut = performance.now();
    errBox.hidden = true;
    items.forEach((_, i) => etape(i, 'wait', ''));

    try {
      etape(0, 'active');
      const user = await Api.me();
      Auth.setUser(user);
      lead.textContent = `Bonjour ${user.firstname || ''}, nous rassemblons vos informations.`;
      etape(0, 'done', 'Session valide');

      etape(1, 'active');
      const parcelles = await Api.parcelles();
      const ha = parcelles.reduce((s, p) => s + Number(p.superficie || 0), 0);
      etape(1, 'done', parcelles.length
        ? `${parcelles.length} parcelle${parcelles.length > 1 ? 's' : ''}, ${num(ha)} ha`
        : 'Aucune parcelle pour le moment');

      etape(2, 'active');
      try {
        const data = await avecDelai(Api.regions(), 5000);
        const id = regionPrincipale(parcelles);
        const r = data.regions.find((x) => x.id === id) || data.regions[0];
        etape(2, 'done', `${r.nom} : ${r.periode.saison.charAt(0).toLowerCase()}${r.periode.saison.slice(1)}`);
      } catch {
        etape(2, 'done', 'Disponible depuis le tableau de bord');
      }

      const reste = DUREE_MIN - (performance.now() - debut);
      setTimeout(() => window.location.replace(DASHBOARD), Math.max(250, reste));
    } catch (e) {
      // Une session refusée renvoie déjà vers la page de connexion (voir api.js).
      const i = items.findIndex((x) => x.dataset.state === 'active');
      if (i >= 0) etape(i, 'error');
      document.getElementById('loader-error-msg').textContent = e.message;
      errBox.hidden = false;
      document.getElementById('loader-retry').focus();
    }
  }

  document.getElementById('loader-retry').addEventListener('click', demarrer);
  document.getElementById('loader-back').addEventListener('click', () => Auth.logout());
  demarrer();
})();
