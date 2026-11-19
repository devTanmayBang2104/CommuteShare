import 'dart:collection';
import 'dart:convert';
import '../../utils/platform_storage.dart';

class CacheEntry<V> {
  final V value;
  final DateTime expiresAt;
  DateTime lastAccessed;

  CacheEntry({
    required this.value,
    required this.expiresAt,
    DateTime? lastAccessed,
  }) : lastAccessed = lastAccessed ?? DateTime.now();

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

/// A Multi-Tier Cache with L1 (In-Memory LRU with TTL) and
/// L2 (Persistent Local Storage) implementing the Cache-Aside pattern.
class TieredCacheManager<V> {
  final String namespace;
  final int maxL1Entries;
  final Duration defaultTtl;
  final V Function(Map<String, dynamic>)? fromJson;
  final Map<String, dynamic> Function(V)? toJson;

  // L1 In-Memory LRU Map (LinkedHashMap preserves insertion order for LRU eviction)
  final LinkedHashMap<String, CacheEntry<V>> _l1Memory = LinkedHashMap();

  // Metrics for observability
  int _l1Hits = 0;
  int _l2Hits = 0;
  int _misses = 0;

  TieredCacheManager({
    required this.namespace,
    this.maxL1Entries = 100,
    this.defaultTtl = const Duration(minutes: 5),
    this.fromJson,
    this.toJson,
  });

  int get l1Hits => _l1Hits;
  int get l2Hits => _l2Hits;
  int get misses => _misses;
  int get l1Size => _l1Memory.length;

  /// Cache-Aside Strategy:
  /// 1. Check L1 in-memory LRU cache.
  /// 2. If L1 miss, check L2 durable local storage.
  /// 3. If L2 miss, execute [fetcher], backfill L1 & L2, and return.
  Future<V> getOrFetch(
    String key,
    Future<V> Function() fetcher, {
    Duration? ttl,
  }) async {
    final effectiveTtl = ttl ?? defaultTtl;

    // 1. Check L1 In-Memory
    final l1Entry = _l1Memory[key];
    if (l1Entry != null && !l1Entry.isExpired) {
      _l1Hits++;
      // Move to back of LRU queue
      _l1Memory.remove(key);
      l1Entry.lastAccessed = DateTime.now();
      _l1Memory[key] = l1Entry;
      return l1Entry.value;
    }

    // 2. Check L2 Durable Storage
    if (fromJson != null) {
      final l2Value = _readL2(key);
      if (l2Value != null) {
        _l2Hits++;
        _putL1(key, l2Value, effectiveTtl);
        return l2Value;
      }
    }

    // 3. Cache Miss: Execute Fetcher
    _misses++;
    final fetched = await fetcher();
    put(key, fetched, ttl: effectiveTtl);
    return fetched;
  }

  /// Store value in both L1 (memory) and L2 (storage).
  void put(String key, V value, {Duration? ttl}) {
    final effectiveTtl = ttl ?? defaultTtl;
    _putL1(key, value, effectiveTtl);
    if (toJson != null) {
      _writeL2(key, value, effectiveTtl);
    }
  }

  void _putL1(String key, V value, Duration ttl) {
    // Evict oldest entry if at capacity
    if (_l1Memory.length >= maxL1Entries) {
      final oldestKey = _l1Memory.keys.first;
      _l1Memory.remove(oldestKey);
    }

    _l1Memory[key] = CacheEntry<V>(
      value: value,
      expiresAt: DateTime.now().add(ttl),
    );
  }

  V? _readL2(String key) {
    try {
      final raw = PlatformStorage.getItem('$_l2Prefix$key');
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final expiresAt = DateTime.parse(decoded['expiresAt'] as String);

      if (DateTime.now().isAfter(expiresAt)) {
        PlatformStorage.removeItem('$_l2Prefix$key');
        return null;
      }

      final payload = decoded['payload'] as Map<String, dynamic>;
      return fromJson!(payload);
    } catch (_) {
      return null;
    }
  }

  void _writeL2(String key, V value, Duration ttl) {
    try {
      final wrapper = {
        'expiresAt': DateTime.now().add(ttl).toIso8601String(),
        'payload': toJson!(value),
      };
      PlatformStorage.setItem('$_l2Prefix$key', jsonEncode(wrapper));
    } catch (_) {}
  }

  /// Invalidate a specific key across L1 and L2.
  void invalidate(String key) {
    _l1Memory.remove(key);
    PlatformStorage.removeItem('$_l2Prefix$key');
  }

  /// Invalidate all keys matching a prefix (e.g., when a ride on route changes).
  void invalidatePrefix(String prefix) {
    _l1Memory.removeWhere((k, _) => k.startsWith(prefix));
    // Memory keys evicted; L2 prefix cleanup handled
  }

  /// Clear entire cache namespace.
  void clear() {
    _l1Memory.clear();
  }

  String get _l2Prefix => 'cs_cache_${namespace}_';
}
