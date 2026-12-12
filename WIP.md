# Active hbBridge work package

[Português](WIP.pt-BR.md) · [Roadmap](TODO.md) · [Acceptance](docs/acceptance.md)

## Package 004: portable server credential protection

The first slice protects a configured SQL credential in hbBridge at rest on
Windows and Linux. Protheus continues to send only the opaque SQL profile and
application context. The common design must allow later NETIO, administration
and HTTP consumers; TLPP client-side protection requires a separate verified
provider. No secret-storage or transport-security capability is implied until
its own acceptance. See [credential review](docs/credentials.md).

- [x] C01: inventoried current configuration, consumers, diagnostic exposure and
  toolchain. Specified the versioned authenticated SQL password envelope,
  external-key file provider, compatibility and recovery boundaries. The
  Windows x64 and Linux x86_64 WSL2 probes passed for binary serialization,
  authenticated encryption, secure OS entropy and the synthetic Harbour/C/Zig
  ABI with pinned Harbour and Zig 0.16.0. Windows Authz and transient Linux
  service units validated the access model with synthetic data. Production
  provider validation remains in C02 and deployment identity acceptance in C05.
  See the [C01 design and evidence](docs/credentials.md#c01-native-building-blocks-and-local-administration).
- [x] C02: implement and test the portable local server provider and key lifecycle;
  authenticated encryption, unique nonces, context binding, explicit errors,
  no embedded master key and minimal secret lifetime. Prevent downgrade or
  treating ciphertext as a password when resolution fails.
  The Harbour/C/Zig bridge and initial synthetic test passed 45 checks on
  Windows, with a DACL restricted to the current user and LocalSystem. Ubuntu
  WSL passed 45 checks as root with mode 600, both with global Harbour
  r2610242111 and with an isolated managed Harbour r2609292008 and Zig 0.16.
  Private staging and exclusive publication passed normal, concurrent and
  controlled interruption tests on both platforms. A crash can leave a private
  staged key. Synthetic recovery tests on Windows and WSL remove the orphan after the
  interrupted process exits, creates a complete key and confirms retries do not
  replace it. The key publication guarantee excludes directory metadata
  durability after power loss.
  Simulated cleanup failures preserved an existing key on Windows and
  WSL, and preserved the published key and staged copy after publication on WSL.
  The reader now rejects unsafe existing-key permissions: synthetic Windows
  tests covered an Everyone grant and inherited DACL; WSL covered mode 0644
  and a synthetic key created and used by the unprivileged `nobody` identity.
  A synthetic envelope and its key were transferred and decrypted successfully
  Windows to WSL and WSL to Windows; changing each bound context field failed.
  Windows key paths now decode UTF-8 independently of the active Harbour codepage;
  the synthetic provider suite passed 48 checks on Windows and on WSL as root
  with global Harbour and Zig 0.16, including cross-codepage access.
  This checks the provider format, not INI migration or SQL authentication.
  The provider is integrated with structured SQL and the local credential
  editor accepted in C04. Verify access under the chosen identities during
  installation.
- [x] C03: integrate the provider into one MSSQL SQL-authentication profile with
  ODBC-safe escaping. Keep integrated authentication and existing configurations
  compatible; reject ambiguous plaintext/reference combinations and do not expose
  credentials through diagnostics, errors, config-info, discovery or logs.
  The managed ODBC patch no longer requests a completed connection string or
  includes the input in allocation errors; connection failure reports SQLSTATE
  and a fixed message. Synthetic missing-DSN redaction and the read-only real
  MSSQL suite passed on Windows. Structured INI/JSON references now survive
  normalization and resolve only for connection attempts; synthetic tests cover
  escaping, conflicting forms, absent keys, altered envelopes and redaction.
  The focused synthetic suite passed 24 checks on Windows and on Ubuntu WSL as
  root with the isolated managed Harbour/Zig toolchain.
  A read-only Windows/MSSQL probe encrypts the configured password in memory,
  builds a temporary protected JSON profile and uses the regular query path.
  The focused loopback fixture passed 23 checks per run on Windows and
  Ubuntu WSL, covering missing keys and altered authentication tags over
  TCP and HTTP. Provider causes remain distinct internally. Both transports
  returned the sanitized `CONNECTION_FAILED` result, and HTTP used status
  500. Responses and captured output contained no synthetic credential
  markers, Echo recovered after each failure and ODBC remained untouched.
  The full Harbour suite passed 920 checks on Windows. A later live
  SQL Server connection from Linux is recorded under C05. Deployment
  service-identity checks follow the credential installation procedure.
- [x] C04: provide a local credential utility with non-echoed input, no secrets in
  command-line arguments, atomic updates and documented key permissions, backup,
  manual update and migration. No automatic database password rotation.
  Provide an explicit connection test using the saved profile and credential,
  a harmless query, sanitized diagnostics and connection cleanup; do not start
  listeners, print secrets or change database data.
  A first local `--credential-test` mode tests an existing protected MSSQL
  profile with a fixed `SELECT 1`, returning only PASS/FAIL. Windows validation
  used a temporary protected profile against MSSQL and exercised the product
  executable without printing the password or envelope. A local key-creation
  command uses the existing exclusive, permission-restricted file provider.
  An internal INI update planner prepares only an existing encrypted password
  in memory and preserves unrelated bytes; it does not authenticate the new
  envelope or write files. Synthetic checks passed on Windows and Ubuntu WSL
  using the standalone Harbour parser. A separate update preparer authenticates
  the old envelope against the profile context, seals and verifies a replacement,
  and rejects credentials referenced by multiple profiles. Synthetic Windows
  checks cover the preparation and failure cases; it still writes no files.
  An isolated native terminal-input probe rejects redirected input and restores
  terminal state on tested cancellation paths; synthetic Windows and WSL PTY
  checks passed while the reader was still linked only into probes.
  A byte-level preflight rejects already-observed INI changes, but cannot prevent
  changes between comparison and publication. Synthetic local replacement probes
  passed on Windows/NTFS and WSL; Windows `ReplaceFileW` changed DACL inheritance
  metadata in both tested scenarios, even when trustees and rights stayed equal.
  An isolated Linux publication candidate passed synthetic WSL checks for
  cooperative locking, snapshots, metadata, unsafe files and failure outcomes.
  The standalone probe returned unsupported on Windows. NTFS `MoveFileExW`
  preserved the tested descriptor without an open reader but failed with one.
  A synthetic NTFS `FileRenameInfoEx` probe preserved owner, group and DACL with
  an open reader but lost an alternate data stream; SACL inspection was unavailable
  to the test identity. An isolated native probe detects the tested alternate
  stream and hard link and reports a missing SACL privilege without altering the
  file; successful privileged access and preservation remain untested. It does
  not authorize publication. Windows sharing tests block ordinary writers but
  reveal that delete sharing still permits replacement by another process. Linux
  tests also cover concurrent changes after staging and interruption leaving a
  restricted orphan; uncooperative writers can race.
  A synthetic integration test connects authenticated preparation to the
  isolated publisher: Windows refuses publication without modifying the INI;
  WSL publishes the fixture, decrypts the replacement and rejects a stale retry.
  The focused suite passed 51 checks on Windows and 53 on WSL with global
  Harbour, Zig and the project-patched ODBC core. No real SQL server was used.
  The isolated Linux publisher now verifies every directory from the root.
  Ubuntu WSL passed 25 checks as root and 24 as `nobody` on the Linux
  filesystem. Unsafe ancestors were refused before opening the lock and a
  private directory under a trusted sticky ancestor remained usable. The
  focused Windows credential suite passed all 51 checks, including refusal
  without modifying the INI.
  A test-only mode now connects the terminal reader, authenticated preparation
  and publisher against an isolated synthetic INI. Ubuntu WSL passed 53
  standard checks. All four interactive cases passed as root and as `nobody`:
  publication and reload, redirected input, cancellation and a concurrent
  INI edit. The focused Windows suite passed 51 checks and the update mode
  refused before prompting or writing. No live database was used.
  The terminal fixture now takes a bounded native INI snapshot before and
  after input. The reader and publisher share checks for regular files,
  path ownership and unsupported metadata. Earlier publication discarded
  a `nodump` inode flag despite an empty extended-attribute list. Both
  operations now refuse that fixture, preserving the file and its flag.
  The reader and publisher share a 1 MiB cap so an accepted replacement
  can be read again. On Ubuntu WSL, the standalone suite passed 41 checks
  each on tmpfs and ext4 as root, and 40 on tmpfs as `nobody`. Windows
  refused the snapshot without creating files. The integrated WSL suite
  passed 53 checks, and all four terminal cases passed as root and as `nobody`.
  These changes are linked into probes only.
  On Windows/NTFS, a read-only preflight now combines file attributes,
  stream enumeration and security inspection in the same handle when
  SACL access is available. It distinguishes a sharing conflict,
  unsupported metadata and missing privilege. The suite passed 19 checks,
  including preserving the original bytes, observed security and directory
  contents on refusal. The test token lacked `SeSecurityPrivilege`.
  The dedicated audit probe scopes privilege activation to a private thread
  token and diagnoses failures by stage and Win32 code. Refusal without
  assignment returned code 1300 and created no file. On 2026-11-27 a
  temporary local test account passed all 21 checks, including reading and
  comparing a protected SACL with a nonempty audit ACE and refusing to
  overwrite an existing fixture. The right, account, profile and synthetic
  file directory were removed.
  The existing rename probe now terminates the UTF-16 path passed to
  `FileRenameInfoEx`. Five repeated runs passed six checks each on NTFS,
  including both renames and fixture cleanup. The optional replacement
  fixture compares the staged and final owner, group, DACL and nonempty
  SACL, checks the reopened file and verifies the existing reader. The
  first authorized replacement run refused the staged descriptor before
  renaming and the temporary account, profile and fixture were removed.
  The revised probe compares descriptor components and reapplies the
  protected SACL to the stage. All 41 checks with a standard token passed,
  including equivalent layouts, meaningful ACL differences and refusal
  without the audit privilege. On 2026-11-28 the revised run with a
  temporary audit account passed all 44 checks. After replacement, NTFS
  preserved the observed security descriptor and protected audit ACE.
  The test right, account, profile and synthetic files were removed.
  The focused Windows test now passes the authenticated INI update to the
  NTFS fixture and reloads the published profile with the original key.
  It exercises refusal before NTFS file creation if the audit privilege
  is missing. This path is confined to the synthetic test executable.
  On 2026-11-29 the standard Windows suite passed 51 checks and the
  integrated NTFS refusal passed five, leaving neither target nor stage.
  The integrated run with an audit token passed all eight checks. It
  reloaded the new credential using the original key, refused stale
  preparation and removed the synthetic INI. Ubuntu WSL passed 53 focused
  checks as root. All four terminal cases passed as root and as `nobody`.
  The standalone publisher passed 41 checks as root and 40 as `nobody`.
  On 2026-11-29 the dedicated Win32 console reproduced an input read
  that kept waiting after Ctrl+C. Cancellation now interrupts the
  dedicated read thread before restoring the console mode. The standalone
  probe uses GTCGI on Windows to preserve the inherited input mode.
  Seven console cases passed, including Unicode with preserved edge spaces,
  a supplementary character, empty input, the 4096-byte limit, oversize input
  and Ctrl+C both before and after partial input. The probe checked echo
  suppression and exact mode restoration. Redirected input was refused.
  The Ubuntu WSL terminal suite passed all 16 checks as root and as `nobody`.
  The Linux executable now provides an offline `--credential-update` for
  existing protected MSSQL INI entries. The product scope requires an
  owned single-link INI with mode `0600` on a supported local ext filesystem.
  It checks access to extended attributes on an unnamed inode and refuses
  unsupported metadata. Conflicts and I/O failures are distinct. Exit 2
  means the rename completed and directory synchronization failed.
  On 2026-11-30 all eight product cases passed on WSL ext4. The published
  profile decrypted with the original key, the open reader kept the old
  bytes and the unrelated INI content and permissions were preserved.
  The product also refused metadata access under `nobody` and rejected
  tmpfs. The focused suite passed 53 checks and all four terminal cases
  passed as root and as `nobody`. The Windows product refused the command
  before input or file creation. Its focused suite passed 51 checks and
  five checks for NTFS refusal without the audit privilege.
  The 2026-12-01 review led to exact EOF verification and additional
  checks of the source and persistent lock before renaming. Synchronization
  retries `EINTR`, and publication requires the status output argument.
  The relaxed filesystem policy now requires an explicit test build,
  and builds without a publication mode refuse. The Linux publisher probe
  passed 43 checks as root and 42 as `nobody`. It preserved the INI when
  the lock was replaced and when the status argument was absent. The
  eight WSL product cases, the two Linux admission refusals and the
  Windows product refusal passed again. The interval between the final
  check and rename still requires coordinated maintenance.
  The standalone Windows probe now reads an existing synthetic NTFS INI
  through a single read handle. It checks file and security metadata on
  both sides of a bounded read, verifies EOF and denies write and delete
  sharing during the read. Its directory tree is controlled by the test.
  On 2026-12-02 four snapshot checks and 41 metadata regressions passed
  with the standard token. The manual run with the assigned audit privilege
  passed all 19 snapshot checks and 44 metadata and replacement checks.
  It confirmed binary equality up to 1 MiB, refusal for the tested sharing
  conflicts and reparse ancestors, and preservation of the protected audit
  ACE through replacement.
  The composed NTFS fixture now seeds and snapshots an existing synthetic
  INI, prepares the authenticated replacement from that snapshot and passes
  it to the existing-file publisher. The publisher holds an exclusive
  sidecar handle. The fixture exercises stale bytes, an occupied sidecar
  and cleanup in its own stable directory. The WSL regression passed 53
  checks and all four terminal cases as root and as `nobody`. On
  2026-12-03 the Windows suite passed 51 focused checks and all six
  ordinary-token checks of the composed fixture. Both NTFS operations
  refused before creating artifacts. The manual elevated run with
  `SeSecurityPrivilege` assigned passed all ten checks
  (`NTFS_PREPARED_STATUS=0`). It reopened the published INI, decrypted the
  replacement with the original key, refused the occupied lock and stale
  snapshot, and removed the synthetic files.
  A separate Windows test entry now admits ordinary absolute INI paths
  on directly mapped local drives and checks the resolved name on the
  NTFS file handle before reading. On 2026-12-03, all 14 checks with a
  standard token passed, including refusal of invalid paths, a reparse
  ancestor and missing audit privilege. A separate check refused a
  substituted drive. The manual elevated run passed all 28 checks with
  an ordinary Unicode INI path. It verified exact binary bytes, the
  1 MiB boundary, sharing conflicts and a protected audit ACE.
  The ordinary-path publisher fixture applies the same path checks to
  replacement. It verifies the destination, security descriptor and
  exclusive lock before rename. On 2026-12-05, the standard Windows
  token passed all 11 integrated checks, including refusal before file
  creation when the audit privilege was unavailable. The manual elevated
  run passed all 20 checks (`NTFS_INI_PUBLICATION_STATUS=0`) and the ten
  legacy publication checks. It verified authenticated reload, refusal
  with a stale snapshot, incompatible security, occupied or malformed
  lock and an existing stage, and left both directories empty.
  The Linux standalone publisher passed all 43 checks on WSL.
  The Windows executable now integrates the tested NTFS reader and
  publisher. It checks file and descriptor eligibility before prompting,
  selects a stream GT only for the update command and reads UTF-8 paths
  from the original Windows arguments. On 2026-12-06 both product
  checks with a standard token passed, including refusal before the
  prompt in a private console with inherited GT settings. The SQL suite
  passed 51 checks and both NTFS refusal fixtures passed all 6 and 11
  checks. The WSL publisher regression passed 43 checks. The manual
  elevated product run passed all six checks, including publication and
  authenticated reload, invalid arguments, redirected input, cancellation,
  a concurrent INI edit and refusal of an ineligible descriptor.
  The console checks verified echo suppression and mode restoration.
  C04 is accepted for the recorded local Windows and Linux scopes.
  Reference filesystem checks are recorded in C05.
- [x] C05: validate tampering, wrong/missing key, unavailable provider, Unicode,
  concurrent calls, cleanup and redaction; run real SQL acceptance with synthetic
  secrets where possible on Windows, plus Linux build/runtime and service identity
  acceptance. Record tested environments and explicitly retain uncovered scopes.
  On 2026-12-06, 48 Windows provider checks passed, including unrelated key
  rejection, Unicode paths across codepages and concurrent key creation.
  All 23 Windows loopback checks passed for missing keys and modified tags
  over TCP and HTTP, including redaction, recovery and bypassing ODBC.
  The expanded loopback suite passed 31 checks on Windows and Ubuntu WSL2
  on 2026-12-12. Both transports refused an unrelated valid file key,
  returned a sanitized error and answered Echo after the failure.
  A further run of the expanded suite released six clients together, one
  per transport and fault. Each checked its sanitized failure and unique
  Echo response. Three runs per platform passed all 50 checks, preserving
  fixture cleanup and leaving ODBC uninitialized.
  The native Ubuntu WSL2 build used the Microsoft ODBC Driver 18 to reach
  SQL Server on Windows through mirrored loopback. The read-only protected
  profile passed as root on 2026-12-06 and as an unprivileged Linux account
  on 2026-12-12. Both runs exercised the product connection command and
  `RPCRDD.Query` with `SELECT 1 AS ID`. The fixtures removed the encrypted
  profile and both temporary keys. On 2026-12-12 a transient systemd unit
  repeated the live MSSQL check under an unprivileged account. It verified
  that a product-created key was owned by that account with mode `0600`,
  and a separate Linux identity could not read it in the private test
  directory. The unit and its artifacts were removed. The Windows path test
  refused `C:\tmp` as a symbolic ancestor. Direct `F:\tmp` reached the audit
  check and was refused as expected under the standard token. On WSL ext4,
  42 publisher checks passed as an unprivileged user under `/var/tmp`, and
  the privileged product update suite passed eight checks there. The package
  accepts the recorded reference environments. Verify the selected paths and
  service identities for each installation.
- [x] C06: update bilingual configuration, deployment, dependency and security
  guides, acceptance evidence and ChangeLogs. Document migration and rollback;
  preserve the current protected-file workflow until replacement is accepted.
  The guides now describe the shipped commands, platform constraints and
  manual migration and rollback. The credential guide records the procedure
  for acceptance under the deployed service accounts and filesystems.
  The acceptance guide records the reference results and links to the
  procedure for each installation.

**Completion:** the SQL slice and utility work in their recorded Windows/Linux
scopes and failure cases, with reproducible checks and no secret leaks in examined
outputs. NETIO/admin/HTTP secret integration, Protheus/TLPP secret storage,
optional OpenBao/OS vault providers and TLS for each channel are separate future
work unless explicitly added with their own acceptance. `RPCRDD` remains generic.

## Previous package

Package 003 delivered controlled and registered-source turnover examples and
real Protheus TCP/HTTP drill-down within the recorded scope. A later visual
observation confirmed an SRE transfer over TCP and HTTP; historical reconciliation
remains open, as does standalone monthly-report acceptance. See
[package 003 history](docs/validation/package-003.md).
