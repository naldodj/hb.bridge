# Addon publication and native execution

[Português](addon-publication.pt-BR.md) · [Example bundle](addon-bundle.md) · [Roadmap](../TODO.md)

## Publish an installed HRB

Install trusted HRBs under `AddonRoot`. Restart hbBridge to apply catalog
changes. Addons run with the privileges of the server process.

Build the example bundle with `pwsh ./scripts/build-hbbridge-addons.ps1`.
The following section publishes its controlled turnover action:

```ini
[Addon/turnover]
Enabled=true
Version=1
Module=examples/hbbridgeaddons.hrb
Contract=bundle-action-v1
Action=turnover
```

`AddonRoot` is relative to the configuration file. `Module` is a relative
`.hrb` path under that root. Use a direct path without symbolic links or
junctions. Each logical name starts with an ASCII lowercase letter and has
up to 64 lowercase ASCII letters, digits, underscores or hyphens. `Version`
is a positive integer and defaults to 1. `Enabled` defaults to `true`.

| Contract | Parameters passed to the HRB |
| --- | --- |
| `direct-v1` (default) | The request's `params` value. |
| `bundle-action-v1` | An object containing the server-configured action and the request's `params`. |

Set `Action` only for the bundle contract. The action is case-sensitive, starts
with an ASCII letter and contains up to 64 ASCII letters, digits, underscores
or hyphens. The HRB defines the actions it supports. JSON configuration uses
`addonModuleMode` and the `addonCatalog` object keyed by logical name. Its
entry fields are `module`, `version`, `enabled`, `contract` and `action`.

## Store the catalog in a dedicated INI

Set `AddonCatalogFile` in the main INI and move the `[Addon/name]`
sections to the referenced INI. JSON uses the string `addonCatalogFile`.

```ini
[General]
AddonCatalogFile=hbbridge-addon.ini
```

Relative catalog paths start at the main configuration's directory.
The dedicated INI accepts `[Addon/name]`. The optional `[General]` keys are
`AddonRoot`, `AddonAllowedDirectories`, `AddonModuleMode`, `AddonCacheMaxBytes`
and `AddonCacheTTLms`. A relative `AddonRoot` starts at the directory of the
file that defines it. Each `Module` stays relative to that root.
See the [example catalog](../config/examples/hbbridge-addon.ini).

A missing or invalid file fails startup validation. Defining inline
entries together with an external catalog is an error. Each addon
setting may be defined in one of the files. CLI overrides still apply
to the effective settings. The catalog is read at startup.

## Restrict published addon directories

Set `AddonAllowedDirectories` to an optional comma-separated list under
`[General]` in the main INI or the dedicated addon INI. JSON uses an array
named `addonAllowedDirectories`.

```ini
[General]
AddonModuleMode=auto
AddonAllowedDirectories=examples,published/reports
```

Each directory is relative to `AddonRoot` and covers its subtree.
Use the portable path component rules for module paths. Separators are
normalized to `/`. Matching is case-sensitive and uses complete directory
components. For example, `examples` admits `examples/demo.hrb` and
`examples/reports/demo.hrb`. An empty list allows the whole configured root.

Startup validation rejects a catalog entry outside the list, including a
disabled entry. A nonempty list uses `auto` or `catalog` mode, with name
selection for execution even when the catalog is empty. `--config-info`
reports `addonAllowedDirectoryCount`. An addon has to be published in the
catalog and pass verified artifact opening for its named execution.

The administrator controls the addon configuration, storage directories,
and the installation of the HRBs. Published code executes with the server
process privileges. Each active HRB handle uses local symbol binding.
Harbour may reuse initialized STATIC values after a module unloads.
[Contract fixture](../tests/contract/hbbridge.services.test.hb)

## Discover and execute

`ADDON.List` returns enabled entries with `name`, `version`, `contract` and
`available`. Availability means the server has fresh cached bytes or found a
readable, eligible file.
Actual loading and execution are checked when called. Discovery omits paths
and configured actions, and runs no addon. Both services use the
`addon.execute` channel permission. Application menus can use the returned
names and versions alongside their own user permissions.

Send `name`, `params` and, optionally, an explicit addon `version` to
`ADDON.Execute`. For HTTP, the inner object goes in the request body of
`POST /api/v1/services/ADDON.Execute` with the configured service token.

```json
{"service":"ADDON.Execute","params":{"name":"turnover","version":1,"params":{"profile":"sqlite_demo","sql":"<trusted fixture SELECT>","bindings":{}}}}
```

An unknown or disabled entry returns `ADDON_NOT_PUBLISHED`. A version mismatch
returns `ADDON_VERSION`. A missing or ineligible artifact returns
`ADDON_UNAVAILABLE`. See the [turnover fixture](turnover-addon.md) for SQL
and parameter details.

## Describe the addon contract

A published entry can declare public metadata and execution requirements.
The same fields work in an inline catalog and the dedicated addon INI.

| INI key | JSON key | Rule |
| --- | --- | --- |
| `Description` | `description` | Optional single line of UTF-8, up to 256 bytes. |
| `ParamsType` | `paramsType` | Caller input type, `any` by default. Use `U` for null, `C` for string, `L` for boolean, `N` for number, `A` for array or `H` for object. |
| `Dependencies` | `dependencies` | Required version 1 service names. Use comma-separated names in INI and an array of strings in JSON. |
| `Permission` | `permission` | An existing channel permission, in addition to the `addon.execute` gate. The default is `addon.execute`. |

Accepted permissions are `addon.execute`, `service.call`, `core.call`,
`capabilities.read` and `admin.read`. The caller must already have the
configured permission.

For example, the supplied catalog describes the SQL benchmark with
`ParamsType=H`, `Dependencies=RPCRDD.Query` and `Permission=service.call`.
[Example catalog](../config/examples/hbbridge-addon.ini)

`ADDON.List` includes a `metadata` object for annotated entries. It
reports `paramsType`, `resultType` (always `H`), `dependencies`,
`permission`, and `description` if declared. The list filters entries
by the caller's permissions. `available` also requires that each
dependency is registered at version 1 and permitted on that channel.
A registered SQL service can still report connection or query errors
when called. Use `ADDON.List` through the existing NETIO `HBBridge.Call`,
Protheus TCP or HTTP service invocation.

`ADDON.Execute` checks the additional permission before loading the HRB
and returns `FORBIDDEN` on denial. It returns `INVALID_PARAMS` when the
input type differs from the declaration and `ADDON_DEPENDENCY` when a
dependency is missing or unauthorized. HTTP maps these codes to 403, 400
and 503, respectively. Each requirement uses the original caller's
permissions. The type check applies to the caller's `params`, before the
bundle contract wraps them with the configured action.

Entries with an enforced type, dependencies or an additional permission
require `auto` or `catalog` mode. A configured `legacy` mode is invalid
with those requirements. Descriptive metadata and default requirements
are compatible with `legacy`.

## Migrate existing callers

| `AddonModuleMode` in `[General]` | Legacy calls using `module` |
| --- | --- |
| `auto` (default) | Allowed with an empty catalog and directory list. Disabled entries also count. |
| `catalog` | Rejected with `ADDON_MODULE_DISABLED`. |
| `legacy` | Allowed alongside named calls during migration. |

Publish the names, update clients to send `name` and `params`, and choose
`catalog` once all clients use the registry. Eligible legacy calls retain
their existing contract for `.hb`, `.prg` and `.hrb` modules.

## Cache published HRB bytes

`AddonCacheMaxBytes` in `[General]` defaults to `0`. A positive integer
enables an in-memory budget for published HRB bytes, up to the runtime
`stringBytesMax` limit. `AddonCacheTTLms` defaults to `1000` and accepts
integers from `1` through `2147483647`. JSON uses `addonCacheMaxBytes` and
`addonCacheTTLms`. The command-line overrides are `-addoncachemaxbytes` and
`-addoncachettlms`.

The server shares the bytes across TCP and HTTP calls and across logical
names that point to the same artifact. Each call loads and unloads its own
HRB handle. Legacy calls using `module` continue to read their artifact
per call. `ADDON.List` can use a fresh entry and leaves cache population to
`ADDON.Execute`.

The budget covers retained artifact bytes. Cache metadata, reads in progress
and per-call handles use additional memory. Artifacts that exceed the
available budget run without being retained. Cache misses serialize the
artifact read, while HRB loading and execution run outside the cache lock.

## Replace or roll back a published HRB

1. Build and verify the complete HRB before publishing. Keep a copy of the
   previous artifact and stage the new file on the same filesystem.
2. Replace the published file at its current path in one filesystem operation.
   A Windows read can briefly prevent replacement. Retry once the read ends.
3. Verify a call by published name against the expected result of the new HRB.
   To roll back, publish the previous artifact the same way and verify it again.

With the cache disabled, a call opening the file after a successful
replacement reads the new bytes. With the cache enabled, each entry's TTL
runs from the end of its verified read. A read already underway at the time
of replacement can still populate the cache with the previous bytes until
that entry expires. The first execution after expiry reads the published
file again. If the file is missing or the read or VM load fails, the call
returns `ADDON_UNAVAILABLE`. VM load failures evict only the rejected
snapshot, so a later call can read a repaired file.

An executing call owns its original handle until completion and unload.
The catalog name, path, public `version` and permissions come from the
server's startup configuration. To change them, stop and restart the server
with the updated configuration. Use a replacement at the same path for a
revision that preserves the published contract.

Trusted addons run in the server process. Graceful shutdown waits for the
executing code to return to its worker. A separate process is warranted
when an addon needs crash containment, a different privilege boundary or a
hard deadline enforced independently of the Harbour VM.

The pinned Harbour runtime can reuse a module's `STATIC` frame across
loads and skip its `EXIT` procedure on a later unload. Use local state and
`BEGIN SEQUENCE`/`ALWAYS` inside the addon for resources owned by each call.

## Upstream NETIO module entry point

The pinned NETIO utility loads one RPC module at startup with
`-rpc=<file>`. Its `HBNETIOSRV_RPCMAIN` filter receives a host-resolved
symbol followed by native NETIO arguments. The hbBridge addon contract
calls `Main` with JSON and native context for each execution. See the
[compatibility probe](validation/netio-rpc-modules.md) for the lifecycle
and supported module formats.

## Review of the native addon idea

**Target scope:** if native addons are adopted, they must support Windows and
Linux under the same logical publication and invocation contracts. The host may
use platform-specific loading and build mechanisms behind that contract. A
Windows-only prototype would be an intermediate experiment, not completion of
the native-addon feature. This does not change the current HRB execution model.

Compiling Harbour functions through `-gc3` to C can be worth benchmarking for
CPU-heavy work. It still uses Harbour VM/runtime operations; it is not a promise
that every expression becomes independent native arithmetic. In the pinned
[Harbour C generator](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/src/compiler/gencc.c),
codeblocks can still contain pcode. An HRB compiled with `-gh` remains an HRB;
the host's `-gc3` does not make the HRB's functions native. SQL, encoding,
loading and transport costs must be measured separately.

The reviewed DLL idea is plausible as a proof of concept, but its assumptions
do not establish a portable implementation:

- The pinned [`hbmaindllp` bridge](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/src/vm/maindllp/dllpcode.c)
  is Windows-specific; this observation concerns that bridge, not a platform
  restriction on hbBridge. The pinned Harbour [`hb_LibLoad` implementation](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/src/vm/dynlibhb.c)
  also has a `dlopen` path where supported. That path alone does not prove that
  a native addon shares the intended VM safely. Linux needs a tested linkage and
  symbol-export strategy; macOS is a separate future evaluation.
- The project and proposed sample have different entry contracts: the current
  HRB receives JSON and native context, whereas the proposed example receives a
  hash. An adapter must preserve error, ownership and permission semantics.
- An HRB `STATIC` pointer is not a reliable process-wide singleton across the
  current unload/reload lifecycle. Concurrent first loads, global symbol
  collisions, ABI compatibility, retained classes and active calls must be
  handled explicitly before any library is cached or unloaded.
- The proposal's `-ldflags=` examples are not the `hbmk2` command-line/project
  option in the pinned tool: its option is `-ldflag=`. The flag meaning and
  availability still have to be verified separately for each linker and OS.
  `-static` also does not by itself prove a fully static system executable.
- Native libraries execute within the server process and are trusted code;
  exporting VM symbols does not provide isolation. Whether `hb_DynCall`, direct
  Harbour symbols or an explicit versioned C ABI is suitable depends on the
  actual interface; no blanket prohibition or safety guarantee is assumed.

The [WIP 006 benchmark](validation/hrb-loader-benchmark.md) measures the
current loader and compares per-call reads with preloaded bytes, using the
same HRB and one handle per invocation.

Before changing the loader, measure equivalent results and JSON contracts for
the current HRB, a candidate that caches HRB **bytes** while loading a separate
handle per call, and a native prototype. Measure cold/warm load time, execution,
SQL, serialization, memory and concurrent behavior separately. Verify version
replacement, failure recovery, shutdown, ownership and platform compatibility.
The existing [benchmark evolution](benchmark-evolution.md) already tracks native
C/Zig comparisons. A native addon should be adopted only if measurements and
its lifecycle justify the additional complexity.

The platform feasibility test should build and run the same small addon on
Windows (`.dll`) and Linux (`.so`, including WSL as an initial Linux environment),
using the same public addon identity, input and result. Evaluate Windows VM
bridging and, on Linux, a shared Harbour runtime or host-exported VM symbols;
the choice is not yet made. Verify that each process uses the intended compatible
VM, without a second incompatible runtime, and test concurrent calls, error
handling, load lifetime and version changes on both systems. Neither a successful
build nor the presence of `dlopen` alone establishes these guarantees.
