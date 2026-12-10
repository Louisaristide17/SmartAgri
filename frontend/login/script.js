/* Connexion et création de compte SmartAgri. */
(function () {
  const APP = '../app/pages/chargement.html';
  if (Auth.isLoggedIn()) { window.location.replace(APP); return; }
  document.getElementById('logo').innerHTML = LOGO;

  const tabs = { login: document.getElementById('tab-login'), register: document.getElementById('tab-register') };
  const forms = { login: document.getElementById('form-login'), register: document.getElementById('form-register') };
  function show(which) {
    Object.keys(tabs).forEach((k) => {
      const on = k === which;
      tabs[k].setAttribute('aria-selected', on);
      tabs[k].setAttribute('aria-pressed', on);
      forms[k].hidden = !on;
    });
    forms[which].querySelector('input').focus();
  }
  tabs.login.addEventListener('click', () => show('login'));
  tabs.register.addEventListener('click', () => show('register'));

  function success(res) {
    Auth.setToken(res.access_token);
    Auth.setUser(res.user);
    window.location.replace(APP);
  }

  async function connecter(email, password, btn, err) {
    err.textContent = '';
    if (!email || !password) { err.textContent = 'Indiquez votre adresse e-mail et votre mot de passe.'; return; }
    setLoading(btn, true);
    try { success(await Api.login(email, password)); }
    catch (e) { err.textContent = e.message === 'Session expirée.' ? 'Adresse e-mail ou mot de passe incorrect.' : e.message; setLoading(btn, false); }
  }

  forms.login.addEventListener('submit', (e) => {
    e.preventDefault();
    connecter(document.getElementById('l-email').value.trim(), document.getElementById('l-pass').value,
      forms.login.querySelector('button[type=submit]'), forms.login.querySelector('.err'));
  });
  document.getElementById('demo').addEventListener('click', (e) => {
    document.getElementById('l-email').value = 'demo@smartagri.com';
    document.getElementById('l-pass').value = 'Demo1234!';
    connecter('demo@smartagri.com', 'Demo1234!', e.currentTarget, forms.login.querySelector('.err'));
  });

  forms.register.addEventListener('submit', async (e) => {
    e.preventDefault();
    const err = forms.register.querySelector('.err');
    const btn = forms.register.querySelector('button[type=submit]');
    const v = (id) => document.getElementById(id).value.trim();
    err.textContent = '';
    if (!v('r-first') || !v('r-last') || !v('r-email')) { err.textContent = 'Renseignez votre prénom, votre nom et votre adresse e-mail.'; return; }
    if (document.getElementById('r-pass').value.length < 8) { err.textContent = 'Le mot de passe doit contenir au moins 8 caractères.'; return; }
    setLoading(btn, true);
    try {
      success(await Api.register({
        firstname: v('r-first'), lastname: v('r-last'), email: v('r-email'), phone: v('r-phone') || null,
        role: document.getElementById('r-role').value, password: document.getElementById('r-pass').value,
      }));
    } catch (ex) { err.textContent = ex.message; setLoading(btn, false); }
  });
})();
