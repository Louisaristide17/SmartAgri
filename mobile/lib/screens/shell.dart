import 'package:flutter/material.dart';

import '../services/api.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'calendrier_screen.dart';
import 'conseiller_screen.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';
import 'meteo_screen.dart';
import 'parcelles_screen.dart';

enum Rubrique { accueil, parcelles, calendrier, meteo, conseiller }

class _Entree {
  final String label;
  final IconData icon;
  final IconData selected;
  const _Entree(this.label, this.icon, this.selected);
}

const _entrees = {
  Rubrique.accueil: _Entree('Accueil', Icons.space_dashboard_outlined, Icons.space_dashboard),
  Rubrique.parcelles: _Entree('Parcelles', Icons.grid_view_outlined, Icons.grid_view_rounded),
  Rubrique.calendrier: _Entree('Calendrier', Icons.calendar_month_outlined, Icons.calendar_month),
  Rubrique.meteo: _Entree('Météo', Icons.wb_cloudy_outlined, Icons.wb_cloudy),
  Rubrique.conseiller: _Entree('Conseiller', Icons.forum_outlined, Icons.forum),
};

/// Navigation entre les rubriques, accessible depuis chaque écran.
class Navigation extends InheritedWidget {
  final void Function(Rubrique r, {String? region, bool nouvelle}) aller;
  const Navigation({super.key, required this.aller, required super.child});
  static Navigation of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Navigation>()!;
  @override
  bool updateShouldNotify(Navigation oldWidget) => false;
}

/// Cadre de l'application : barre latérale sur grand écran, barre du bas sur téléphone.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  Rubrique rubrique = Rubrique.accueil;
  String? region;
  bool nouvelle = false;
  int _version = 0;

  void aller(Rubrique r, {String? region, bool nouvelle = false}) => setState(() {
        rubrique = r;
        this.region = region;
        this.nouvelle = nouvelle;
        _version++;
      });

  Future<void> _deconnecter() async {
    await Api.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  Widget _ecran() {
    final key = ValueKey('$rubrique-$_version');
    return switch (rubrique) {
      Rubrique.accueil => DashboardScreen(key: key),
      Rubrique.parcelles => ParcellesScreen(key: key, nouvelle: nouvelle),
      Rubrique.calendrier => CalendrierScreen(key: key, region: region),
      Rubrique.meteo => MeteoScreen(key: key, region: region),
      Rubrique.conseiller => ConseillerScreen(key: key, region: region),
    };
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final body = Navigation(aller: aller, child: _ecran());
    if (wide) {
      return Scaffold(body: Row(children: [_sidebar(), Expanded(child: body)]));
    }
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(children: [const Logo(size: 28), const SizedBox(width: 10), Text('SmartAgri', style: titleStyle(18))]),
        actions: [
          IconButton(tooltip: 'Se déconnecter', icon: const Icon(Icons.logout), onPressed: _deconnecter),
          const SizedBox(width: 4),
        ],
      ),
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: rubrique.index,
        onDestinationSelected: (i) => aller(Rubrique.values[i]),
        destinations: [
          for (final e in _entrees.values) NavigationDestination(icon: Icon(e.icon), selectedIcon: Icon(e.selected, color: AppColors.green900), label: e.label),
        ],
      ),
    );
  }

  Widget _sidebar() {
    final u = Api.instance.user ?? {};
    final nom = '${u['firstname'] ?? ''} ${u['lastname'] ?? ''}'.trim();
    final initiales = (((u['firstname'] as String?) ?? ' ')[0] + ((u['lastname'] as String?) ?? ' ')[0]).trim().toUpperCase();
    return Container(
      width: 240,
      color: AppColors.green900,
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [const Logo(size: 34), const SizedBox(width: 10), Text('SmartAgri', style: titleStyle(18, color: Colors.white))]),
        const SizedBox(height: 28),
        for (final e in _entrees.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Material(
              color: e.key == rubrique ? const Color(0x1FFFFFFF) : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => aller(e.key),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: e.key == rubrique
                      ? const BoxDecoration(border: Border(left: BorderSide(color: AppColors.ochre500, width: 3)))
                      : null,
                  child: Row(children: [
                    Icon(e.key == rubrique ? e.value.selected : e.value.icon, size: 20, color: e.key == rubrique ? Colors.white : AppColors.sidebarText),
                    const SizedBox(width: 12),
                    Text(e.value.label,
                        style: TextStyle(
                            color: e.key == rubrique ? Colors.white : AppColors.sidebarText,
                            fontWeight: e.key == rubrique ? FontWeight.w600 : FontWeight.w500,
                            fontSize: 14)),
                  ]),
                ),
              ),
            ),
          ),
        const Spacer(),
        const Divider(color: Color(0x26FFFFFF)),
        const SizedBox(height: 12),
        Row(children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: AppColors.ochre300,
            child: Text(initiales.isEmpty ? 'SA' : initiales, style: const TextStyle(color: AppColors.ochre900, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nom, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13), overflow: TextOverflow.ellipsis),
              Text((u['email'] as String?) ?? '', style: const TextStyle(color: AppColors.sidebarMuted, fontSize: 12), overflow: TextOverflow.ellipsis),
            ]),
          ),
          IconButton(
            tooltip: 'Se déconnecter',
            onPressed: _deconnecter,
            icon: const Icon(Icons.logout, color: AppColors.sidebarText, size: 20),
          ),
        ]),
      ]),
    );
  }
}

/// Mise en page d'un écran : contenu à gauche et carte à droite sur grand écran,
/// contenu puis carte l'un sous l'autre sur téléphone.
class PageLayout extends StatelessWidget {
  final List<Widget> children;
  final Widget? side;
  final bool sideFirstOnPhone;
  const PageLayout({super.key, required this.children, this.side, this.sideFirstOnPhone = false});

  static EdgeInsets padding(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 700 ? const EdgeInsets.fromLTRB(32, 28, 32, 32) : const EdgeInsets.fromLTRB(16, 18, 16, 24);

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    List<Widget> spaced(List<Widget> ws) => [
          for (var i = 0; i < ws.length; i++) ...[if (i > 0) const SizedBox(height: 20), ws[i]],
        ];
    final pad = padding(context);
    if (side != null && w >= 1180) {
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: ListView(padding: pad, children: spaced(children)),
        ),
        Container(
          width: 420,
          decoration: const BoxDecoration(color: AppColors.surface2, border: Border(left: BorderSide(color: AppColors.line))),
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 28, 20, 32), children: [side!]),
        ),
      ]);
    }
    final all = side == null ? children : (sideFirstOnPhone ? [children.first, side!, ...children.skip(1)] : [...children, side!]);
    return ListView(
      padding: pad,
      children: [
        Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1100), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced(all)))),
      ],
    );
  }
}
