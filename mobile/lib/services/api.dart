import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Adresse de l'API. Se règle à la compilation :
///   flutter run --dart-define=API_BASE=http://192.168.1.20:8000
/// Par défaut : 10.0.2.2 sur l'émulateur Android, localhost ailleurs.
String get apiBase {
  const fromEnv = String.fromEnvironment('API_BASE');
  if (fromEnv.isNotEmpty) return fromEnv;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:8000';
  return 'http://localhost:8000';
}

class ApiException implements Exception {
  final String message;
  final int? status;
  ApiException(this.message, [this.status]);
  @override
  String toString() => message;
}

/// Client de l'API SmartAgri, avec la session enregistrée sur l'appareil.
class Api {
  Api._();
  static final Api instance = Api._();

  String? _token;
  Map<String, dynamic>? user;
  final Map<String, Future<dynamic>> _cache = {};

  /// Appelé quand la session expire, pour revenir à l'écran de connexion.
  VoidCallback? onUnauthorized;

  Future<bool> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('smartagri_token');
    final u = prefs.getString('smartagri_user');
    user = u == null ? null : jsonDecode(u) as Map<String, dynamic>;
    return _token != null;
  }

  Future<void> _saveSession(Map<String, dynamic> res) async {
    _token = res['access_token'] as String;
    user = res['user'] as Map<String, dynamic>;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('smartagri_token', _token!);
    await prefs.setString('smartagri_user', jsonEncode(user));
  }

  Future<void> logout() async {
    _token = null;
    user = null;
    _cache.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('smartagri_token');
    await prefs.remove('smartagri_user');
  }

  Future<dynamic> _request(String method, String path, {Object? body, bool auth = true}) async {
    final headers = {'Content-Type': 'application/json'};
    if (auth && _token != null) headers['Authorization'] = 'Bearer $_token';
    final uri = Uri.parse('$apiBase$path');
    http.Response r;
    try {
      final req = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) req.body = jsonEncode(body);
      r = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 20)));
    } catch (_) {
      throw ApiException("Impossible de joindre le serveur SmartAgri. Vérifiez votre connexion.");
    }
    if (r.statusCode == 401 && auth) {
      await logout();
      onUnauthorized?.call();
      throw ApiException('Votre session a expiré. Reconnectez-vous.', 401);
    }
    if (r.statusCode == 204) return null;
    final data = r.body.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes));
    if (r.statusCode >= 400) {
      final detail = data is Map ? data['detail'] : null;
      if (detail is List) {
        throw ApiException(detail.map((e) => (e['msg'] as String).replaceFirst('Value error, ', '')).join(' '), r.statusCode);
      }
      throw ApiException(detail?.toString() ?? 'Une erreur est survenue.', r.statusCode);
    }
    return data;
  }

  Future<dynamic> _cached(String key, Future<dynamic> Function() load) {
    return _cache.putIfAbsent(key, () => load().catchError((Object e) {
          _cache.remove(key);
          throw e;
        }));
  }

  void invalidate(String prefix) => _cache.removeWhere((k, _) => k.startsWith(prefix));

  // Authentification
  Future<void> login(String email, String password) async =>
      _saveSession(await _request('POST', '/api/auth/login', body: {'email': email, 'password': password}, auth: false));
  Future<void> register(Map<String, dynamic> payload) async =>
      _saveSession(await _request('POST', '/api/auth/register', body: payload, auth: false));

  // Parcelles
  Future<List<dynamic>> parcelles() async => (await _cached('parcelles', () => _request('GET', '/api/parcelles/'))) as List<dynamic>;
  Future<void> saveParcelle(Map<String, dynamic> p, {int? id}) async {
    await _request(id == null ? 'POST' : 'PUT', id == null ? '/api/parcelles/' : '/api/parcelles/$id', body: p);
    invalidate('parcelles');
  }

  Future<void> deleteParcelle(int id) async {
    await _request('DELETE', '/api/parcelles/$id');
    invalidate('parcelles');
  }

  Future<Map<String, dynamic>> predict(Map<String, dynamic> p) async => await _request('POST', '/api/prediction/', body: p);

  // Carte agricole
  Future<Map<String, dynamic>> regions([int? periode]) async => (await _cached(
      'regions-$periode', () => _request('GET', '/api/carte/regions${periode == null ? '' : '?periode=$periode'}', auth: false))) as Map<String, dynamic>;
  Future<Map<String, dynamic>> region(String id, [int? periode]) async => (await _cached('fiche-$id-$periode',
      () => _request('GET', '/api/carte/regions/$id${periode == null ? '' : '?periode=$periode'}', auth: false))) as Map<String, dynamic>;
  Future<Map<String, dynamic>> meteoRegions() async =>
      (await _cached('meteo', () => _request('GET', '/api/carte/meteo', auth: false))) as Map<String, dynamic>;

  // Conseiller
  Future<Map<String, dynamic>> sendMessage(String content, String region, int periode) async =>
      await _request('POST', '/api/agribot/message', body: {'content': content, 'region': region, 'periode': periode});
  Future<List<dynamic>> history() async => await _request('GET', '/api/agribot/historique') as List<dynamic>;
  Future<void> clearHistory() async => _request('DELETE', '/api/agribot/historique');

  /// Région où l'utilisateur a le plus de surface ; Vallée du Bandama par défaut.
  Future<String> mainRegion() async {
    try {
      final ps = await parcelles();
      final area = <String, double>{};
      for (final p in ps) {
        final r = p['region'] as String?;
        if (r != null) area[r] = (area[r] ?? 0) + (p['superficie'] as num).toDouble();
      }
      if (area.isEmpty) return 'vallee';
      return (area.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
    } catch (_) {
      return 'vallee';
    }
  }
}
