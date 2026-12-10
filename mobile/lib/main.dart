import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'screens/login_screen.dart';
import 'screens/shell.dart';
import 'services/api.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Les polices sont livrées avec l'application (assets/google_fonts).
  GoogleFonts.config.allowRuntimeFetching = false;
  await initializeDateFormatting('fr_FR');
  final connecte = await Api.instance.restoreSession();
  runApp(SmartAgriApp(connecte: connecte));
}

class SmartAgriApp extends StatefulWidget {
  final bool connecte;
  const SmartAgriApp({super.key, required this.connecte});
  @override
  State<SmartAgriApp> createState() => _SmartAgriAppState();
}

class _SmartAgriAppState extends State<SmartAgriApp> {
  final _nav = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    Api.instance.onUnauthorized = () {
      _nav.currentState?.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
    };
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'SmartAgri',
        debugShowCheckedModeBanner: false,
        navigatorKey: _nav,
        theme: buildTheme(),
        locale: const Locale('fr', 'FR'),
        supportedLocales: const [Locale('fr', 'FR')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: widget.connecte ? const Shell() : const LoginScreen(),
      );
}
