/// CommuteShare Production-Grade System Design Core Suite
///
/// Top 5 Enterprise System Design Architectures:
/// 1. Resilience: Circuit Breaker with Canary Probing & Jittered Exponential Backoff
/// 2. Data Integrity: Idempotency Manager & Optimistic Concurrency Control
/// 3. Performance: Multi-Tier Caching (L1 LRU + L2 Storage) with Cache-Aside
/// 4. Eventual Consistency: Transactional Offline Outbox Queue (WAL Pattern)
/// 5. Security & Availability: Token Bucket Rate Limiter & OTP Brute-Force Defense
library;

export 'resilience/circuit_breaker.dart';
export 'idempotency/idempotency_manager.dart';
export 'cache/tiered_cache_manager.dart';
export 'sync/offline_outbox_queue.dart';
export 'security/rate_limiter.dart';
