import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../config/app_config.dart';
import '../../services/app_services.dart';
import '../l10n/app_strings.dart';

/// Global app settings: language (lo / en) + theme mode (light / dark / system).
/// Persist to SharedPreferences automatically on change.
class AppSettings extends ChangeNotifier {
  static const _kLang      = 'app_language';
  static const _kTheme     = 'app_theme';
  static const _kServerIp  = 'server_ip';

  AppStrings _strings   = AppStrings.lo;
  ThemeMode  _themeMode = ThemeMode.system;
  String     _serverIp  = '';  // empty = use production URL from AppConfig

  AppStrings get strings   => _strings;
  AppStrings get s         => _strings;
  ThemeMode  get themeMode => _themeMode;
  String     get langCode  => _strings.langCode;

  /// IP the user typed (e.g. '192.168.43.5'). Empty when using production.
  String get serverIp => _serverIp;

  /// Full URL currently in use — shown in the dialog as read-only hint.
  String get effectiveBaseUrl => _serverIp.isEmpty
      ? AppConfig.apiBaseUrl
      : 'http://$_serverIp:5000/api/v1';

  AppSettings() {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final lang  = prefs.getString(_kLang)  ?? 'lo';
    final theme = prefs.getString(_kTheme) ?? 'system';
    final ip    = prefs.getString(_kServerIp) ?? '';
    _strings   = lang == 'en' ? AppStrings.en : AppStrings.lo;
    _themeMode = _parseTheme(theme);
    _serverIp  = ip;
    if (ip.isNotEmpty) {
      AppServices.instance.api.updateBaseUrl('http://$ip:5000/api/v1');
    }
    notifyListeners();
  }

  /// Save the server IP and apply it to ApiClient immediately.
  /// Pass empty string to reset to production URL.
  Future<void> setServerIp(String ip) async {
    final trimmed = ip.trim();
    _serverIp = trimmed;
    final url = trimmed.isEmpty
        ? AppConfig.apiBaseUrl
        : 'http://$trimmed:5000/api/v1';
    AppServices.instance.api.updateBaseUrl(url);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kServerIp, trimmed);
  }

  Future<void> setLanguage(String code) async {
    _strings = code == 'en' ? AppStrings.en : AppStrings.lo;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLang, code);
  }

  void toggleLanguage() =>
      setLanguage(_strings.isLao ? 'en' : 'lo');

  Future<void> setTheme(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kTheme, _themeStr(mode));
  }

  ThemeMode _parseTheme(String s) => switch (s) {
        'light'  => ThemeMode.light,
        'dark'   => ThemeMode.dark,
        _        => ThemeMode.system,
      };

  String _themeStr(ThemeMode m) => switch (m) {
        ThemeMode.light  => 'light',
        ThemeMode.dark   => 'dark',
        _                => 'system',
      };
}
