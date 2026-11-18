// Web implementation using package:web window.localStorage
import 'package:web/web.dart' as web;

class PlatformStorage {
  static String? getItem(String key) {
    try {
      return web.window.localStorage.getItem(key);
    } catch (_) {
      return null;
    }
  }

  static void setItem(String key, String value) {
    try {
      web.window.localStorage.setItem(key, value);
    } catch (_) {}
  }

  static void removeItem(String key) {
    try {
      web.window.localStorage.removeItem(key);
    } catch (_) {}
  }

  static void clear() {
    try {
      web.window.localStorage.clear();
    } catch (_) {}
  }

  static void openUrl(String url) {
    try {
      web.window.open(url, '_blank');
    } catch (_) {}
  }
}
