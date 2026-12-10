import 'package:flutter/material.dart';

import '../data/referentiels.dart';
import '../services/api.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'shell.dart';

/// Connexion et création de compte.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool inscription = false;
  bool busy = false;
  bool busyDemo = false;
  String erreur = '';

  final email = TextEditingController();
  final pass = TextEditingController();
  final prenom = TextEditingController();
  final nom = TextEditingController();
  final rEmail = TextEditingController();
  final tel = TextEditingController();
  final rPass = TextEditingController();
  String profil = 'agriculteur';

  @override
  void dispose() {
    for (final c in [email, pass, prenom, nom, rEmail, tel, rPass]) {
      c.dispose();
    }
    super.dispose();
  }

  void _entrer() => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const Shell()));

  Future<void> _connecter({bool demo = false}) async {
    if (demo) {
      email.text = 'demo@smartagri.com';
      pass.text = 'Demo1234!';
    }
    if (email.text.trim().isEmpty || pass.text.isEmpty) {
      setState(() => erreur = 'Indiquez votre adresse e-mail et votre mot de passe.');
      return;
    }
    setState(() {
      erreur = '';
      demo ? busyDemo = true : busy = true;
    });
    try {
      await Api.instance.login(email.text.trim(), pass.text);
      _entrer();
    } on ApiException catch (e) {
      setState(() {
        erreur = e.status == 401 ? 'Adresse e-mail ou mot de passe incorrect.' : e.message;
        busy = busyDemo = false;
      });
    }
  }

  Future<void> _inscrire() async {
    if (prenom.text.trim().isEmpty || nom.text.trim().isEmpty || rEmail.text.trim().isEmpty) {
      setState(() => erreur = 'Renseignez votre prénom, votre nom et votre adresse e-mail.');
      return;
    }
    if (rPass.text.length < 8) {
      setState(() => erreur = 'Le mot de passe doit contenir au moins 8 caractères.');
      return;
    }
    setState(() {
      erreur = '';
      busy = true;
    });
    try {
      await Api.instance.register({
        'firstname': prenom.text.trim(),
        'lastname': nom.text.trim(),
        'email': rEmail.text.trim(),
        'phone': tel.text.trim().isEmpty ? null : tel.text.trim(),
        'role': profil,
        'password': rPass.text,
      });
      _entrer();
    } on ApiException catch (e) {
      setState(() {
        erreur = e.message;
        busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final form = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!wide) ...[
              Row(children: [
                const Logo(size: 36),
                const SizedBox(width: 10),
                Text('SmartAgri', style: titleStyle(20)),
              ]),
              const SizedBox(height: 28),
            ],
            _tabs(),
            const SizedBox(height: 24),
            inscription ? _formInscription() : _formConnexion(),
          ]),
        ),
      ),
    );
    if (!wide) return Scaffold(body: SafeArea(child: form));
    return Scaffold(
      body: Row(children: [
        Expanded(flex: 5, child: _presentation()),
        Expanded(flex: 6, child: form),
      ]),
    );
  }

  Widget _presentation() => Container(
        color: AppColors.green900,
        padding: const EdgeInsets.all(48),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Logo(size: 36),
            const SizedBox(width: 10),
            Text('SmartAgri', style: titleStyle(20, color: Colors.white)),
          ]),
          const Spacer(),
          Text('Vos parcelles, la saison et la météo de votre région, au même endroit.', style: titleStyle(30, color: Colors.white)),
          const SizedBox(height: 24),
          for (final t in const [
            'Le calendrier cultural de chaque district de Côte d\'Ivoire',
            'La météo du jour et l\'avis de semis pour votre région',
            'Un conseiller agricole disponible à toute heure',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(margin: const EdgeInsets.only(top: 8, right: 12), width: 6, height: 6, color: AppColors.ochre500),
                Expanded(child: Text(t, style: const TextStyle(color: AppColors.sidebarText, fontSize: 15, height: 1.5))),
              ]),
            ),
          const Spacer(),
          const Text('SmartAgri, 2026', style: TextStyle(color: AppColors.sidebarMuted, fontSize: 12)),
        ]),
      );

  Widget _tabs() => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: const Color(0xFFF1EEE6), borderRadius: BorderRadius.circular(9)),
        child: Row(children: [
          for (final (i, l) in const [(false, 'Connexion'), (true, 'Créer un compte')])
            Expanded(
              child: InkWell(
                onTap: () => setState(() {
                  inscription = i;
                  erreur = '';
                }),
                borderRadius: BorderRadius.circular(7),
                child: Container(
                  height: 38,
                  alignment: Alignment.center,
                  decoration: inscription == i
                      ? BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(7),
                          boxShadow: const [BoxShadow(color: Color(0x2617352A), blurRadius: 2, offset: Offset(0, 1))])
                      : null,
                  child: Text(l,
                      style: TextStyle(
                          fontWeight: inscription == i ? FontWeight.w600 : FontWeight.w500,
                          color: inscription == i ? AppColors.green900 : AppColors.ink2)),
                ),
              ),
            ),
        ]),
      );

  Widget _erreur() => erreur.isEmpty
      ? const SizedBox(height: 4)
      : Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(erreur, style: const TextStyle(color: AppColors.red700, fontSize: 13)),
        );

  Widget _formConnexion() => AutofillGroup(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Bon retour', style: titleStyle(24)),
          const SizedBox(height: 4),
          const Text('Connectez-vous pour retrouver vos parcelles.', style: TextStyle(color: AppColors.muted, fontSize: 13)),
          const SizedBox(height: 20),
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Adresse e-mail'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: pass,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Mot de passe'),
            onSubmitted: (_) => _connecter(),
          ),
          const SizedBox(height: 10),
          _erreur(),
          const SizedBox(height: 6),
          BusyButton(label: 'Se connecter', busy: busy, onPressed: _connecter),
          const SizedBox(height: 10),
          BusyButton(label: 'Essayer avec le compte de démonstration', busy: busyDemo, outlined: true, onPressed: () => _connecter(demo: true)),
        ]),
      );

  Widget _formInscription() {
    Widget two(Widget a, Widget b) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)]);
    return AutofillGroup(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Créer un compte', style: titleStyle(24)),
        const SizedBox(height: 4),
        const Text("Gratuit, en moins d'une minute.", style: TextStyle(color: AppColors.muted, fontSize: 13)),
        const SizedBox(height: 20),
        two(
          TextField(controller: prenom, autofillHints: const [AutofillHints.givenName], decoration: const InputDecoration(labelText: 'Prénom')),
          TextField(controller: nom, autofillHints: const [AutofillHints.familyName], decoration: const InputDecoration(labelText: 'Nom')),
        ),
        const SizedBox(height: 14),
        TextField(
            controller: rEmail,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Adresse e-mail')),
        const SizedBox(height: 14),
        two(
          TextField(
              controller: tel,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumber],
              decoration: const InputDecoration(labelText: 'Téléphone', hintText: '+225')),
          LabeledDropdown<String>(label: 'Profil', value: profil, items: kProfils, onChanged: (v) => setState(() => profil = v)),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: rPass,
          obscureText: true,
          autofillHints: const [AutofillHints.newPassword],
          decoration: const InputDecoration(labelText: 'Mot de passe', helperText: '8 caractères au minimum.'),
          onSubmitted: (_) => _inscrire(),
        ),
        const SizedBox(height: 10),
        _erreur(),
        const SizedBox(height: 6),
        BusyButton(label: 'Créer mon compte', busy: busy, onPressed: _inscrire),
      ]),
    );
  }
}
