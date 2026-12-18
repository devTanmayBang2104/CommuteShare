/// CommuteShare Client-Side Resilience, Integrity & Security Patterns
///
/// Core architectural utilities:
/// 1. Resilience: Circuit Breaker with Canary Probing & Jittered Exponential Backoff
/// 2. Data Integrity: Idempotency Manager & Optimistic Concurrency Control
/// 3. Performance: Multi-Tier Caching (L1 LRU + L2 Storage) with Cache-Aside
/// 4. Eventual Consistency: Transactional Offline Outbox Queue (WAL Pattern) & Sync Coordinator
/// 5. Security & Availability: Token Bucket Rate Limiter, SHA-256 OTP Crypto & Brute-Force Guard
library;

export 'config/firebase_config.dart';
export 'resilience/circuit_breaker.dart';
export 'idempotency/idempotency_manager.dart';
export 'cache/tiered_cache_manager.dart';
export 'sync/offline_outbox_queue.dart';
export 'sync/outbox_sync_coordinator.dart';
export 'security/rate_limiter.dart';
export 'security/otp_crypto.dart';
