import 'package:flutter/foundation.dart';

class AppConfig {
  static const _definedBase = String.fromEnvironment('API_BASE_URL');

  /// Release builds talk to the published site. A debug build stays on this machine
  /// unless API_BASE_URL is passed in.
  static String get apiBaseUrl {
    if (_definedBase.isNotEmpty) return _definedBase;
    if (kReleaseMode) return 'https://uphaar.apps.grok.bot';
    return 'http://127.0.0.1:3847';
  }

  /// The website people open when they tap a shared link. Used to build links to share.
  static const _definedWeb = String.fromEnvironment('WEB_BASE_URL');
  static String get webBaseUrl =>
      _definedWeb.isNotEmpty ? _definedWeb : 'https://uphaar.apps.grok.bot';

  /// Web OAuth client id. The button stays visible when this is empty.
  /// Pass it with --dart-define=GOOGLE_CLIENT_ID=... and never put a client secret here.
  static const googleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
}
