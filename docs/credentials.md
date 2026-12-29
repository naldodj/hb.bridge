# Credentials on Windows, Linux and Protheus

[Português](credentials.pt-BR.md)

MSSQL profiles support a protected credential reference, `Username`/`Password`
in the profile, integrated authentication or an ODBC connection string.
Protheus sends the alias and query. hbBridge resolves credentials on the
server machine.

To follow the pattern of a profile that already uses `Credential`, start with
the [setup guide below](#configure-protected-mssql-profiles). To replace the
password of an already protected profile, see local updates on
[Windows](#local-password-update-on-windows) or [Linux](#local-password-update-on-linux).

## Configure protected MSSQL profiles

Use `MSSQL/pData` as the reference for `MSSQL/P1212610` and `MSSQL/P1212510`.
Each profile being protected needs its own `[Credential/...]` section and a password
envelope generated for that alias. Both credentials can use the same key
file as `MSSQL/pData`. The same SQL login can serve both profiles if it
has access to both databases.

| Section | Contents |
| --- | --- |
| `[SQL/<alias>]` | Connection settings. `Credential` points to the name of a `[Credential/...]` section. |
| `[Credential/<id>]` | `User` is the SQL login. `KeyId` points to `[Key/...]`. `Password` holds the profile's `enc:v1:` envelope. |
| `[Key/<id>]` | `Provider=file` and `Location` identify the master key file. Multiple credentials can use this `KeyId`. |

### Prepare the configuration

1. In a private copy of the INI, follow the `Credential` reference from
   `MSSQL/pData` to its section and note its `KeyId`. If `Location` is
   relative, keep the copy in the same controlled directory or use the
   absolute key path in the copy.
2. Verify that each profile has `Driver=MSSQL`, `Authentication=sql` and its
   connection settings. Choose a new credential ID per profile. If the
   profile has a `Username` entry, use that SQL login.
3. With the service stopped, run `--credential-create` for each profile and
   enter the password at the prompt, which disables echo. The command reads
   the existing `[Key/...]` section, seals the password and confirms that
   the envelope decrypts. Use the exact spelling and case of the profile
   alias, credential ID, `KeyId` and SQL login to bind to this context.

Run the executable directly in a console, such as Command Prompt on Windows.
PowerShell is optional. Prepare the private INI copy separately and supply the
connection identifiers to the executable. Substitute your installation's
absolute INI path, unused credential IDs, key ID and SQL logins.

```text
hbbridge.exe --credential-create "--config=F:\tmp\hbBridge-test.ini" --profile=MSSQL/P1212610 "--credential=<new ID for P1212610>" "--key-id=<pData KeyId>" "--user=<P1212610 login>" --write
hbbridge.exe --credential-create "--config=F:\tmp\hbBridge-test.ini" --profile=MSSQL/P1212510 "--credential=<new ID for P1212510>" "--key-id=<pData KeyId>" "--user=<P1212510 login>" --write
```

`--write` adds the `[Credential/<id>]` section, links the profile to it and
removes any inline `Username` and `Password` entries from that profile in
one publication. It requires a profile without `Credential` and an unused
credential ID. Publication follows the same path, filesystem and metadata
requirements as local password updates on [Windows](#local-password-update-on-windows)
and [Linux](#local-password-update-on-linux). On Windows, use the direct path
on a local NTFS volume and a session with `SeSecurityPrivilege`.

For review or manual editing, omit `--write`. Standard output contains the
`[Credential/<id>]` section with the envelope. Add it to the INI and
replace the profile's `Username` and `Password` with `Credential=<id>`.
In this mode, `--key=<key-path>` is an alternative to `--config`.
For automation, `--password-stdin` reads a single UTF-8 password from
redirected standard input. Use a secret source that passes the value
directly to the process.

### Test before activating

Use `--config-info` to check that the INI is accepted. Then use
`--credential-test` for each profile. It resolves the key, decrypts the
password, and logs in to MSSQL to execute `SELECT 1 AS ID`. The command returns
`PASS` or `FAIL` without opening listeners. Run it under the hbBridge service
identity to verify access to the key and ODBC DSN.

Run the following commands against the same INI copy used for enrollment.
Use the full path to the executable if it is outside the current directory
and the shell search path.

```text
hbbridge.exe --config-info "-config=F:\tmp\hbBridge-test.ini"
hbbridge.exe --credential-test "--config=F:\tmp\hbBridge-test.ini" --profile=MSSQL/pData
hbbridge.exe --credential-test "--config=F:\tmp\hbBridge-test.ini" --profile=MSSQL/P1212610
hbbridge.exe --credential-test "--config=F:\tmp\hbBridge-test.ini" --profile=MSSQL/P1212510
```

If `MSSQL/pData` passes and a new profile fails, first check the alias, ID,
login and `KeyId` used to generate its envelope. Then check the DSN, database
and login permissions. On Windows the DSN must be available to the process
at the executable's bitness. Activate the configuration after testing and
restart hbBridge to load it. [ODBC Data Source Administrator](https://learn.microsoft.com/en-us/sql/odbc/admin/odbc-data-source-administrator).

See the [Windows NTFS and MSSQL enrollment validation](validation/credential-enrollment.md).

## Key file permissions

The Harbour/C/Zig local provider is connected to the structured SQL path. The first
45 checks passed on Windows with a protected DACL; 45 also passed as root on
Ubuntu WSL with mode 600 using both the global Harbour and the project-pinned
managed Harbour/Zig toolchain in an isolated Linux filesystem. Actual
service-account permissions still require acceptance. Key creation writes and flushes a private staging file before
exclusive publication; a controlled process interruption left the destination
absent on Windows and WSL Linux. A crash can still leave a restricted staging
file requiring explicit inspection and removal; use a trusted directory and do
not assume crash durability. `KEY_CLEANUP_FAILED` means staging cleanup failed:
the final key may already exist, so inspect both paths before retrying.
Before writing a key, the Windows bridge verifies the protected DACL it created;
the Unix bridge rejects a staging file whose mode grants group or other access.
Before reading an existing key, the Unix bridge rejects group or other mode
permissions. On Windows, the reader requires a protected DACL containing only
explicit allow entries for the file owner, the current identity or LocalSystem;
other entries, including deny or inherited entries, are rejected conservatively.
The owner is considered trusted: the directory and its administration must be
trusted too. The service identity needs read and READ_CONTROL access, and can
differ from the owner. A dedicated group or additional administrator entry is
not accepted by this initial policy; provision the ACL accordingly. Inadequate
or unverifiable permissions return `KEY_PERMISSIONS_UNSAFE`; an inaccessible
file can instead return `KEY_UNAVAILABLE`. The checks do not prevent privileged
administrators or root from accessing files, and filesystem behavior and actual
service identities need their own acceptance.

## All credential consumers: current state and intended protection

The concern raised on 2026-10-08 applies to every credential, including the
AppServer client. Keeping a file outside Git does not encrypt its contents.
The following inventory was checked against the public host and TLPP sources;
no private configuration values were inspected for this review.

| Consumer | Current storage/use | Scope of the encrypted-storage design |
| --- | --- | --- |
| SQL profile on hbBridge | `[SQL/<alias>]` `Username`/`Password`, or `UID/PWD` in an ODBC string; integrated authentication omits the SQL password. | Resolve the SQL secret only on hbBridge. Protheus receives no SQL password and selects only the installed profile alias. |
| Native NETIO client/server | `[NETIO] Password` on hbBridge; Harbour clients supply the same usable secret to `netio_Connect()`. | Protect each consumer's local copy with its own credential provider. A Protheus NETIO facade and NETIO secret configuration have not been implemented. |
| Administration | `[Admin] Password` protects the native NETIO administration endpoint and the web administrator's Basic authentication. | Protect the installed secret; keep administrative access separate from service access. The current two admin endpoints share this setting. |
| HTTP service | `[HTTP] Password` on hbBridge; `[hbBridge] HTTPToken` in the active AppServer INI, or an explicit constructor argument, on Protheus. | Protect both installations. The TLPP client currently reads the token directly, without decryption, and sends it as Bearer authentication. |
| HBBRIDGE/1 TCP client | The current TLPP configuration has no authentication secret; the common TCP transport has no credential authentication/TLS layer. | Define authentication and protected transport separately; encrypted INI storage cannot add them to the wire protocol. |
| HTTPS private key | `PrivateKey` identifies a server-side PEM file when the TLS build/configuration is available. | Protect that file and its backups separately; a certificate path is not a private-key encryption provider. |

Implementation references: [host INI mapping](../src/hb/host/hbbridge.ini.hb),
[host validation](../src/hb/host/hbbridge.config.hb),
[NETIO adapter](../src/hb/transports/netio/hbbridge.netio.hb),
[HTTP authorization](../src/hb/transports/http/hbbridge.http.hb),
[TLPP HTTP client](../src/tlpp/hbbridge.http.client.tlpp) and
[TLPP TCP configuration](../src/tlpp/hbbridge.config.tlpp).

The intended common contract is a credential reference resolved locally by
the consumer, or a versioned authenticated ciphertext whose master key is
outside the INI and repository. Each installation/service identity owns its
key and provisioning procedure. An AppServer token and its hbBridge counterpart
may represent the same service secret, but their encrypted local copies must
not require distributing one universal decryption key. Credentials should
also be distinct by purpose: SQL, NETIO service, administration and HTTP service.
Only HTTP-service/admin separation is enforced by current validation.

Use a portable file provider on Windows/Linux, with permissions restricted to
the consuming service identity; OS vaults and OpenBao remain optional adapters.
[DPAPI](https://learn.microsoft.com/en-us/windows/win32/api/dpapi/nf-dpapi-cryptprotectdata)
is an optional Windows integration, not the sole cross-platform backend.
AppServer requires its own supported TLPP adapter and protected provisioning.
The exact TOTVS cryptographic API, supported cipher, key access and behavior
under the Windows/Linux AppServer service identities remain to be verified.
The Zig cipher candidate below does not establish that TLPP can decrypt it;
Harbour `HB_FUNC` exports do not become native AppServer functions.
Do not bootstrap access by returning SQL passwords, NETIO passwords or master
keys through an RPC secret service. Provision each consumer locally or through
an explicitly authenticated administrative channel.

SQL login and native NETIO require a usable secret at connection time; a
one-way password hash cannot replace those inputs. NETIO uses the password
as the stream-encryption key. A future HTTP-only verifier may have different
storage needs, but it requires an explicit authorization redesign; the current
HTTP adapter compares the supplied credential with its configured value.
Do not treat Base64, a hardcoded application key or a password hash inserted
in the existing `Password` field as encrypted credential support.

Protection in files and protection in transit have separate acceptance.
Pinned [Harbour NETIO documentation](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/contrib/hbnetio/readme.txt)
describes ZLIB/Blowfish, and the native adapter uses that stream rather than
a TLS certificate handshake. It must not be advertised as modern TLS with
certificate/hostname validation. HTTP Bearer/Basic secrets require protected
transport; acceptance over local HTTP does not accept HTTPS. The
[Bearer specification](https://www.rfc-editor.org/rfc/rfc6750#section-5.2)
requires protecting tokens in both storage and transport. SQL ODBC TLS,
NETIO transport protection and AppServer-to-hbBridge HTTPS need separate tests.

Before accepting encrypted credentials, verify both consumers on Windows and
Linux, with the actual service identities: no plaintext secret in either INI,
no fixed key in source/binaries, failure on tampering/wrong key/missing provider,
separate permissions/backups, atomic manual updates and explicit migration.
Exercise SQL, NETIO service/admin and HTTP service/admin, including the TLPP
client, and verify that diagnostics, discovery, logs and exceptions expose no
secrets. Missing decryption support must fail explicitly rather than pass the
ciphertext as a password or silently fall back to a plaintext copy. These are
acceptance criteria for the broader credential plan; only the initial SQL
provider and its recorded tests have been implemented.

For the referenced Protheus deployment, database passwords rarely
change, and a change requires manual coordination of database access, ODBC
and DBAccess settings. This deployment constraint defines the initial design:
securely store and resolve a stable SQL credential. Automatic SQL-password
rotation is outside this scope. hbBridge must support a future manual update
or migration of its own credential without automatically changing external
ODBC/DBAccess credentials. This is an operational requirement for this
installation, not a claim that every Protheus deployment follows that policy.

An INI file is portable. Encryption requires a separately managed key;
embedding both ciphertext and a fixed decryption key in the same installation
only hides the password from casual inspection. Windows Credential Manager
or DPAPI may be useful optional providers, but cannot be the only supported
backend for a product that must also run on Linux.

| Option | Advantage | Constraint |
| --- | --- | --- |
| Integrated authentication | No SQL password in hbBridge configuration. | Windows uses the process identity; Linux requires Kerberos credentials and renewal for services. |
| Structured SQL credentials or ODBC string in a restricted INI | Supported configuration for the current acceptance. | `Username`/`Password` or `UID/PWD` are plaintext secrets; backups and copied files carry them. |
| Encrypted password in INI, external key file | Same envelope and management workflow on both systems. | Key permissions, backup, optional encryption master-key replacement and service access require their own procedure; compromise of the running service still exposes usable credentials. |
| OS vault | Uses existing administrative controls. | OS-specific identity, provisioning and migration; optional backend behind the common contract. |
| External secret manager | Central secure storage and audit. | Additional service dependency; optional backend for reading stable SQL credentials. |

Proposed encrypted-storage baseline: public connection settings plus an authenticated,
versioned encrypted password envelope in `hbbridge.ini`, with the master key
provided outside that INI. The first portable provider can be a key file
restricted to the service identity; Windows/Linux vault providers can follow.
Configuration should record the provider and key identifier, not a hardcoded
key or master password. Integrated authentication remains available whenever
the installation can configure it.

## Structured SQL credential contract

The strict INI parser accepts the following sections and fields. The envelope
shown is illustrative. The [local editor](#management-utility) updates
existing protected credentials.

```ini
[SQL/protheus]
Driver=mssql
Authentication=sql
ODBCDriver=ODBC Driver 18 for SQL Server
Server=tcp:sql.example,1433
Database=protheus
Encrypt=mandatory
TrustServerCertificate=false
Credential=protheus

[Credential/protheus]
User=hbbridge_reader
KeyId=primary
Password=enc:v1:<authenticated-envelope>

[Key/primary]
Provider=file
Location=/etc/hbbridge/keys/primary.key
```

The protected profile uses structured SQL authentication. A profile with
`Credential` rejects `Username`, `Password`, a raw `ConnectionString` or integrated
authentication. Existing unprotected profiles keep their current validation.
The server applies the existing ODBC quoting rules and resolves the credential
immediately before connecting. The plaintext structured `Password` field reserves
the `enc:v` prefix to prevent an encrypted envelope being sent as a password.
Relative key locations are resolved against the configuration file directory.
JSON uses top-level `credentials` and `credentialKeys` objects with `user`,
`keyId`, `password` and `provider`, `location` fields respectively; the SQL
profile references its credential through `credential`.
Configuration validation checks the references and envelope prefix without
opening the key or connecting; missing keys, malformed envelopes and wrong
keys fail closed when a connection is attempted. `--config-info` is therefore
not a credential or database connection test.

The focused `-CredentialTransport` fixture exercises a missing key, an
altered authentication tag and an unrelated valid file key through
`RPCRDD.Query` on the TCP and HTTP loopback listeners. Both return the
sanitized `CONNECTION_FAILED` contract.
An Echo succeeds after each failure. The fixture checks the response data
and the ODBC connection state, and the runner checks the captured output
for synthetic credential markers. A shared start gate releases six
clients, one per transport and fault scenario. Each client checks its
own Echo ID after the sanitized failure. The suite joins all workers
before stopping the listeners and deleting the fixtures.
[Validation scripts](../scripts/README.md).

Version 1 uses XChaCha20-Poly1305. The file provider reads a 32-byte binary key
from the configured path outside the INI. The value after `enc:v1:` is padded
standard Base64 of the 24-byte nonce, ciphertext and 16-byte tag, in that order.
The plaintext is the UTF-8 SQL password. Each encryption uses a new nonce
from the OS CSPRNG. Entropy, format and authentication failures stop the
operation with a sanitized error.

On Windows the provider decodes key paths explicitly as UTF-8, independently of
the active Harbour codepage. Earlier builds could create or seek an unintended
name if a non-UTF-8 codepage was active. Existing deployments with such paths
should verify the actual key filename before changing configuration; the provider
does not move or replace existing keys automatically.

The current provider accepts nonempty UTF-8 passwords up to 4096 bytes, without
NUL, CR or LF. Each authenticated context field is limited to 1024 UTF-8 bytes.
These are current credential-provider implementation limits, separate from RPC
payload policies; oversized or invalid inputs fail rather than being truncated.

The authenticated data starts with the literal bytes `hbbridge/credential/v1`.
It then contains the purpose `sql`, canonical SQL profile identifier,
credential identifier, key identifier and SQL username, in that order. Each
field uses UTF-8 bytes preceded by its unsigned 32-bit big-endian byte length.
Use the identifiers resolved by the configuration parser so equivalent
lookups produce the same bytes. Each envelope is bound to one profile.
Moving it to another profile, changing a bound field or replacing the key
requires re-encryption. The database password stays the same.

## C01: native building blocks and local administration

The intended administrator interface is a local command mode of the same
`hbbridge` executable, using the same provider as the host. Local management
runs without listeners. Command names remain to be specified.

The first SQL slice stores the envelope in the INI and the key in a separate
binary file. The Harbour serialization probe establishes interoperability
for possible future structured secrets. Bound the envelope size and check
version and encoding before decoding. Authenticate before passing plaintext
to the caller. The configuration and key directory require administrator-
controlled write access. The envelope protects a copied INI without its key
and detects changes to the authenticated credential data. An attacker who
controls the host, its process or the SQL destination configuration is
outside this boundary.

Use the existing `hbbridge_zig` static library and a C/Harbour adapter. Pass
binary inputs as pointers with explicit byte lengths. Give the caller
ownership of output buffers and return a status code. Validate lengths and
capacities before accessing memory. Clear key and plaintext buffers owned
by the provider on every exit. Failed output is unavailable to the Harbour
caller.

Preserve the credential reference through both SQL profile normalization
passes and resolve it just before `RDDI_CONNECT` in the SQL pool. Audit native
ODBC diagnostics and allocation errors alongside RPC errors. The managed
driver no longer requests a completed connection-string buffer or passes the
input connection string to allocation errors. Connection failures retain a
validated SQLSTATE and a fixed message instead of driver-supplied text. A
synthetic missing-DSN test checks the native diagnostic and RPC response;
read-only MSSQL acceptance passed on Windows. Harbour and the ODBC driver may
still hold temporary plaintext outside the buffers the provider controls.

The initial WSL2 x86_64 checks on 2026-11-06 used the older system Harbour
3.2.0dev r2307062207 and Zig 0.16.0 cross-compiled from Windows. On 2026-11-11
the Windows x64 checks used managed Harbour 3.2.1dev r2609292008 and Zig 0.16.0.
Serialization preserved binary NUL and EOF bytes. The Zig tests rejected
altered ciphertext, tag, key, nonce and context. The Harbour/C/Zig ABI
probe passed with the pinned toolchain and exercised OS entropy through an
explicit `std.Io.Threaded` instance inside the linked Zig library. The probe
uses `Io.randomSecure` and fails on entropy errors.

The same three probes passed on 2026-11-11 with native Linux Zig 0.16.0,
pinned Harbour 3.2.1dev r2609292008 and GCC 16.2.0 in x86_64 WSL2
(Kali Linux userland). The Linux GCC bootstrap installs Harbour libraries to
`lib/linux/gcc`, the directory used by hbBridge's managed toolchain.
Run the [credential feasibility probes](../scripts/README.md#credential-feasibility-probes)
after bootstrapping on the target OS. The Linux executable also linked with
the GCC profile after enabling PIC in the Zig module and installing the
SQLite link metadata. A separate Harbour program compiled, linked and ran
via `hbmk2 -plat=linux -comp=zig` against the existing GCC-built Harbour
libraries in WSL2. On 2026-11-12 the clean Linux Zig bootstrap, managed contrib preparation,
product build and credential ABI probe passed on x86_64 WSL2. The GCC
profile also passed its bootstrap, product build and ABI probe. The
[dependency guide](dependencies.md#linux-compiler-selection) records how
to select either profile.

Windows Authz checks used an in-memory DACL and SID contexts without groups.
`LocalService` could read and could not write, `NetworkService` could not read,
and `LocalSystem` could write. In WSL2, transient systemd units exercised a
synthetic 32-byte file on the native Linux filesystem. With owner/group
`root:nogroup` and mode `0640`, the unit running as `nobody:nogroup` read it
but could not open it for writing. A unit running as `daemon:daemon` could
not read it. The units and synthetic file were temporary.
[Windows Authz API](https://learn.microsoft.com/en-us/windows/win32/api/authz/nf-authz-authzaccesscheck)
· [systemd service identity](https://www.freedesktop.org/software/systemd/man/256/systemd.exec.html#User=).

These checks establish feasibility. The production provider and its ABI
require C02 validation. C05 covers the deployed service tokens, filesystem
permissions after atomic replacement and real SQL connection acceptance.
The TLPP consumer has its own acceptance scope.

## Optional OpenBao provider: RFC review on 2026-10-07

The RFC recorded in `hbridge.news.txt` is feasible as a future optional
**credential provider** that reads stable SQL credentials from OpenBao KV v2,
alongside integrated authentication, encrypted INI with an external key and
OS providers. OpenBao remains separate future work; the [WIP](../WIP.md) starts
with a local provider. Neither OpenBao
nor a database secrets engine, dynamic credentials or an MSSQL plugin is a
prerequisite for the initial credential provider or package 001 MSSQL
acceptance. No OpenBao adapter, secret RPC service or credential-provider parser fields have
been implemented.

The intended SQL flow remains `Protheus alias/query -> hbBridge authorized
profile -> credential provider -> ODBC -> result`. Protheus resolves business
context and passes parameters; hbBridge resolves only the installed technical
credential reference. Vault address/mount/path/authentication belong to server
configuration. Avoid an unrestricted `ReadSecret(path)` service. Returning raw
secrets to Protheus would require a separately scoped use case, permissions and
protected transport; it is not needed for server-side SQL execution.

Zig's C ABI and Harbour `HB_FUNC` can implement an internal provider. They do
not register a callable function in the AppServer: the RFC's direct TLPP
`HB_BAO_READ(...)` call must be replaced by the existing bridge client/service
boundary. Compare a native adapter with [OpenBao Agent/Proxy](https://openbao.org/docs/agent-and-proxy/)
for authentication/renewal; either choice requires an identified runtime and
Windows/Linux acceptance.

[KV v2](https://openbao.org/docs/api/secret/kv/kv-v2/) supports versioned storage
and a configured `/<mount>/data/<path>` API with the `data.data` response envelope.
The mount must actually use v2. KV storage does not rotate an SQL password or
provide a database credential lease. The provider reads the installed secret;
administrators can explicitly update it after a coordinated manual credential
change. hbBridge does not alter the database password, write KV secrets or
update external ODBC/DBAccess settings automatically.

Dynamic issuance/SQL-password rotation is a separate future project only if
explicitly requested. It would require its own database-engine/plugin and
[lease lifecycle](https://openbao.org/docs/concepts/lease/) acceptance. The
2026-10-07 RFC review recorded `database-mssql` as community-supported rather
than built-in under the [plugin policy](https://openbao.org/community/policies/plugins/);
that finding is background for future evaluation, not a KV v2 prerequisite.

[AppRole](https://openbao.org/docs/auth/approle/) still needs protected SecretID/
token delivery. Use a service identity and scoped policies; an environment
variable alone does not make a credential ephemeral. [Response wrapping](https://openbao.org/docs/concepts/response-wrapping/)
is a delivery option, with TTL, expected creation path, single use and restart
reprovisioning. Validate HTTPS CA/hostname; do not forward tokens through
unauthorized redirects. Configure provider deadlines and unavailable-vault
behavior without silently falling back to another credential. Cache KV data
with an explicit refresh policy and invalidation when an administrator updates
the stored credential. Renew or replace OpenBao authentication tokens as
required by their TTL and invalidate access on revocation. Token renewal
maintains access to the same stored SQL credential; it does not change the
database password. Authentication bootstrap, token lifecycle and optional
encryption master-key replacement remain separate security procedures even with stable SQL
passwords.

The RFC code is conceptual and uses APIs from an earlier Zig version. The
pinned **0.16.0** HTTP client requires an `Io` instance and the current request/
response APIs; allocator, ArrayList and JSON APIs also differ. Its 4096-byte
buffer and 1 MiB read cap are sketch values, not hbBridge capacities. Define
buffer ownership, configurable policy and structured sanitized errors before
implementation, including required output length on insufficient capacity.

For the OpenBao provider, target **no application-managed local persistence of
destination passwords**; the encrypted-INI provider still stores ciphertext.
This does not mean no plaintext anywhere. TLS, JSON, Harbour strings and ODBC may copy
plaintext in memory. Freeing an allocation does not erase it; use the pinned
secure-zero API on owned mutable buffers and audit additional copies/driver
behavior. Minimize lifetime and copies without promising total erasure after
the handshake. Server providers should resolve/connect internally and return
only execution results or authorized sanitized diagnostics.

## Future client authentication and server-side credentials

The common server credential provider may eventually protect the SQL, NETIO,
HTTP and administration secrets used by hbBridge. This does not require a
remote service that returns those secrets: an authenticated client should
receive only permission to invoke authorized operations. The server retains
and uses the backend credentials. An external secret-export API would require
a separately justified contract and security review; it is not proposed here.

For unattended integrations, evaluate a distinct identity per client and
authenticated TLS, such as a client certificate, or a trusted identity provider
issuing scoped, short-lived access tokens. Certificates and token handling must
be supported and validated in each actual Protheus/Harbour client and transport;
the client still needs a protected private key or other bootstrap identity.
Limit authorization by service/profile and explicitly supplied application
context, audit access and support revocation. Protheus continues to resolve ERP
company, branch and permissions; client-provided values do not grant authority.
Certificate-bound OAuth access tokens are standardized in
[RFC 8705](https://www.rfc-editor.org/rfc/rfc8705).

[TOTP](https://www.rfc-editor.org/rfc/rfc6238) requires a shared secret and
clock coordination. It may be useful as an additional factor for interactive
administration; automatically generating it in an unattended client still
requires protecting that client's TOTP secret. Evaluate throttling, replay
prevention, recovery and trusted time before using it. No TOTP, mTLS or token
issuer is implemented by this proposal.

The current native NETIO protocol uses its configured password for the
connection. An unmodified NETIO client still needs that password; keeping it
server-only would require an independently designed gateway or protocol change.
HTTP, TCP and NETIO protections require separate validation. This is later work,
not a prerequisite for the current local SQL credential-provider slice.

## Management utility

For day-to-day operation, see the [setup guide](#configure-protected-mssql-profiles)
and the local update requirements on [Windows](#local-password-update-on-windows)
and [Linux](#local-password-update-on-linux). The publication probes below
record the limits of each candidate at its validation stage.

Create a new random file-provider key locally:

```text
hbbridge --credential-create-key --key=<key-file-path>
```

The parent directory must already exist. The provider restricts access and
publishes the key exclusively, so it never replaces an existing file. The
command starts no listeners and returns only PASS/FAIL. After failure, inspect
the destination and any private staged files before retrying: a cleanup error
can occur after the key was published. Follow the recovery guidance below.
The command creates a key only; it does not create or modify a credential.

An internal INI planner can prepare the replacement of an existing encrypted
password while retaining unrelated bytes, comments, BOM and line endings. It
validates the INI and the new envelope's canonical structure but does not
authenticate the envelope, read or write the configuration file, or detect
concurrent edits. The future editor must create and authenticate the envelope
against the intended context, then separately protect against conflicting edits
and publish the update atomically. This planner is not a management command.

A separate internal update preparer uses the supplied INI snapshot and its
configuration directory to resolve the protected MSSQL profile. It authenticates
the current envelope against the profile, credential, key and user, seals and
verifies the replacement, then invokes the planner. A credential referenced by
multiple profiles is rejected because its envelope is bound to one profile.
The preparer does not connect to SQL, read the configuration from disk, detect
concurrent edits or publish the result. Harbour-managed plaintext may remain in
memory beyond the lifetime of variables; the provider wipes only its own buffers.

An additional byte-level preflight returns `CONFIG_CHANGED` if a newly observed
snapshot differs from the original, including same-length and embedded-NUL
changes. It cannot prevent an edit after comparison; the eventual publisher must
recheck under a documented coordination mechanism and cannot assume that
non-cooperating editors honor an advisory lock.
If a sidecar lock is adopted, its identity must remain stable while any writer
can hold or await it; deleting and recreating that file can split participants
across different locks. Compare again immediately before publication, and
state explicitly that external editors which ignore the protocol can still race.

The synthetic local replacement probe compares a sidecar lock across processes,
staging, a conflicting edit, an open reader and file metadata. On the tested
Windows NTFS volume, [`ReplaceFileW`](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-replacefilew)
changed DACL inheritance metadata with both inherited and protected test DACLs;
the observed trustees and rights remained equal. Explicitly reapplying the old
descriptor restored it in these tests, but that extra step is not an atomic
security guarantee. A WSL local-filesystem probe passed the limited mode/owner,
reader, rename and directory-sync checks. In both environments, a synthetic
editor that ignored the lock and wrote after the preflight had its change
overwritten by replacement. Neither result proves crash durability,
extended-ACL preservation or safety against editors that ignore the lock.
Production file publication remains unimplemented.

An isolated Linux publication candidate is exercised by the
[standalone probe](../tests/probes/hbbridge.credential.publish.probe.hbp) and
the synthetic integration fixtures. It is only linked into test targets.
It locks a persistent sidecar, checks the
expected bytes again, creates a same-directory exclusive stage, copies the file
owner and mode, syncs the stage and renames it. It rejects symbolic and hard
links to the target, group/other-writable targets or publication directories,
targets owned by another identity and visible extended attributes.

The absolute path is opened component by component from the root. Each
directory must be owned by root or by the effective user. Symbolic links and
`..` are rejected. A group/other-writable ancestor is permitted only with the
sticky bit, as in a private directory under `/tmp`. The publication directory
itself must exclude group/other write access. The Ubuntu WSL probe passed 25
checks as root and 24 as `nobody`, including refusal of unsafe paths before
creating a lock. A trusted search-only ancestor also passed. The root run
tested a directory owned by `nobody`.
[Linux `openat()` and `O_NOFOLLOW`](https://man7.org/linux/man-pages/man2/open.2.html),
[Linux directory sticky bit](https://man7.org/linux/man-pages/man7/inode.7.html).

A bounded native snapshot is now used in the terminal update fixture. It
opens the same validated regular file as the publisher, verifies identity
and metadata around the read and leaves the lock and staging paths untouched.
The fixture compares a second snapshot after the password prompt. The
reader and publisher accept up to 1 MiB for the snapshot and its replacement.
Publication rechecks the original under its lock. The fixture limit is
independent of server configuration loading.

A file marked `nodump` was accepted and lost that flag in the earlier
candidate even though its extended-attribute list was empty. The candidate
now inspects inode flags and refuses unsupported metadata before proceeding.
The deployment filesystem and attributes hidden from the effective user
remain part of acceptance. [Linux inode flags](https://man7.org/linux/man-pages/man2/ioctl_iflags.2.html),
[extended attribute visibility](https://man7.org/linux/man-pages/man7/xattr.7.html).

Its Linux status 8 means publication occurred but directory sync failed: callers
must inspect the destination, not assume a retry is harmless. Test-only failure
injection is compiled solely into the probe. A crash may leave a staging file.
The lock covers cooperating writers only, not arbitrary editors. Extended-attribute
visibility depends on the caller's privileges; absence from the listing is not
proof that no inaccessible attribute exists. Deployment filesystem semantics
and service identities remain to be validated. Windows returns unsupported
without writing. On the synthetic NTFS fixture, `MoveFileExW`
preserved the observed descriptor without an open reader, but failed with a reader
open; this is not sufficient to accept a Windows publisher. A further synthetic
NTFS probe using [`FileRenameInfoEx` with POSIX semantics](https://learn.microsoft.com/en-us/windows/win32/api/winbase/ns-winbase-file_rename_info)
preserved the observed owner, group and DACL with an open reader, for the tested
inherited and protected DACLs. The replacement discarded a synthetic alternate
data stream. SACL inspection failed with error 1314 for the test identity. Thus,
comparison of owner, group and DACL alone does not establish metadata preservation;
the Windows publisher must explicitly handle or refuse unsupported metadata before
it can be connected to the utility. These probes do not establish behavior for
other filesystems, ACLs, privileges, or readers that deny delete sharing.
An isolated native stream-enumeration probe now rejects a named stream and a
hard-linked file and accepts the tested unnamed stream and UTF-8 filename. It
does not inspect every kind of Windows metadata or authorize replacement; it is
compiled only into its synthetic probe and is not linked to the utility.
The probe can also attempt to read the SACL without changing the caller's token.
It reports missing `SeSecurityPrivilege` rather than assuming an inaccessible
SACL is empty. Microsoft documents that SACL access requires the enabled
[`SeSecurityPrivilege`](https://learn.microsoft.com/en-us/windows/win32/secauthz/sacl-access-right).
The unprivileged Windows fixture exercises the refusal. The optional audit
fixture also validates SACL access and the scoped privilege lifecycle.
Preservation during atomic replacement remains open.

The isolated Windows `metadata` probe composes these checks. It accepts an
absolute drive-qualified path to the unnamed stream. It opens its own disk
file handle with read sharing, rejects extra file attributes, links and
named streams, and inspects the security descriptor through the same handle
when SACL access is available. When the token lacks `SeSecurityPrivilege`,
a basic handle can identify unsupported metadata, but a regular candidate
still returns privilege required. The probe does not change the token,
create auxiliary files or attempt replacement. Its handle is released before
returning, so this verifies a preflight step only.
[Windows SACL access](https://learn.microsoft.com/en-us/windows/win32/secauthz/sacl-access-right),
[Windows reparse points](https://learn.microsoft.com/en-us/windows/win32/fileio/reparse-points-and-file-operations).

The optional `--require-audit` test requires an identity already assigned
`SeSecurityPrivilege`. The probe enables it on a private thread token for
the synthetic case and restores the previous state. It creates a new
fixture with a protected SACL and a read-audit ACE, checks the SACL through
the metadata probe and compares it before and after inspection. Failure
diagnostics contain only the test stage and Win32 code. On 2026-11-27 the
suite passed all 21 checks under a temporary local account on NTFS. It
confirmed the protected audit ACE was unchanged by inspection and refused
to overwrite the existing fixture. Cleanup confirmed that the test right,
account, profile and directory of synthetic inputs were removed.
[Privilege activation and restoration](https://learn.microsoft.com/en-us/windows/win32/api/securitybaseapi/nf-securitybaseapi-adjusttokenprivileges).

The optional `--require-audit-replace` fixture exercises the next NTFS step.
The probe uses fixed synthetic content and reserved, newly created files.
The first privileged run refused the replacement at the staged descriptor
comparison. The account, assigned right, profile and fixture files were
removed. A separate unprivileged NTFS test observed that creating a
file with a copied descriptor could lose the DACL auto-inheritance flag
even with the same ACEs. Explicitly applying the DACL restored the flag.

The revised probe explicitly applies the protected SACL to the staged
file and compares owner, group, ACLs, ordered ACEs and security control
flags through the Windows descriptor APIs. Equivalent component offsets
can differ. A semantic difference stops replacement and identifies the
component. The destination is reopened for the same check after rename.
[Security descriptor representation](https://learn.microsoft.com/en-us/windows/win32/secauthz/absolute-and-self-relative-security-descriptors),
[security descriptor control flags](https://learn.microsoft.com/en-us/windows/win32/secauthz/security-descriptor-control).

On 2026-11-28 all 44 checks passed on NTFS with a temporary local audit
account. The replacement preserved the observed security descriptor and
protected audit ACE after reopening the destination. The test also
verified the new bytes and that the existing reader could still read
the original bytes. Cleanup removed the audit right, account, profile
and synthetic files.

The fixture uses
`FileRenameInfoEx` and keeps the scoped audit privilege inside the test
thread. Status 10 indicates the rename succeeded and a subsequent check
failed. The fixture does not attempt rollback or retry. Production
publication has its own conflict and metadata requirements. [Windows rename semantics](https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/ntifs/ns-ntifs-_file_rename_information).

The standalone NTFS snapshot probe reads an existing synthetic file named
`hbbridge-ntfs-snapshot.ini` in a stable, test-owned directory tree. It
rejects reparse ancestors observed during path validation. It opens the
file for read access with write and delete sharing disabled, accepts a
single unnamed stream from 1 byte to 1 MiB, and checks the exact EOF.
The file identity, attributes, change times and security descriptor are
checked again on the same handle before returning bytes. The SACL is read
under the private thread token. A refusal returns no bytes, and the probe
prints only status, size and the optional binary comparison result. This
test relies on a stable directory namespace during the read.
[Win32 file sharing](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-createfilew) ·
[Validation scripts](../scripts/README.md#credential-feasibility-probes).

The manual run with `SeSecurityPrivilege` assigned passed 19 snapshot checks
and 44 metadata and replacement checks. It read the protected audit ACE,
verified exact bytes at the 1 MiB boundary and confirmed preservation of
the security descriptor after replacement. The standalone inspection
reported the token's privilege unavailable before the dedicated fixtures
enabled the assigned right for their threads.

On the tested NTFS volume, an open guard that denies write sharing blocked
another process from opening the file for writing and allowed compatible readers.
If the guard permits delete sharing, another process can still replace the path.
If it denies delete sharing, the staged replacement also fails until the guard
is closed. A reader that denies delete sharing similarly prevents replacement;
the tested failure preserved both files. These observations do not establish a
complete conflict-free publication protocol or cover other filesystems.

The Linux candidate also has test-only pause points for a concurrent edit and
forced termination after staging. The edit is rejected during the last comparison;
the interrupted process leaves an orphan stage with the tested original mode and
the destination unchanged. This does not eliminate the remaining race after the
last comparison, nor prove crash durability.

A synthetic integration fixture prepares an authenticated replacement using a
private test key. On WSL it passes the prepared INI to the isolated publisher,
reloads the profile to decrypt the new password and rejects a retry with the
previous snapshot. On Windows the same entry continues to verify that the
generic publisher returns unsupported and preserves the original INI.

The Windows-only test entry `--ntfs-prepared-fixture` seeds a protected
synthetic INI and reads it through the standalone NTFS snapshot. It prepares
an authenticated update from those bytes and passes them to a separate
publisher for an existing file. The publisher holds an exclusive sidecar
handle across staging and rename and checks the expected bytes before the
rename. The test reloads the published profile, decrypts the replacement
with the original key, and exercises refusal with a stale snapshot and with
an occupied lock. Without the audit privilege, seeding and publication
refuse before creating the target, stage or lock. The fixture uses a stable,
test-owned directory. [Validation scripts](../scripts/README.md#credential-feasibility-probes).

On 2026-11-29 the preceding create-and-replace fixture passed all eight checks
(`NTFS_PREPARED_STATUS=0`). The ordinary-token run passed its five checks,
including refusal before creating the NTFS target (`NTFS_PREPARED_STATUS=9`).

On 2026-12-03 the existing-file fixture passed six checks with an ordinary
token (`NTFS_PREPARED_STATUS=9`) and ten in a manual elevated PowerShell run
(`NTFS_PREPARED_STATUS=0`). The elevated token had `SeSecurityPrivilege`
assigned and initially disabled. The run verified the published bytes and
decryption with the original key, refusal with an occupied lock or a stale
snapshot, and removal of the synthetic INI and lock with no stage left.
This evidence covers the synthetic publisher fixture.

A separate test entry, `--snapshot-ini`, checks eligibility for an existing
INI with an ordinary UTF-8 absolute path. It requires a drive letter mapped
directly to a local fixed volume, rejects namespace aliases and reparse
ancestors, and checks that the opened NTFS handle resolves to the supplied
path. The eligible file is read by the existing 1 MiB snapshot routine.
It verifies metadata and exact EOF. The probe prints only status, byte
count and optional equality with expected synthetic bytes. The directory
tree is controlled and stable for these tests. The probe is confined to
the Windows test build.
[Win32 path rules](https://learn.microsoft.com/en-us/windows/win32/fileio/naming-a-file) ·
[Resolved handle names](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-getfinalpathnamebyhandlew) ·
[Validation scripts](../scripts/README.md#credential-feasibility-probes).

On 2026-12-03 the elevated `--admission --require-audit` run passed
all 28 checks. It confirmed binary equality through an ordinary Unicode
INI path, exact length at 1 MiB, read refusal with write or delete access
already open, and reading an INI with a protected audit ACE. The evidence
covers the read-only test entry on a controlled NTFS directory tree.

The ordinary-path NTFS publication fixture uses the same path rules. Before
creating the lock, the publisher verifies the original file's resolved path,
streams, expected bytes and eligible security descriptor. This fixture
requires protected, non-null DACL and SACL values with supported access and
audit ACE types. The existing replacement routine holds the exclusive sibling
lock, compares the target and its security descriptor again before rename,
then reopens and verifies the published bytes and security descriptor. The
fixture checks that an occupied lock, a malformed lock, an existing stage,
stale input or an ineligible descriptor preserves the original bytes.
The tree remains controlled by the test. A non-cooperating rename can still
race with the final check.
[Sharing rules](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-createfilew) ·
[Validation scripts](../scripts/README.md#credential-feasibility-probes).

On 2026-12-05 the ordinary-path publication fixture passed 11 checks with
a standard token (`NTFS_INI_PUBLICATION_STATUS=9`) and 20 in a manual
elevated run (`NTFS_INI_PUBLICATION_STATUS=0`). The latter also passed all
ten legacy NTFS publication checks. The test reopened the new bytes,
decrypted with the original key and left both fixture directories empty.

A native terminal reader accepts an interactive terminal only, disables
echo while reading and restores the prior mode. The local update commands
and the standalone probes use this reader. It accepts
nonempty UTF-8 up to 4096 bytes, preserving edge spaces and tabs; it rejects NUL
and ASCII controls other than tab. Enter ends input; pending terminal input is
discarded before echo is restored. On Unix, backspace removes
one UTF-8 character and tested termination signals cancel input so Harbour can
perform normal terminal cleanup. Signal handling is process-wide and the reader
is intended only for a local, single-operation CLI before listeners or workers.
The local command aborts on cancellation and terminal-restoration errors.
Normal return and tested Ctrl+C/termination paths restore the mode; forced process
termination or terminal loss cannot guarantee restoration. Provider-owned native
buffers are wiped, but the returned Harbour string cannot be reliably erased.

The standalone Windows probe uses GTCGI. GTSTD clears the input mode during
initialization and leaves that mode after the process exits. The dedicated
Win32 console test checks the mode at the password prompt and after the
child exits. The original cooked read could keep waiting for Enter after
Ctrl+C. The reader now cancels synchronous I/O on its dedicated reading
thread and waits for the read to finish before restoring the console mode.
The Unix probe retains GTSTD for the pseudoterminal suite.
[Win32 cancellation](https://learn.microsoft.com/en-us/windows/win32/api/ioapiset/nf-ioapiset-cancelsynchronousio) ·
[Validation scripts](../scripts/README.md#credential-feasibility-probes).

The protected SQL test target also composes terminal input, authenticated edit
preparation and the isolated publisher against a disposable INI. Run it with
`pwsh ./scripts/test-credentials-sql.ps1 -TerminalUpdate`. Linux uses a
pseudoterminal to cover successful publication and reload, cancellation,
redirected input and a concurrent INI edit during the password prompt.
The test checks that the terminal mode is restored, no credential data
appears in the transcript and the key is preserved. Windows refuses the test
mode before prompting or writing. All four interactive cases passed on
Ubuntu WSL as root and as `nobody`. This fixture is confined to the test target.
[Validation scripts](../scripts/README.md#credential-feasibility-probes).

The initial local connection test accepts an existing protected MSSQL profile:

```text
hbbridge --credential-test --config=<file.ini-or-json> --profile=<profile-alias>
```

It reads the named configuration, resolves its protected credential through
the normal SQL path and executes the fixed, read-only `SELECT 1 AS ID`. It
does not start listeners or accept a password or SQL on the command line. The
result is `Credential connection test: PASS` with exit code 0, or a sanitized
`FAIL` with exit code 1. This is an initial connection test, not a credential
editor; it requires a configured protected MSSQL profile and an accessible key.
The regular SQL connection lifecycle releases its lease after the query. Driver
pooling, if configured, follows the SQL driver's process-wide policy until the
command exits.

On 2026-12-06 and 2026-12-12, the native Ubuntu WSL2 build passed the
read-only MSSQL acceptance as root and as an unprivileged Linux account,
respectively. Microsoft ODBC Driver 18 reached the Windows SQL Server
through mirrored loopback. The fixture used a disposable encrypted profile
derived from the existing test login, verified `--credential-test` and
in-process `RPCRDD.Query` with `SELECT 1 AS ID`, and removed the temporary
profile and both keys. [WSL networking](https://learn.microsoft.com/en-us/windows/wsl/networking).

On 2026-12-12 a disposable systemd unit on WSL2 also ran the fixture
under an unprivileged identity. The unit used `NoNewPrivileges` and
`ProtectSystem=strict`, with writes confined to the test directory
and the source INI mounted read-only. A product-created key had mode
`0600` and the unit account as owner. A different identity could not
read the key inside the private directory. The unit was collected and
the test files were removed. The procedure below covers verification
under the service identity chosen during installation.

### Local password update on Linux

```text
hbbridge --credential-update --config=/absolute/path/hbbridge.ini --profile=mssql/example
```

Use this command during offline maintenance. Stop hbBridge and coordinate
other INI editors and key changes for the duration of the update. Keep a backup
of the INI and a separate protected backup of the key. The command uses the
existing protected MSSQL profile and its file key. It accepts one explicit
absolute INI path and reads the new password from the local terminal with echo
disabled. It changes the existing password envelope, preserves the rest of
the INI and leaves the key and database password unchanged.

The initial scope is a supported local ext-family filesystem. The INI must be
a regular, single-link file owned by the executing identity with mode
`0600`. The directory and ancestors must pass the path checks. The command
requires visibility of the filesystem's extended attributes and rejects
files with unsupported metadata. It tests attribute visibility with an
unnamed temporary inode in the same directory and reads the INI through the
bounded snapshot. Files on tmpfs, Windows-mounted or network filesystems
are outside the supported scope.
[Linux extended attributes](https://man7.org/linux/man-pages/man7/xattr.7.html) ·
[Unnamed temporary files](https://man7.org/linux/man-pages/man2/open.2.html).

The command reports `PASS` with exit code 0 after replacement and directory
synchronization. Exit code 1 reports a refusal, including a changed
configuration or unavailable metadata access. `PUBLISHED; durability unconfirmed`
with exit code 2 means the rename completed and directory synchronization
failed. Inspect the current INI and treat directory synchronization as a
separate recovery step. Avoid rerunning the update for this outcome. Reopen
the saved profile with `--credential-test` to verify the SQL login.

Keep the persistent `<file>.hbbridge.lock` in place during maintenance.
The publisher checks that the locked file still matches that path after
acquiring the lock and before renaming. The final checks detect changes
already visible to the publisher. Other writers must respect the
maintenance window, including the interval before the rename. The synthetic
product test is available through `test-credentials-sql.ps1 -ProductUpdate`.
[Directory synchronization](https://man7.org/linux/man-pages/man2/fsync.2.html) ·
[Cooperative file locking](https://man7.org/linux/man-pages/man2/flock.2.html) ·
[Validation scripts](../scripts/README.md#credential-feasibility-probes).

### Local password update on Windows

```powershell
.\hbbridge.exe --credential-update '--config=C:\hbbridge\hbbridge.ini' '--profile=mssql/example'
```

Use an offline maintenance window, a directory tree controlled by the
operator and the same backup procedure as on Linux. The command requires
the existing INI to be on a directly mapped local NTFS drive and accepts
up to 1 MiB. It checks the path and the file's security descriptor before
prompting. The supported INI has one link, one unnamed data stream and
protected DACL and SACL with supported explicit access and audit ACEs.
The replacement must reproduce the observed owner, group and ACLs. The
operator's token must be assigned `SeSecurityPrivilege`, which the
operation enables only on a private thread token.

Close INI readers that deny delete sharing before publishing. A PowerShell
loop that returns early from `[IO.File]::ReadLines()` can leave the file open.
Use `[IO.File]::ReadAllLines()` to load the lines before looking up values.
When Windows refuses publication during initial enrollment, a generic failure
can include the native stage and error code. A `replace.FileRenameInfoEx`
failure with code 32 indicates a sharing violation during replacement.

Keep `<file>.hbbridge.lock` in place. The publisher rechecks the target
and lock before replacing the INI. All writers must honor the maintenance
window through the rename. The command reports `PASS` with exit code 0
after verifying the replacement. Exit code 1 covers refusal, including
`CONFIG CHANGED` and `METADATA ACCESS UNAVAILABLE`.
`PUBLISHED; verification incomplete` with exit code 2 means the rename
completed and a subsequent check failed. Inspect the saved INI before
another update. Use `--credential-test` to check the saved SQL login.
[Windows security information](https://learn.microsoft.com/en-us/windows/win32/secauthz/security-information) ·
[Validation scripts](../scripts/README.md#credential-feasibility-probes).

On 2026-12-06, an elevated Windows run of the product passed all six
synthetic cases. It verified authenticated reload after the update,
rejection of invalid arguments and an ineligible INI, refusal of redirected
input, cancellation and detection of a concurrent edit. The private console
cases verified echo suppression, mode restoration and sanitized output.

Remaining local operations can use the same credential and configuration
services as the host to import a key, add or delete a credential and
optionally replace the encryption master key. A credential update records a
password already provisioned by the administrator; it does not change the SQL
password at the database or update ODBC/DBAccess settings. Ask for passwords
interactively without echo; avoid command-line password arguments and
recording secrets in logs. Writes must be atomic, preserve
unrelated INI settings and detect conflicting edits. Tests should report a
sanitized outcome. A later graphical tool can use the same core and resemble
the DBMonitor workflow without depending on DBAccess storage or decrypting
its passwords. Authentication, authorization and audit of remote management
belong to a later stage; the first editor is local.

Back up ciphertext and keys under separate access controls. A compromised
process with access to the key can decrypt its credentials. Encryption at rest,
file permissions and ODBC TLS solve different parts of the problem.

The version 1 envelope and its 32-byte key are designed to be portable across
Windows and Linux. The envelope is authenticated against the SQL profile,
credential identifier, key identifier and SQL username; changing any of them
requires resealing with the original key and context. Key paths and operating
system identities are not part of that context. Migration must separately
protect the key, provision destination permissions and adjust local ODBC
settings. An external synthetic-fixture test passed in both directions between
Windows with managed Harbour r2609292008 and Ubuntu WSL with global Harbour
r2610242111. It verifies the provider format and context binding, not an INI
migration utility or a live SQL connection.

For a manual migration, transfer the encrypted INI and its matching key
through separately protected channels. Provision access for the destination
service identity, update the local key path and SQL connection settings,
and preserve the fields that bind the envelope to its context. Run
`--credential-test` against the migrated profile before switching the
service. Retain the original configuration and key until acceptance. To
revert the switch, restore that pair and verify the saved profile again.

### Recovery after interrupted key creation

These steps apply to the local file-key provider. A staged
`key-name.tmp.*` file contains key material.
Do not display its contents, move it to an unprotected directory or remove it
while another process may still be creating the key.

1. Stop or otherwise coordinate all key-creation processes for that destination.
   Inspect the exact destination and staging paths in the trusted directory.
2. If the destination exists, preserve it. `KEY_CLEANUP_FAILED` can occur after
   publication on Unix. A creation retry must not replace that destination.
3. If the destination is absent and the key was previously in use, restore the
   matching key from a protected backup. Creating a different key cannot recover
   ciphertext encrypted with the missing key. Do not promote a staged file based
   only on its name or size.
4. Only after establishing that a staging file is no longer in use and is not
   needed for recovery, remove that specific file with authorized filesystem
   tools. If this was a confirmed first creation with no dependent ciphertext,
   creation can then be retried; otherwise preserve the original key.
5. Verify the key permissions and use `--credential-test` to test
   the configured connection. The protocol does not yet guarantee directory
   metadata durability after power loss; validate the actual filesystem.

### Acceptance under the deployed service identity

Select the INI and key locations during installation. Validate them with a
disposable profile in the chosen directory tree. For the Windows editor, use
the direct local NTFS path to the INI. If the configured path passes through a
symbolic link or junction, supply the physical path explicitly for the
offline update. For the Linux editor, use a directory on a supported local
ext-family filesystem. A private directory under `/var/lib/hbbridge` is one
option for a persistent installation. In WSL, check the mount with
`findmnt -T <directory>` because mount points under `/mnt` and temporary
directories can use different filesystems.

1. Record the hbBridge revision, service account, service manager and
   filesystem for the INI and key. Prepare a disposable protected profile
   on the target volume, with a login authorized for a read-only query.
   Resolve its DSN or structured ODBC settings under the service account.
2. Confirm that the service account can access the fixture INI and key
   in the deployed service context. On Windows, check the key's protected
   DACL and the explicit access entries for the permitted identities.
   On Linux, use mode `0600` for the key and confirm that the intended
   account owns it. Verify that an unrelated, unprivileged account is
   denied access to the private files.
3. Run `--credential-test` for the protected profile under the actual
   service identity, using its driver configuration and filesystem
   restrictions. Record exit code 0 and `PASS` for the read-only query.
   Keep the test output limited to the outcome and environment metadata.
4. If the installation uses the local editor, separately exercise the
   documented offline update using the authorized maintenance identity
   and the disposable INI on the same volume. Recheck permissions and
   run the connection test again under the service identity. Apply
   the platform's update and recovery procedure for any error.

The [credentials acceptance record](acceptance.md) tracks the environments
validated so far.

## Current MSSQL acceptance path

Install an ODBC driver for the server architecture and configure a DSN, or
the structured `ODBCDriver`/`Server`/`Database` fields. The supplied
[INI](../config/examples/mssql.ini) and [JSON](../config/examples/mssql.json)
examples use `Authentication=integrated`, with no username/password fields.
Windows uses the hbBridge process identity; Linux needs Kerberos service
credentials. See [Microsoft's integrated-authentication guide](https://learn.microsoft.com/en-us/sql/connect/odbc/linux-mac/using-integrated-authentication?view=sql-server-ver17).

For the local SQL-login route, edit `C:/tmp/hbBridge.ini` outside Git. Fill
`Username` and `Password` in the prepared `[SQL/MSSQL/pData]` template, using
the existing SQL login. Keep its lines commented until all required values
are ready, then uncomment the whole section. `DSN=pData` selects the ODBC
data source; `Database=pData` explicitly selects its database. These names
are installation examples, not product defaults. The
[configuration guide](configuration.md#mssql-profiles) lists DSN-less settings,
JSON keys, punctuation handling, encryption and validation rules.

This file stores the filled SQL password in plaintext. Restrict access to
the hbBridge process identity and authorized administrators, including its
backups. Supply only the private file path and alias to launchers; keep
credentials out of command arguments, logs and AppServer settings. Existing
`ConnectionString` profiles remain supported as an exclusive alternative.

Rebuild the product for structured fields and validate without connecting:

```powershell
./scripts/build-hbbridge.ps1
./out/hbbridge.exe --config-info "-config=C:/tmp/hbBridge.ini"
```

After the private profile is filled and enabled, run native acceptance:

```powershell
./scripts/test-hbbridge-mssql.ps1 -Config C:/tmp/hbBridge.ini -Profile MSSQL/pData
```

It uses the shared query core without listeners and begins with a constant
connection probe and actual SQL Server identification. Its read-only fixtures
check native values/types, pages, sanitized failures, cleanup and isolation;
the measured volume is 1000 rows. Prerequisite failures exit `2` and do not
count as successful MSSQL acceptance. It does not execute the Protheus tests.

Start the product separately for those tests:

```powershell
./examples/sql/run.ps1 -Config C:/tmp/hbBridge.ini -Profile MSSQL/pData
```

Run `U_HBBridgeQueryTest("MSSQL/pData", "127.0.0.1", 1512, 30000)` in Protheus
with the current TLPP classes. The convenience entries
`U_HBBridgeQueryTestMSSQL()` and `U_HBBridgeQueryTestSQLite()` supply the local
example aliases; they do not change the generic client's defaults.
A server-profile change alone needs no further TLPP build. The test uses constant SELECTs and
checks SQL values, error recovery and pagination without writing Protheus
tables. Current SQL operations are direct ODBC/SQLRDD access, independent of
DBAccess's connection management, business rules and locking. Keep production
writes out of this acceptance step.

On 2026-10-08, the filled private SQL-authentication profile passed **92 native
checks, zero failures and no skips** against SQL Server `16.0.1200.5`, database
`pData`, ODBC Driver `18.6.2.1`, Windows x64 and Harbour `UTF8EX`. Separate
manual AppServer runs passed all **29 Protheus TCP checks for MSSQL** and
repeated all **29 SQLite checks**, threads 660 and 3192 respectively. Later the same day,
manual AppServer runs passed **13 HTTP checks each** through
`U_HBBridgeHTTPTestMSSQL()` and `U_HBBridgeHTTPTestSQLite()`, threads 25976 and
9916. These separate manual AppServer runs accept the exercised TCP/HTTP
routes. See [acceptance](acceptance.md) for later credential evidence and
the remaining integration cases.
