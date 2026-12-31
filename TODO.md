# hbBridge roadmap

[Português](TODO.pt-BR.md)

Bring Harbour, C and Zig capabilities to Protheus and native Harbour clients
through one extensible implementation. [README](README.md) describes the
current product and intended architecture. A checked item records implemented
code or specifically identified evidence, not unrestricted platform acceptance.

[WIP](WIP.md) records the bounded active package, ordered tasks, decisions,
prerequisites and evidence. Continue there instead of reanalyzing this entire
roadmap. Reconcile completed items here when the package closes; intermediate
commits/publication preserve its progress. Package 001 MSSQL acceptance is complete; package 002 is typed SQL/native presentation.
HTTP maintenance was accepted in its recorded Windows scope. The
[typed SQL specification T01](docs/typed-sql.md) is complete as a contract;
T02 standalone Windows native proofs passed SQLite 252/MSSQL 75 checks with
zero failures. The [connector extension design](docs/typed-sql-connectors.md)
is implemented in T03: shared tagged SDD dispatch, typed service and TLPP dataset.
T04 adds explicit-schema native presentation with passing AppServer conversion/
storage and dataset regressions. Package 002 completed T05 in the documented
Windows/MSSQL scope; see [acceptance](docs/acceptance.md#join-browse-validation-on-2026-11-03)
and the [WIP](WIP.md) for subsequent work.
The [2026-10-12 extension review](docs/extensions-review.md) evaluates SQLRDD,
Duktape and CCHarbour as future packages, without adding runtime dependencies.

## Principles to preserve

- Harbour's familiar xBase syntax makes services approachable to AdvPL/TLPP
  developers; its runtime, RDDs and contribs supply the functional base.
- Harbour's native C API and the C ABI connect libraries and Zig; Zig provides
  native components and a build toolchain, with ownership/error contracts.
- NETIO/native serialization serves Harbour; an interoperable contract serves
  Protheus. Services and versions are shared independently of transport/codec.
- Use native `hbhttpd` and its dependencies for HTTP/REST and web
  administration of hbBridge/NETIO through the same core.
- **Generic executor:** Protheus supplies explicit tenant ID, company, branch,
  `xFilial`, dictionary/table sharing, physical names and application inputs.
  Trusted application addons may implement business rules, query configured
  sources and return results. Generic authorization never invents ERP context.
- SQL profiles are an opaque keyed map. Each call/dataset chooses an alias;
  the library has no demo default. Oracle alias naming does not imply an
  implemented Oracle connector. See [architecture](docs/architecture.md).
- Reuse VF IO `hb_vf*` for local/remote files; TLPP's future facade uses opaque
  session-owned resources, never serialized pointers.
- Keep one implementation in `src/`; examples launch it and tests share its
  components. Earlier proof-of-concept code is retained in Git history.
- Prefer Harbour hashes and TLPP JSONObject/THashMap. Arrays require a concrete
  native API/contract and documented allocation/copy/search considerations.
- Four-space own-source indentation and English identifiers. Files are
  lowercase; functions, procedures, methods, namespaces and classes use
  PascalCase. A class file uses the exact class name in lowercase.
  Preserve external API/native symbols and upstream formatting/notices.
- English documentation plus `.pt-BR` counterparts; use the three mandatory
  commit tools via the project-owned hbrun. See [standards](docs/standards.md).
- Start debugging with native `hbdebug`; HBDAP and its VS Code extension are
  optional later integrations, with separate worker/runtime acceptance.
- Remove arbitrary payload caps; distinguish runtime/API capacities from
  optional budgets. Negotiate blocks respecting MAXSTRINGSIZE and memory.
- Current Protheus contract is HBBRIDGE/1, framed JSON and gzip; future none/gzip
  negotiation is distinct from NETIO's native mechanisms.
- One host incorporates NETIO: data 0.0.0.0:2941, administration 127.0.0.1:2940
  with a separate credential, Protheus 0.0.0.0:1512; all configurable.

## Existing foundation

- [x] Multithreaded TCP host, shared registry/dispatcher, Health/Echo/ADDON.Execute.
- [x] Health exercises Harbour → C → Zig; static hbnetio composition in hbbridge.hbm.
- [x] TLPP frame HBBRIDGE/1|JSON|<JSON-byte-count> with complete string gzip;
  incremental zlib C codecs on the Harbour side.
- [x] In-memory PRG/HB compilation and HRB loading, local symbols per call,
  unloading and MT addon isolation/error regressions.
- [x] Server/client partial-send code and structured errors; forced TLPP failure
  and positive partial-send acceptance remain pending.
- [x] Protheus Health/ADDON/two 200,000-byte Echo calls manually accepted;
  varied request gzip 152,964 bytes, identical complete result.
- [x] SQLMIX/SQLite/MSSQL-ODBC Query, keyed dataset and database-side pagination.
  Manual AppServer acceptance passed 29 SQLite checks on 2026-10-04, reconfirmed on 2026-10-07
  at 16:13:33, thread 27136, `profile=sqlite_demo`. On 2026-10-08, native MSSQL
  passed 92 checks; Protheus TCP passed 29 and HTTP 13 each for MSSQL/SQLite.
- [x] Syslog UDP module exists; integration into call lifecycle is pending.
- [x] Shared protocol constants, rejection of other signatures/formats and
  [brainstorming transport review](docs/transports-sessions-security.md).

Intermediate behavior: mandatory gzip, whole JSON materialization, one
logical SQL connection per call and no OS service. Physical ODBC reuse is
opt-in, accepted for the recorded Windows MSSQL cases; its default policy is `off`.
Optional payload/wire budgets default 0;
buffers/timeouts/workers are settings within real runtime capacities. Pages are
implemented; streaming/negotiation remain pending. A repeated-character Echo
alone is not proof of fragmented/incompressible transfer; the later varied
Echo acceptance supplies that normal-flow evidence.

## Delivery sequence

0. Organization, shared composition and baseline regressions.
1. Extensible registry, embedded NETIO, configurable networking and client INI.
2. Product framing repair, negotiated transfer, persistence and memory policy.
3. SQL/ODBC acceptance, pages, DBF/NETIO and VF IO facade.
4. Addons, contrib services and useful C/Zig extensions.
5. OS service, security, administration, packaging and operational acceptance.
6. Jobs, batches and incremental processing; optional AMQP.

SQL can use today's contract while block transfer evolves. Large values depend
on milestone 2; DBF needs NETIO from milestone1. Debugging, C/Zig and service
infrastructure can advance alongside those stages; HBDAP does not block hbdebug.

## Milestone 0: organization and independent tooling

Historical [reorganization](docs/reorganization.md) preserved reference
revision b45595b, with normalized 72 checks and 74 after extraction; distinguish
test-fixture fixes from implementation changes.

- [x] Normalize local client 127.0.0.1 and fixture HRB identities; automate setup
  without skips. Compare the baseline before/after and record the reference.
- [x] Separate host/lifecycle, dispatcher, transports, handlers, addon loader,
  telemetry and clients; maintain shared hbbridge.hbm with separate entry points.
- [x] Keep examples/mvp as a launcher of the product, not duplicated sources.
- [x] Move Harbour integration/unit/contract tests and compile all Protheus
  tests with the `src/tlpp/` tree. Exercise Health and the sample addon in Harbour.
- [x] Validate product build/CLI and structural TLPP acceptance separately;
  milestone 1 AppServer behavior was accepted 2026-10-03.
- [x] Rename TLPP files/classes consistently and related Harbour/C/Zig modules;
  retain published U_ test entry names and PascalCase classes.
- [x] Adopt `.hb` for project-owned Harbour sources, `.tlpp` for Protheus and
  `.hrb` for compiled addons; migrate current source/build/doc references,
  preserving shared basenames, ordinary `.hbp` builds and `.prg` addon support.
- [x] Move maintenance tools to .hbcommit; preserve upstream notices and remove
  the bundled bin/harbour runtime from the layout.
- [x] Pin and resolve project-owned hb_compile, Harbour and checksum-verified Zig;
  compile the required runtime/tools/contribs rather than depend on local SDKs.
- [x] Parameterize proprietary TOTVS SDK directories/environment and optional
  installation-specific stop/start scripts. Pair English/Portuguese docs and document setup.
- [ ] Delegate selected external contrib dependencies, including OpenSSL, to
  hb_compile; consume generated environment, deploy runtime artifacts and
  validate cache receipts by capabilities/triplet/versions. No duplicate resolver.
- [ ] Resolve the pinned hb_compile native-Linux gap upstream or declare a
  supported WSL/Docker route; pin external package baselines/checksums as well.
- [x] Recompile/run renamed TLPP classes and revised optional-profile checks
  on the AppServer: reported recompilation after `.hb` migration;
  Query/Config/Connection/HTTP passed on 2026-10-07. All 16 configuration
  checks were true at 16:14:06, thread 30596. No compiler log/hashes supplied.
- [ ] Execute Linux bootstrap/build/runtime acceptance and other architectures;
  Windows results do not certify them. Record build receipts and exact artifacts.

## Debugging: cross-cutting work

Native hbdebug exists, but current loader/build does not yet enable a debug
profile. Keep Harbour debug metadata distinct from native C/Zig `-debug`.

- [ ] Development profile with -b, hbdebug linkage, suitable GT/terminal and
  documented activation/source paths. Apply it to PRG/HB compilation and HRB
  preparation, preserving module/source/line identity.
- [ ] Breakpoint/step/stack/locals/resume in a handler and addon, returning the
  correct RPC response. Start with a controlled request/worker and exclusive terminal control.
- [ ] Specify other-worker behavior during pause, debug timeouts and client
  disconnect without replaying side effects.
- [ ] Load/unload/fault/resume/stop cleanup without stale debug state; normal
  console/service must require no debugger UI. Provide an Echo/addon recipe
  with build/results, RPC correlation and separate TLPP/C/Zig investigation.

Initial acceptance: a real call stops, exposes stack/locals and resumes
correctly in both handler and addon; normal execution remains noninteractive.

Future HBDAP references: private hbdap and hbdap-vscode-extension repositories,
currently local development paths F:\GitHub\hbdap and
F:\GitHub\hbdap-vscode-extension. Existing upstream features are not delivered
or accepted in hbBridge automatically.

- [ ] Pin Harbour/HBDAP/hooks/patches, VS Code/extension/toolchain revisions;
  confirm supported runtime before optional integration with configurable paths.
- [ ] Separate controlled DAP channel, stdout/stderr/logs from DAP framing;
  clean sessions after disconnect and preserve native hbdebug operation.
- [ ] Validate breakpoints/continue/step/stack/locals in a real DAP client;
  advertise only proven capabilities. Install VSIX and document harbour-dap
  launch.json, executable/CWD/sources and chosen launch/attach modes.
- [ ] Test the installed VS Code extension against real handlers/addons,
  distinguishing simulated protocol tests from runtime tests.
- [ ] Validate worker identity, pause/resume scope and isolation before
  concurrent debugging; inspected HBDAP does not guarantee multithread/process.
- [ ] Dynamic PRG/HB/HRB source/breakpoint reload/unload invalidation, attach,
  lost debug client, call completion and host shutdown. Repeat hbdebug scenarios.
- [ ] Document separate TLPP/native debugging; do not claim unified stepping.

Acceptance: reproducible handler/addon DAP session also through installed
VS Code extension, with cleanup and documented capabilities/limitations.

## Milestone 1: common core, NETIO and network configuration

- [x] Record reference Harbour 3.2.1dev r2608271822/Zig 0.16.0/Windows x64 and
  AppServer 24.3.1.5; [acceptance](docs/acceptance.md) records exact scope.
- [x] Separate service handlers and transport representations; common registry
  includes name/version/signature/types/permissions/handler/dependencies/modes
  and exposes capability discovery.
- [x] Review xhb/trpc.prg/client and reuse its description/handler model,
  not XHBR wire format or mutable executor; keep parameters local to each call.
- [x] Namespaced services, structured types/errors and channel permissions;
  user/tenant authorization is future generic security, not ERP rule resolution.
- [x] One executable links hbnetio statically and hosts native NETIO plus
  Protheus adapters, sharing the core and isolating calls/resources.
- [x] Explicit host ownership of multithread listener connections and lifecycle,
  including restart/rollback; upstream operational patterns reused selectively.
- [x] NETIO data bind 0.0.0.0:2941 and separate admin 127.0.0.1:2940 with credential;
  configurable Protheus 0.0.0.0:1512, conflict/invalid-setting checks.
- [x] Configurable TLPP/test destination IP/DNS/port/timeout; reject 0.0.0.0
  as a destination. One strict INI/JSON schema with defaults < file < CLI,
  config-relative directories, executable-adjacent hbbridge.ini and --config-info.
- [x] Read active AppServer INI through namespaced static HBBridgeConfig:
  settings and optional SQLProfile, explicit overrides first. No demo default.
- [x] Earlier manual acceptance: 13 configuration checks, clock/RPC and 29 SQLite
  checks in report recorded 2026-10-04. Prior local stop-process failure is
  historical; that 2026-10-04 report supplied no compiler log/time/thread/hash.
- [x] Revised manual acceptance on 2026-10-07 after reported recompilation:
  renamed TLPP and all 16 configuration checks, including explicitProfile,
  noForcedProfile and invalidProfile; Query/clock/RPC/HTTP regressions passed.
  Times/threads supplied; actual compiler log, artifact hashes, call arguments
  and effective destination were not supplied. See [acceptance](docs/acceptance.md).
- [ ] Test nondefault host/port/profile with omitted arguments and record
  binary/configuration identity.
- [x] Optional size/time budgets and configurable chunks/workers validated
  against real capacities;0disables application caps/server deadline.
- [ ] Operational memory budgets and negotiated transfer capacities in stage2.
- [x] HB_EXTERN/REQUEST __HB_EXTERN__ and explicit contrib availability;
  native symbol linkage never authorizes all functions.
- [x] RPC filters HBBridge.Call and admin HBBridge.Admin.Status.
- [ ] Additional upstream -rpc/-rpc=module evaluation; these flags are not
  exposed by hbBridge's registry/ADDON.Execute host.
- [x] Native Harbour client/core/services integration, NETIO serialization and
  service-level hb_Serialize/hb_Deserialize blobs.
- [x] U/C/L/N/D/T/A/H types, binary/hash string keys; reject cycles, objects,
  blocks and live pointers. Test admin/filter/credentials/VF IO/shutdown.
- [ ] Cross-codepage/runtime serialization compatibility and session resource IDs.
- [x] Prior milestone 1 TLPP compile/RPC accepted 2026-10-03:3sources without
  compiler errors; renamed TLPP/profile behavior manually accepted
  in the 2026-10-07 regression after reported recompilation.

Acceptance: native remote/core service, continued Protheus Health/Echo/addons,
configurable channels and separate admin, with each client's interoperable
protocol. An arbitrary tenant/company remains explicit caller data.

## Milestone 2: framing, volumes and compression negotiation

Initial framing repair is delivered; handshake, persistence, blocks and
negotiated compression remain pending. See [milestone 2](docs/milestone2-framing.md).

- [x] Four-space Harbour sources/.editorconfig and shared HBBRIDGE/1 constants.
- [x] Incremental gzip send/receive on Harbour, CRC/final validation, canonical
  decimal JSON length, runtime-derived header capacity, truncation/length errors.
- [x] Remove fixed16MiB/wire/header128byte/eight-digit limits; expose
  hbbridgeruntimelimits: string/socket/zlib chunk and native NETIO timeout capacity.
- [x] Optional payload/wire0, read chunk65536, server timeout30000ms (0off),
  NETIO0→native-1, maxWorkers64; CLI/file policy validation.
- [x] Fragmentation beyond65535compressed bytes, header/trailer fragmentation,
  exact24000000byte Echo, JSON/gzip beyond16MiB, positive/zero policies and
  incremental compressor; earlier305check baseline passed.
- [x] TLPP complete-unit gzip reads, partial writes, structured errors,
  full comparison and incompressible fixture, optional constructor budgets;
  first3arguments retained, positive30000ms default timeout.
- [x] TLPP TimeCounter replaces Date/Seconds/day cap; regression expires budget.
  Adapt StopWatch's reported Windows ms/Linux seconds×1000 through HBBridgeTime.
- [x] Native monotonic C clock for Harbour deadlines/uptime, replacing civil-time
  hb_MilliSeconds; test advancement and concurrent reads.
- [x] Preserve U_HBBridgeConnectionTest and namespaced static utility APIs;
  [issue12](https://github.com/naldodj/totvs-protheus-open-issues/issues/12)
  documents reproduced units.
- [x] Manual Windows clock acceptance:Unix=false, delta1097.692700,
  normalized1097.773500ms after Sleep(1000), OK2026-10-04.
  Reconfirmed 2026-10-07 16:14:31, thread 27084: raw 1089.987500,
  normalized 1090.088100ms, OK.
- [ ] Linux clock, precision, clock adjustments/wrap and future build-unit changes.
- [x] Normal Protheus Health/ADDON/two 200,000-byte Echo calls accepted 2026-10-03
  and reconfirmed 2026-10-04 and 2026-10-07; varied request gzip 152,964 bytes.
- [ ] Forced socket failure/timeout/positive partial Send and exact host artifact;
  blocking Send has no timeout argument, and codec/JSON work is not budget-limited.

### Service/version contract

- [ ] Separate protocol/service versioning, discovery and unsupported capabilities.
- [ ] Small uncompressed handshake for TLPP; native NETIO capability RPC after connect.
- [ ] Negotiate codecs/compression/wire+expanded block sizes/pages/streams in
  both directions. Discover effective AppServer MAXSTRINGSIZE or configure it.
- [ ] Call ID, version, params, explicit authenticated context, deadline,
  result/metadata and code/origin errors; bind tenant as opaque caller context.
- [ ] Null/empty, exact integers/decimal/money, date/time/timezone, Unicode,
  binary/base64, named maps/arrays and byte counts; accept actual TLPP APIs.
- [ ] Versioned Health/Echo/ADDON/header/rows expectations with contract tests.
- [ ] Cooperative cancellation, idempotence and retries; never replay side
  effects automatically after an unknown/disconnected outcome.

### Persistence, pool and sessions

- [ ] Incremental framing first, then one in-flight request per persistent
  connection, explicit close, connect/read/write/call/idle deadlines.
- [ ] Configurable keepalive; measure TCP_NODELAY, needed heartbeat and
  idle/worker limits without equating live TCP with responsive application.
- [ ] Bounded pool keyed by endpoint/TLS/verified identity, exclusive lease,
  bounded queue/expiry and TLPP job/thread lifecycle before socket sharing.
- [ ] Reconnect backoff/jitter, separate retransmission/idempotence/unknown
  result and total budget; immutable correlation/identity/context per call.
- [ ] Evaluate an optional per-endpoint circuit breaker with bounded thresholds,
  cooldown, recovery probes and visible state. Coordinate shared state safely;
  do not replay side effects after an uncertain outcome.
- [ ] Cleanup areas/SET/transactions/buffers in every outcome; test
  STATIC/PUBLIC/PRIVATE and connector concurrency.
- [ ] Opaque session/user/tenant resources, TTL, owner validation and explicit
  close; disconnection releases transient resources by default.
- [ ] Resume requires authentication/deadline/revalidation/owner affinity;
  no automatic handle/transaction migration or storage-free durability.
- [ ] Multiplex only after pool: IDs, single reader, demultiplexed replies,
  coordinated writes/cancellation/backpressure.
- [ ] Sequential/coalesced/fragmented calls, slow consumers, expired tokens,
  network/AppServer failures; memory/workers/sockets/latency/tenant isolation.

Acceptance: sequential reuse and bounded pool, no write replay/context/resource
leaks; resume/multiplexing require their own tests.

### Incremental framing and consumption

- [ ] Version/codec/compression/call+stream ID/sequence/final/wire+expanded
  length validated before allocation/decompression. TCP is a byte stream.
- [ ] Partial/coalesced headers/bodies/writes, EOF/truncation/timeout/reconnect;
  evolve HBBRIDGE/1 without confusing JSON and transmitted lengths.
- [x] Read whole compressed response rather than decompress each Receive;
  normal varied Echo accepted, failure scenarios still pending.
- [ ] Compare TCP receive-buffer reuse and fixed `ReadChunkBytes` sizes before
  evaluating an opt-in memory-based policy. [Test proposal](docs/tcp-buffer-sizing.md).
- [ ] Inventory runtime/architecture/protocol/API capacities, logical volume,
  per-value/message limits, copies/expansion and installation memory policy.
- [x] Document NETIO64byte credential,8192open files/connection and certain
  uint32RPC/stream units, separately from Protheus frames/file volume.
- [ ] Negotiate per-block/connection limits in both directions; consume pages/
  blocks without full reassembly, producer pacing and bounded in-flight blocks.
- [ ] Large single fields/BLOB streams or remote IDs; a page can contain a
  column larger than MAXSTRINGSIZE. Evaluate native NETIO data/item streams.
- [ ] Ownership/expiry/cancel/disconnect cleanup; resume only where implemented.

### Compression and validation

- [ ] Negotiate none/gzip; independently compressed TLPP blocks compatible
  with native string APIs. Measure minimum size/gain/CPU/latency/local/remote use.
- [ ] Empty/incompressible/already-compressed data and native codec errors;
  interoperable binary fixtures, exact gzip vs zlib/DEFLATE wire identity.
- [ ] Expansion control during decode, not after allocation; trusted blocks
  or none profile where native APIs cannot bound expansion.
- [ ] Native NETIO compression versus HB_SERIALIZE_COMPRESS separately;
  avoid redundant compression. Unicode/binary/sizes/coalescence/failures/versions.

Acceptance: consistent types/errors on both clients; negotiated compression
and logical volume greater than a TLPP string, bounded measured memory and
per-value limits; tested slow-consumer/invalid-decode/disconnect behavior.

## Milestone 3: SQL, DBF and Harbour VF IO

### First Query and acceptance

- [x] SQLite first real backend and MSSQL/SDDODBC second; SQLMIX/RDDSQL and
  keyed alias/sql/header/rows/count/version through shared registry.
- [x] Server-owned plaintext configuration profiles in INI/JSON; never imply
  implemented encryption. [Credential proposal](docs/credentials.md) is portable.
- [x] Structured MSSQL keys for explicit SQL/integrated authentication,
  DSN or DSN-less destinations and optional TLS policy; safely build the ODBC
  string on the server while retaining the complete-string alternative.
- [x] Dedicated opt-in [MSSQL core test](scripts/test-hbbridge-mssql.ps1) with
  an explicit private config/profile and non-successful prerequisite failures.
  Compiling this route does not certify a database connection.
- [x] HBBridgeRPCDataSet with JSONObject, U_HBBridgeQueryTest, explicit pages,
  errors/EOF/close, common SQL/minimal launchers and alternate profile/config.
- [x] SQL aliases are opaque/case-sensitive, including MSSQL/pData; multiple
  profiles coexist. Optional client default is empty; explicit call wins.
- [x] SQLite file/concurrency/NETIO-vs-TCP regressions; manual 29-check dataset/
  pagination acceptance 2026-10-04 00:40:06 and later reconfirmations,
  latest 2026-10-07 16:13:33, thread 27136, profile=sqlite_demo.
- [x] Native MSSQL connect/query/page acceptance: 92 checks on 2026-10-08,
  SQL Server 16.0.1200.5, database/DSN pData, ODBC Driver 18.6.2.1 x64,
  SQL authentication; long text/binary, null/empty, Unicode and cleanup.
- [x] Manual Protheus TCP MSSQL and SQLite acceptance: all 29 checks each,
  2026-10-08, profiles `MSSQL/pData` and `sqlite_demo`.
- [x] Manual explicit MSSQL/SQLite Protheus HTTP acceptance: 13 checks each,
  2026-10-08, wrappers select `MSSQL/pData`/`sqlite_demo`, threads 25976/9916.
- [x] M06 controlled real-MSSQL failures/native timeouts and recovery:
  46 native checks, automated AppServer CLI 38 TCP/51 HTTP, zero failures,
  2026-10-14. Optional profile login/statement timeouts, safe errors and dataset
  cleanup; default regression 636 and native MSSQL regression 92 passed.
  [Evidence](docs/acceptance.md#sql-native-timeouts-and-appserver-recovery-on-2026-10-14).
  Confirmed manual AppServer validation at 14:30:50 São Paulo, thread 13796:
  all 38 TCP/51 HTTP checks passed, resolving the earlier seven failures per
  transport. [Manual evidence](docs/acceptance.md#manual-protheus-failure-recovery-on-2026-10-14).
- [x] M07 concurrent profile isolation and owned resource release: baseline
  accepted on 2026-10-14; the follow-up passed on 2026-10-15 for the native
  Windows and exercised manual summary scopes. Preserve the earlier failed load runs.
  458 native checks, 8 workers/192 calls through local/NETIO/TCP/HTTP; 417
  AppServer CLI checks, 4 jobs/112 TCP/HTTP calls. Zero failures. The SQL mutex
  remains enabled; no physical ODBC/heap leak or parallel SQL guarantee.
  Additional manual 40/100-worker runs report zero failures. Independent
  collection/drain controls passed four-worker and controlled-abort checks;
  the 300-second 140-worker retry returned all reports/3920 calls with
  16329 checks/857 failures. Both backlog 10 and the OS default failed.
  The earlier native regression passed 656/0; 32 TLPP sources compiled without
  source errors, followed by vendor exit 0xC0000409, before configurable pacing.
  The supplied 22 KB attachment is a pool
  proposal/DBAccess ODBC 10048 diagnostic, not successful acceptance.
  TIME_WAIT and Tcpip 4227 evidence records host port pressure without proving
  one process or the sole cause. The complete 130-worker log is reviewed:
  all reports/3640 calls, 15159 checks/41 failures, caused by 13 step-4 HTTP
  refusals (33 worker assertions plus eight parent checks); TCP passes and
  no THREAD ERROR appears. Later 5/15/20/30/150/500-worker summaries report
  all jobs collected, 83934 checks/0 failures; 500 workers report 58449/0.
  Accepted for the exercised summary scope, without individual thread/timing
  or binary/pool identity proof. A
  125-worker success was reported without a fully reviewed log.
  Current validation: isolated product build, 266 lease/configuration checks
  and full native regression 712/0. Final physical controls passed 61/0 each:
  after two cold warm-up leases, 13 measured `driver` leases reused one TCP
  connection; separate `off` used 13. Settings/temp/transaction/USE cleanup
  passed on the same connection, and pooled eight-worker/192-call native
  concurrency passed 458/0. Manual 500-worker summaries do not identify
  this native adaptation or prove it caused their success.
  [Native ODBC acceptance](docs/acceptance.md#odbc-physical-reuse-on-2026-10-15),
  [Historical follow-up](docs/acceptance.md#sql-concurrency-follow-up-on-2026-10-15)
  and [manual acceptance](docs/acceptance.md#manual-protheus-concurrency-on-2026-10-15).
- [x] Record manual execution of the revised TLPP launch pacing: arguments
  10–12 and CLI defaults 300/50/5000 ms preserve the supplied ramp and
  `GetEnvServer()`. Planned sleeps total 431450 ms for 130 workers and
  481450 ms for 140; `0/0/0` is a burst control. Launch consumes the test budget;
  reject impossible plans before `StartJob`. READY/GO still releases all
  workers together, so pacing does not imply lower query concurrency.
  Supplied 5–500-worker summaries include the new pacing fields and report
  zero failures; no compiler receipt or full per-worker trace was supplied.
- [x] Complete M07 within its recorded Windows/native/manual scope.
- [x] Record package 001 M08 time/memory baseline: common 1000-row paged
  fixture, native Harbour/TCP/HTTP off/driver processes and real AppServer
  TCP/HTTP, separate warmups, identified artifacts and OS process samples.
  [Results and scope](docs/acceptance.md#m08-performance-baseline-on-2026-10-16).
  M09/package 001 and the subsequent package 002 are complete; see [WIP](WIP.md).
- [x] Extend the visual benchmark with optional Protheus StartJob/REST and
  hbBridge TCP/HTTP comparisons plus a server-side Harbour addon. Keep the
  fixed fixture, warmups and distinct timing scopes; the addon returns statistics
  instead of dataset rows. Provide managed addon build/regression scripts and
  reuse one existing REST 2.0 listener with native Protheus Basic authentication.
- [x] Accept V01/V02 visual/comparison/addon execution for the recorded scope.
  Three manual AppServer/FWWebEx runs on 2026-10-19 passed all four client routes
  and the server-only addon, each with five measured traversals and two warmups:
  105 samples, 75 measured and 30 warmup. Report audit: 684 checks, zero failures.
  Local controller, REST, client-lifecycle, browser and addon checks retain their
  separate validation scope. Authentication, owned-resource cleanup and recovery
  evidence is recorded in the [acceptance](docs/acceptance.md#v01-v02-benchmark-acceptance-on-2026-10-19).
  D03 UTF-8/FLOAT integrity has scoped acceptance on 2026-10-21; M09 and
  packages 001 and 002 are complete in their recorded scopes.
  Manual TCP/HTTP CLI also passed a separate ten-row run; see
  [CLI scope and workload/timeout clarification](docs/acceptance.md#m08-manual-cli-validation-on-2026-10-19).
  Earlier isolated StartJob CLI initialization failures remain a distinct record.
  See the [benchmark guide](src/tlpp/tests/protheus/hbbridge.benchmark.test/README.md).
- [ ] Add a C addon-processing benchmark: hbBridge queries/serializes results;
  C consumes the result JSON and returns checks/metrics. Use a matched Harbour
  JSON control and separated native/SQL/RPC timings.
- [ ] Add the equivalent Zig addon-processing benchmark with identical JSON,
  algorithm and expected results. Native C/Zig processing is future work, not
  an implementation claim. [Design](docs/benchmark-evolution.md).
- [ ] Validate PostgreSQL and Protheus 12.1.2610 against the supplied Docker
  reference after connector/dialect/SDK/encoding preparation. Pin actual builds
  and image digests; isolate the existing environment and record backend/OS
  changes. [Reference and acceptance plan](docs/benchmark-evolution.md#postgresql-and-the-protheus-1212610-reference-environment).
- [x] Accept controlled MSSQL connection refusal, native statement timeout and
  recovery on Windows through native and AppServer TCP/HTTP routes in M06.
  This includes actual connector failures, separately from an unknown alias.
  [Evidence](docs/acceptance.md#sql-native-timeouts-and-appserver-recovery-on-2026-10-14).
- [ ] Extend connector, type/null and real-volume acceptance beyond the recorded
  Windows fixtures; other platforms/drivers require their own evidence.
- [ ] hbodbc/hbsqlit3 direct API where operations require it.

### Data-access evolution

- [x] Adapt `HBBridgeSQLPool` as a logical lease facade under the SQL lifecycle
  mutex: hash records with unique identity/profile/owning thread, stale/double/
  forged/foreign-thread return rejection, no acquisition retry loop and no
  shutdown with active leases. ODBC policy configuration preserves the facade.
  Logical native connections retain per-call lifetime; SQLite memory databases
  remain fresh. Isolated lease/configuration checks and native regression passed.
- [x] Accept MSSQL physical Driver Manager reuse within M07's Windows scope.
  Policy remains `off` by default; `driver` is opt-in on Windows ODBC 3.8,
  while Linux remains `off` pending separate runtime validation. Process
  environment lifetime retains the warm pool; driver/off controls passed
  61 checks each and pooled native concurrency passed 458. Reuse, clean
  sessions/transactions, timeouts, caller default zero and shutdown were
  exercised. Separate connection/authentication from query/count/fetch/encoding/
  transport measurements. RPC persistence and parallel SQL remain separate
  designs. [Acceptance](docs/acceptance.md#odbc-physical-reuse-on-2026-10-15).
- [ ] Extend physical pooling acceptance to Linux, integrated authentication
  and a second configured MSSQL database/profile; none is inferred from the
  current Windows SQL-authentication run.

- [ ] SQL bind values and size/precision/null type metadata; identifier resolution
  stays with the caller. Generic connector/dialect registry, including Oracle
  after real type/pagination acceptance; PostgreSQL sddpg/hbpgsql and MySQL sddmy.
- [x] Correct and accept UTF-8/FLOAT integrity for the Windows/MSSQL fixture:
  explicit UTF-8 TCP/HTTP, numeric wire codec, ODBC supplementary Unicode SQL
  input and Protheus NUL-safe serialization/parsing and dataset snapshots.
  AppServer: 80 checks/zero failures on 2026-10-21. Native binary is preserved;
  version-1 JSON rejects raw binary with `BINARY_JSON_UNSUPPORTED`; use explicit
  SQL hex/text projection. Caller CAST defines business scale; SX3/TOP_FIELD
  stay caller-resolved and logical metadata remains a future extension.
  [Evidence](docs/acceptance.md#d03-integrity-on-2026-10-21).
- [ ] Define a versioned binary/BLOB representation for JSON clients, with
  explicit encoding/type metadata and cross-client byte-integrity acceptance.
- [ ] Deferred: optional Protheus metadata addon or TLPP SQL projection rewriter
  using explicit JSON metadata for automatic CAST. Evaluate a restricted grammar,
  complete column/alias mappings and semantic preservation before implementation;
  Zig only after measurements. Keep caller CAST while the current WIP advances. [Decision](docs/dataset.md#deferred-metadata-addon-and-sql-rewriting).
- [x] Manual AppServer mock acceptance of Header, FieldInfo/FieldCount/FieldName,
  FieldExist/GetRow/GetRows, totals and previous/next/MoreToRead traversal,
  including page failure/recovery: 67 checks/31 mock calls, zero failures,
  2026-10-13 at 17:56:23 São Paulo, thread 32332. Pure helpers passed all 12
  checks at 17:56:45, thread 28300. D02's mock scope is accepted; D03 has
  subsequent scoped integrity acceptance on 2026-10-21; M06 has live acceptance,
  with M07/M08 and final M09 accepted in their recorded scopes. These runs exercise
  no transport, SQL backend or ERP table. [Evidence](docs/dataset.md).
- [x] ROW_NUMBER/BETWEEN pages, sentinel hasNext, explicit order, OpenPage/
  NextPage; gaps in business IDs do not control ordinal pagination.
- [ ] Keyset/cursors/snapshots/deadlines/expiry/large fields and write-stability
  acceptance; measure connector materialization rather than assume pages stream.
- [ ] Explicit transaction scope/commit/rollback/failure, isolated connections/
  workareas, reuse/concurrency/batch lifecycle. No implicit Protheus rule/lock.

### Future package: SQL concurrency

- [ ] Measure wait for `s_hSQLMutex`, SQL execution and end-to-end latency
  with overlapping calls on the same profile and on independent profiles.
  Keep the lifecycle lock on the SQLMIX route. Use valid single `SELECT`
  fixtures and compare throughput, p50 and p95 with equivalent results.
- [ ] Prototype an opt-in direct executor for `RPCRDD.QueryTyped` with a
  file-backed SQLite profile and an owned connection per call. Reuse typed
  conversion. Release the Harbour VM lock only around blocking calls that
  use native-owned data. Preserve bindings, types, NULL, page totals, wire
  envelopes and per-call `:memory:` semantics. Leave the journal mode to
  database configuration.
- [ ] Validate MSSQL on Windows and Linux. Preserve the existing process
  pooling policy, session cleanup, timeouts and protected profile handling.
  Evaluate per-profile and total admission bounds and a structured `SQL_BUSY`
  before submission. Verify shutdown/drain, saturation, recovery and
  continued progress of independent requests and the GC.
- [ ] Extend to `RPCRDD.Query` and `RPCRDD.Execute` after separate parity tests.
  Include Protheus-owned temporary tables, affected rows and outcomes after
  submission. Keep `HBBRIDGE/1`, client contracts and DML retry rules.
  [Operational review](docs/operational-review.md).

### DBF and VF IO

- [ ] Root/net: native RDD access; DBF/index/memo open/read/seek/write/lock/
  unlock/close under concurrency/disconnection.
- [ ] Equivalent authorized TLPP cursor/area IDs and cleanup; distinguish DBF
  RDD/NETIO from SQL Query, reusing representations only where appropriate.
- [ ] hb_vf* open/close/read/write/offset/size/directory/metadata by backend;
  local/net: first, advertise only verified features.
- [ ] Versioned Files.* TLPP facade, storage profiles/allowed paths, opaque
  session handles/TTL/close/disconnect; never serialize pointers or expose
  hb_vfHandle/configuration that leaks internal descriptors.
- [ ] Actual count/EOF/FError/partial operations/precise offsets, negotiated
  blocks without whole-file hb_vfLoad/Save outside memory policy.
- [ ] Seek/truncate/flush/commit/byte locks by provider; preserve RDD index/
  record locking. Cross-provider copy/rename with explicit unsupported errors,
  no assumed atomicity/equivalent semantics.
- [ ] Binary empty/large/offset/permission/disconnect round trips on both clients.

Acceptance: first SQL backend values/errors/close; then incremental datasets/
large fields within negotiated budgets, DBF indexes/locking/isolation and VF
binary integrity/errors/resource release. Additional MSSQL platforms/types
and Oracle require their own evidence.

## Milestone 4: modules, contribs and C/Zig

### Native presentation and shared query results

- [ ] Validate the optional standalone caller-supplied monthly turnover report
  visually over TCP/HTTP with a filled Protheus-owned temporary table. The
  registered-source dashboard was accepted separately; historical rule and
  measure reconciliation remains future work. See [package 003](docs/validation/package-003.md).
- [x] Visually validate the optional turnover example's SRE transfer evidence over
  TCP and HTTP for the observed movement. See [package 003](docs/validation/package-003.md).
- [ ] Reconcile turnover's historical transfer rules and evidence coverage for
  other movements. This application-specific work is not a generic hbBridge
  service requirement. See [reconciliation](docs/turnover-reconciliation.md).
- [ ] Extend dictionary-backed native examples with selected fields and JOINs
  over TCP/gzip HTTP. Define schema/source mappings per unique output alias,
  correct SX3 origins and explicit computed fields; test one-to-many ordering/
  totals, LEFT JOIN NULL preservation and the native destination's rejection
  policy. Preserve caller-owned tables, branches, business predicates, bindings
  and CASTs; no automatic SQL parser or server-side ERP inference. Generic
  SELECT execution already accepts backend-supported projections/JOINs;
  selected fields and explicit JOIN presentation were accepted in the recorded
  Windows/MSSQL scope. Broader computed fields, exact one-to-many totals,
  unmatched ERP rows and sharing combinations remain to validate. See
  [the scope](docs/sx3-metadata.md#selected-fields-and-join-queries).
- [ ] Future MEMIO result reuse: materialize once, publish immutable results
  behind authorized opaque handles and read through independent areas, with
  explicit lifetime/memory/cleanup and type-integrity acceptance. The native
  22+1-check probe is not a product cache service. Preserve fresh Query pages;
  [design and evidence](docs/evolution.md#in-memory-results-between-requests).
- [ ] TLPP adapter from an explicit schema/paginated dataset to client-owned
  FWTemporaryTable and native browse, preserving types/nulls and cleanup.
- [ ] Separate RPCRDD.Materialize/Release contract for committed MSSQL staging
  results: explicit profiles/schema, opaque handle/ownership/lease, metadata,
  atomic publication, expiry/crash cleanup and real connector cancellation.
  Do not assume local SQL temp tables or SQLite :memory: cross connections.
  See [the result-table design](docs/evolution.md#tables-for-native-protheus-presentation).

### Module execution and native extensions

- [ ] Evaluate xHarbour-SQLRDD catalog/index/type behavior as a reference;
  source/license review before reuse, no implied DBAccess wire compatibility
  or automatic SX3/TOP_FIELD lookup. Keep the accepted SQLMIX route.
- [ ] Optional Duktape C addon: pinned distribution, configured modules,
  explicit parameters/permissions, numeric representation, restricted bindings,
  allocation/time/cancellation and worker isolation acceptance.
- [ ] Optional CCHarbour adapter: explicit tools and job/status/cancel,
  protected provider settings, local/remote model policy and measured resource
  use. Do not promise a 2 MB hbBridge/model or privacy from Ollama selection alone.
  See [review and delivery order](docs/extensions-review.md).

- [x] Verify THREAD STATIC isolates per-thread state, including a shared HRB,
  while retained workers preserve values across calls/reloads. Keep request
  state explicit and intentionally shared mutexes synchronized.

- [x] ADDON.Execute shared module/params contract for both clients.
- [x] Publish installed HRBs by logical name and version. See the
  [addon publication guide](docs/addon-publication.md).
- [x] Review native PRG/HB/HRB reuse and validate `HBNETIOSRV_RPCMAIN` for
  upstream `-rpc=file` modules on Windows and WSL2.
  See the [compatibility probe](docs/validation/netio-rpc-modules.md).
- [x] Publish optional addon metadata and enforce declared parameter types,
  service dependencies and permissions over NETIO, Protheus TCP and HTTP.
  See the [addon contract](docs/addon-publication.md#describe-the-addon-contract).
- [x] Restrict published HRBs to configured directories and document operator
  trust. Verify symbol and STATIC isolation between simultaneously active HRBs.
  See the [directory policy](docs/addon-publication.md#restrict-published-addon-directories).
- [x] Verify replacement during active HRB calls with and without byte caching,
  late rejection of old snapshots and graceful stop after unload. Document
  deployment, rollback and the conditions that warrant process isolation.
  [HRB lifecycle](docs/addon-publication.md#replace-or-roll-back-a-published-hrb).
- [x] Distinguish the Zig toolchain from the extension language. Define and
  verify the numeric C ABI v1 with pointer and byte lengths, fixed-width status,
  alignment, caller ownership, result lifetime and reentrant execution.
  [Native C ABI](docs/native-abi.md).
- [x] Select the exact static Zig archive at build time on Windows and Linux.
  Verify executable dependencies and document the ABI, VM and lifecycle
  requirements for a future independently updated native module.
  [Static linkage](docs/native-abi.md#static-linkage-and-native-modules).
- [x] Replace the demonstration Health ABI with versioned pointer-and-length
  byte ranges. Verify binary and large buffers through the Harbour adapter.
  [Health byte buffers](docs/native-abi.md#health-byte-buffers).
- [x] Define VM entry rules and synchronized resource ownership for native
  workers. Verify native-owned input and results collected after join from
  Harbour-managed callers. [Worker boundary](docs/native-abi.md#vm-entry-and-native-workers).
- [x] Consume binary buffers and open VF files in v1 blocks within the
  Harbour process. [Byte streams](docs/byte-streams.md).
- [x] Version the wire representation of blocks and validate correlation,
  limits and canonical Base64. [Wire blocks v1](docs/byte-streams.md#wire-blocks-v1).
- [x] Negotiate limits and validate local ownership, sequence, flow control,
  cancellation and expiry in the block receiver.
  [Receiver v1](docs/byte-streams.md#receiver-lifecycle-v1).
- [ ] Integrate remote session admission with authenticated ownership,
  complete-message budgets and cleanup on disconnect.
- [ ] First useful C/Zig extension beyond Health with measured case and both
  clients. Select hbcurl HTTP/APIs, hbexpat XML, ZIP/file/data transformations.
- [ ] Discovery advertises only enabled/accepted dependencies; explicit unavailable
  capability errors. Versioned contracts permit new services without transports.

## Milestone 5: services, security and operations

### HTTP/REST and web administration

- [x] TLPP HTTP client/example with active AppServer INI settings, native
  FWRest, GET/POST/bearer, JSON service errors and the existing SQL dataset.
  Manual acceptance passed all 13 checks on 2026-10-07, initially thread 25672;
  reconfirmed threads 27296 (16:10:44–16:10:45) and 25456 (16:15:03–16:15:04),
  each in one second, São Paulo time; their SQL backend was unidentified.
  On 2026-10-08 the MSSQL/SQLite wrappers each passed 13 checks, threads
  25976/9916, including first/next/last-page values with explicit default aliases.
  See [the example](examples/http/README.md).
- [ ] Extend TLPP HTTP acceptance to alternate configuration, transport failures,
  larger/mixed Unicode values, other LIBs, HTTPS and additional SQL backends.

- [x] Optional `hbhttpd` adapter dispatches to the same registered services as
  NETIO and Protheus. Separate HTTP service credentials and admin permissions;
  default disabled, configurable bind/port, no default password.
- [x] Managed, revision-pinned `hbhttpd` patch exposes the JSON request body
  and makes the native worker count configurable. Use `hbtcpio`; `-hblib` is
  the library build mode, not a separate dependency.
- [x] GET health/catalog, POST JSON service calls and authenticated read-only
  web status for hbBridge and its embedded NETIO endpoints.
- [x] Verify HTTP startup/rollback, auth separation, JSON/SQL/addons, concurrent
  calls, shutdown/restart and unchanged TCP/NETIO regressions in the full suite.
- [ ] Direct HTTPS with `hbssl`/OpenSSL: reproducible SDK/runtime resolution,
  certificate/hostname/chain/renewal and TLS policy acceptance on Windows/Linux.
  HTTP behind a TLS reverse proxy is a separate deployment configuration.
- [ ] Broader REST verb/routes, OpenAPI contract, content/compression negotiation
  and client interoperability; retain generic services and explicit caller context.
- [x] HTTP response gzip/identity negotiation and bounded partial-send lifecycle;
  configurable send deadline/threshold/level and explicit TLPP gzip decoding.
  Windows native and isolated AppServer evidence is recorded in
  [the HTTP guide](docs/http.md). Request compression, direct TLS and broader
  content/transfer negotiation remain separate work.
- [ ] Evaluate a Zig 0.16-compatible HTTP adapter against measured hbhttpd gaps;
  preserve shared contracts/core and define C ABI/VM thread ownership. Compare
  conformance, resource use, lifecycle and Windows/Linux acceptance first.
- [ ] Configurable HTTP admission policies for the native accepted-socket queue,
  header/body resources and deadlines. Worker count alone does not bound the
  queue; native parsing reads the body before adapter authentication. Define
  overload responses, considering 503 for saturation and 429 for explicit
  per-client rate policies; test slow clients, recovery and normal load.
- [ ] Expand web administration beyond status: NETIO sessions/resources,
  metrics, configuration/credential management and privileged actions with
  authorization/audit, sharing the operational core rather than spawning hbnetio.

### Services, security and deployment

- [ ] Windows hbwin service install/uninstall/name/autostart and same config
  as console; noninteractive startup independent of working directory.
- [ ] Linux supervised/signals/start/recovery/install; stop admissions, bounded
  draining/cooperative cancel and coordinated NETIO/Protheus/admin/resource cleanup.
- [ ] Admin status/diagnostics with separate credentials/interfaces/permissions;
  generic service/profile/file authorization, distinct linked/exposed core symbols.
- [ ] TSSLClient (documented AppServer19.3.1.0+) with hbssl/OpenSSL; real build,
  SSLConfigure/certificate chain/hostname/deadline/renewal tests, no plaintext fallback.
- [ ] Production TLS versions/mTLS where needed; secure NETIO/admin separately,
  never assume Protheus TLS covers every channel or copy old SSL examples.
- [ ] Optional JWT with existing library/tJWT (17.3.0.19+ documented): allowed
  algorithm, signature/issuer/audience/exp/nbf/trusted keys/rotation; decoding
  claims is not authentication and signed tokens still need protected transport.
- [ ] Identity/token renewal, service/explicit-tenant authorization and persistent
  revalidation; invalid key/signature/audience/expiry/context/certificate tests,
  no secrets/tokens in logs. ERP context remains caller-resolved.
  Evaluate per-client identities, mTLS or scoped short-lived tokens and optional
  interactive TOTP without exporting backend secrets; NETIO requires its own
  gateway/protocol design. See [client authentication](docs/credentials.md#future-client-authentication-and-server-side-credentials).
- [ ] Portable authenticated encrypted INI secret/key-provider contract, external
  keys, local CLI set/delete/test and optional encryption-key replacement,
  later shared-core GUI; tamper/wrong
  key/nonce/ODBC escaping/atomic writes/backup/migration/service-identity tests.
  OS vaults optional, not a Windows-only requirement.
- [ ] Apply credential references/protection to SQL, NETIO/admin and HTTP on
  hbBridge and client secrets on Protheus; distinct external installation keys,
  no RPC secret bootstrap, and verified native TLPP decryption/provider support.
  Encryption in files and authenticated transport require separate acceptance.
- [ ] Credential-provider evolution: common server-side provider with optional
  OpenBao KV v2/AppRole or Agent/Proxy, authorized configured references,
  bootstrap/CA validation, cache/token renewal/redaction and Zig 0.16 ABI/memory
  acceptance. Store stable SQL credentials and support manual updates; automatic
  SQL password rotation/dynamic database plugins are outside this initial scope.
  Vault token renewal and encryption-key replacement do not change the SQL
  password. See the [credential review](docs/credentials.md). No service is
  implemented; this future work is not a prerequisite for MSSQL package 001.
- [ ] Configurable concurrency/timeout/queues/memory and driver/thread acceptance;
  connect Syslog lifecycle/calls, collector-failure resilience and redaction.
- [ ] Correlation/latency/errors/wire+expanded bytes/memory/active resources;
  distinguish process liveness and service readiness. Define bounded latency
  histograms, low-cardinality labels, SQL wait and logical lease counts; report
  physical-pool metrics only from a verified source. Exclude sensitive data,
  test collector failure and overhead, and evaluate an optional protected
  Prometheus exporter. See the [operational review](docs/operational-review.md).
- [ ] Automated RPC/NETIO/SQL/DBF/binary/limit/concurrency/network/module/driver
  regressions, Windows/Linux restart/stop/recovery/port-conflict/bad-config tests.
- [ ] Reproducible packaging with explicit versions, installation/diagnosis/
  upgrade/recovery docs, dependency notices and implemented-feature evidence.
- [x] Official Harbour/Zig licensing comparison and [proposal](docs/licensing.md).
- [ ] Resolve FileSig/loader hbnetio GPL provenance and StopWatch TLPP adaptation;
  preserve imported GPL maintenance tools, confirm owners/permissions before
  project LICENSE/notices/SPDX/adoption. No global license adopted yet.

Acceptance: reproducible service install, remote/configurable binds, separate
admin, tested stop/recovery/cleanup and verifiable environment/metrics/docs.

## Milestone 6: jobs, batches and incremental processing

- [ ] Submit/status/progress/result/cancel contracts, explicit session/user
  owner/expiry, bounded queue/concurrency/resource pacing and stated durability.
- [ ] NETIO streams/TLPP incremental consumption without blocking the whole job;
  adapt TRPC callbacks/loop/foreach/cancel while preserving hbBridge contract.
- [ ] Concurrent cancel/progress/result and suspected TRPC message conflict
  review; disconnect differs from cancel, native calls may not be interruptible.
- [ ] Idempotent submission, batch item results/errors, negotiated limits and
  explicitly advertised atomicity/transactions.
- [ ] Large import/export/transform on the server, only necessary returned
  results; measured memory/cancel/fault/cleanup, durability/resume only if built.

### Optional AMQP

- [ ] tAMQP ↔ RabbitMQ ↔ hbBridge consumer on AMQP 0.9.1, same registry/context;
  record TOTVS/C/C-Zig library build and TLS/vhost/confirms/requeue capabilities.
  TOTVS vhost parameter documented from 24.3.0.6.
- [ ] Correlation/ReplyTo/deadlines/message limits/large-result references,
  bounded prefetch/concurrency and authorized reply destinations.
- [ ] Durable queues/persistent messages/publisher confirms/ack after persisted
  result; redelivery/deduplication/idempotence, bounded retries and failure queue.
- [ ] Producer/worker/broker failure/duplicate tests; no exactly-once promise
  where the API cannot support it. Broker-free installations remain functional.

## Conditional investigations: gRPC and Zig transport

- [ ] Obtain target smartlink.proto: tGrpc documents a predefined Smartlink
  contract from 20.3.1.0, not arbitrary gRPC. Verify actual sendMessage(s),
  build/distribution constraints and supported streaming/deadline/error modes.
- [ ] Minimal interoperable TLS/credentials/metadata/explicit-context proof;
  use existing C ABI/wrapper libraries, not new HTTP2/HPACK/Protobuf stacks.
- [ ] Adopt/defer based on evidence/dependencies/license/cost; do not infer
  generic HB_Grpc support. HTTP/2 streams still share TCP packet-loss blocking.
- [ ] Compare Zig transport/buffers against Harbour: p95/p99 latency,
  throughput/CPU/memory/copies/failure/load, VM ownership/free and measured
  zero-copy only where actually implemented.
- [ ] Keep tSktSslSrv/Conn outside the primary path unless Protheus inbound
  connections have a concrete requirement. Document proof/build/decision.

## Decisions still to make

Exact versioned handshake/frame, block sizes/memory/compression thresholds,
accepted AppServer/connector/platform matrix, extra types/TLPP conversion,
first useful C/Zig service and contrib order, access/token/module/job durability,
TLPP pool scope/session affinity/TLS-gRPC-AMQP dependencies, credential editor/
key rotation and global license/distribution. Preserve xBase familiarity,
native reuse, generic execution and both client profiles throughout.
