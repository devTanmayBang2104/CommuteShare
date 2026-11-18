// Stub implementation for VM, mobile, desktop, and tests

class PlatformStorage {
  static final Map<String, String> _memStorage = {};

  static String? getItem(String key) {
    return _memStorage[key];
  }

  static void setItem(String key, String value) {
    _memStorage[key] = value;
  }

  static void removeItem(String key) {
    _memStorage.remove(key);
  }

  static void clear() {
    _memStorage.clear();
  }

  static void openUrl(String url) {
    // Stub for non-web environments (mobile/desktop/tests)
  }
}
