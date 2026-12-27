# Operational review: security, capacity and resilience

[Português](operational-review.pt-BR.md) · [Roadmap](../TODO.md) · [Current package](../WIP.md)

This review records findings checked against the source, including the
2026-12-26 assessment of commit `43e6fd0`. The roadmap tracks implementation
and acceptance separately.

## Existing boundaries

- Protheus TCP currently has no client authentication or TLS layer, and its
  server bind defaults to `0.0.0.0`. HTTP is optional and uses separate service
  and admin credentials; HTTP TLS does not secure TCP or NETIO. Restrict listener
  access until the appropriate channel protection has been implemented and
  accepted. Direct HTTP TLS and Linux require separate acceptance. See
  [credentials](credentials.md), [HTTP](http.md) and [configuration](configuration.md).
- The caller resolves and supplies ERP context when a service needs it; the
  dispatcher does not automatically authenticate a tenant or infer company and
  branch. A trusted application addon may implement its own business rules.
- `MaxWorkers` bounds active workers, not every queue or resource. TCP closes
  connections at capacity; the HTTP adapter can return `BUSY`/503, but hbhttpd
  reads the body before adapter authentication and its accepted-socket queue is
  not explicitly bounded. See [HTTP limits](http.md).
- Syslog is linked but not connected to the host/RPC lifecycle. Logical SQL
  leases are tracked by the bridge; optional physical connection reuse belongs
  to the ODBC driver manager. Lease counts are not physical-pool occupancy.
  See [architecture](architecture.md) and [SQL connections](sql-connections.md).
- `RPCRDD.Execute` can have an unknown outcome after submission or a lost
  response. Current timeouts are separate per layer and do not establish a
  universal end-to-end deadline. Never automatically replay a potentially
  side-effecting operation merely because its response was lost. See
  [SQL execution](sql-execution.md) and [TCP framing](milestone2-framing.md).
- Protheus TCP uses one request per connection. The server closes the socket
  at worker capacity, and graceful stop joins admitted workers. The default
  30-second socket I/O timeout does not bound SQL or addon execution. The
  reported Windows port-exhaustion events came from a specific load test.
  [TCP server](../src/hb/transports/protheus/hbbridge.server.hb) · [Load evidence](sql-connections.md).
- `RPCRDD.Query`, `RPCRDD.QueryTyped` and `RPCRDD.Execute` share a process-wide
  mutex for the SQLMIX connection lifecycle. Calls on independent profiles
  wait behind the same lock. The driver manager can reuse physical connections
  while execution remains serialized. [SQL executor](../src/hb/services/hbbridge.query.hb).
- The addon cache budget covers retained bytes. Reading an artifact can
  still allocate the full eligible HRB. The cache mutex orders lookups and
  refreshes, and a slow read can delay lookups for other artifacts. Each
  invocation has its own HRB handle. [Cache and deployment](addon-publication.md).

## Worth considering in future packages

1. **Admission and overload:** measure queue, workers and wait times by
   transport; design bounded, configurable admission and deadlines at the layer
   where resources are consumed. Define rejection behavior, including 503 for
   service capacity and 429 when an explicit per-client rate policy applies.
   Test slow clients, concurrent overload, recovery and normal workloads.
   These are policy choices, not fixed payload limits.
   Measure full GC on rejected NETIO connections before changing it. Include
   socket reclamation, rejection latency and recovery after overload in the
   acceptance criteria. Assess shutdown deadlines independently of I/O and
   preserve outcomes of SQL operations already submitted.
   [NETIO listener](../src/hb/transports/netio/hbbridge.netio.hb).
2. **Operational telemetry:** define counters and bounded latency histograms by
   service, transport and outcome, so percentiles are derived from observations.
   Distinguish admitted/active/rejected work, SQL lock or connection wait and
   logical leases. Report physical-pool metrics only if a verified source exposes
   them. Limit label cardinality, exclude SQL/credentials/personal data, test
   collector failure and measure overhead. Evaluate a protected, optional
   Prometheus exporter after the internal contract exists.
   Define ownership of the Syslog socket and validate startup arguments before
   integrating it with worker threads. [Syslog](../src/hb/telemetry/hbbridge.syslog.hb).
3. **Client resilience:** assess an optional per-endpoint circuit breaker with
   bounded thresholds, cooldown, recovery probes and caller-visible state. Keep
   it separate from connection retry and operation replay; preserve total budget
   and allow retries only when the operation contract establishes safety.
4. **Contracts and native boundaries:** assess a versioned common result/error
   envelope without silently breaking existing clients or exposing native error
   descriptions. Maintain transport contract tests; test malformed inputs,
   ownership, cleanup and C/Zig/Harbour ABI under failure and concurrency.
5. **Dependency upkeep and comparisons:** the manifest pins Zig 0.16.0 archives
   and checksums and exact Harbour/hb_compile revisions; managed patch purposes
   are already documented in [dependencies](dependencies.md). Keep testing
   patch application and review upstream changes before each upgrade. Compare
   performance only with equivalent work and published methodology; an addon
   returning metrics alone is not equivalent to transferring a full dataset.
6. **Native resource limits:** assess a per-artifact read limit independently
   of the cache budget. Measure cache lock contention before splitting refresh
   by key, and test replacement ordering and late rejection under concurrent
   reads. [Artifact reader](../src/c/hbbridge.addon.path.c).
7. **Linux key creation durability:** handle interrupted synchronization and
   sync the containing directory after installing the key name. Test failure
   after the directory entry becomes visible and ensure a retry preserves an
   existing key. [Key storage](../src/c/hbbridge.credentials.native.c) · [Linux fsync documentation](https://man7.org/linux/man-pages/man2/fsync.2.html).
8. **Repeatable delivery:** run the existing native suite on Windows and Linux
   in CI with pinned dependencies and synthetic fixtures. Scope database and
   AppServer acceptance separately. Record the copyright holders' license
   decision and third-party notices before distributing releases.
   [Native runner](../scripts/test-hbbridge.ps1) · [Licensing](licensing.md).

The [SQL concurrency proposal](../TODO.md#future-package-sql-concurrency)
belongs to a separate WIP. Baseline measurements precede a prototype, and
the SQLMIX route retains its lifecycle lock.
