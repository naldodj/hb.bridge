# Compatibility of upstream NETIO RPC modules

[Português](netio-rpc-modules.pt-BR.md) · [Package 009](package-009.md)

## Entry and lifecycle

The pinned Harbour utility recognizes `.hb`, `.prg` and `.hrb` in
`-rpc=<file>`. It compiles source in memory, defines
`__HBSCRIPT__HBNETIOSRV` during that compilation and loads the HRB with
`HB_HRB_BIND_FORCELOCAL`. It resolves `HBNETIOSRV_RPCMAIN` from the
loaded module and keeps the handle for the server lifetime.
[Upstream utility](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/contrib/hbnetio/utils/hbnetio/hbnetio.prg#L160-L225)

The NETIO server resolves the RPC name in the host before invoking the
filter. The probe links a single public echo selector into the upstream
utility. Its module accepts that selector and returns a typed echo with
initialization and call counters. This exercises the actual CLI loading
path with an explicit test symbol. [Upstream server](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/contrib/hbnetio/netiosrv.c#L1457)

The hbBridge addon executor also uses runtime compilation and force-local
loading. Its `ADDON.Execute` entry is `Main(JSON, context)`, with a handle
owned by the call. Upstream NETIO RPC passes native values and uses a
process-lifetime module filter. [Addon executor](../../src/hb/addons/hbbridge.addon.hb)

## Validation

Windows x64 with Zig and Linux x64 under WSL2 with GCC passed all three
modes, zero failures, using Harbour `r2609292008`.

| Module | Windows | WSL2 | Source compilation marker |
| --- | --- | --- | ---: |
| `.hb` | Pass | Pass | 1 |
| `.prg` | Pass | Pass | 1 |
| `.hrb` | Pass | Pass | 0 |

Every trial returned `calls=2`, `init=1`, `main=0` and `shutdown=1`.
The two source formats ran with the runtime compiler's definition.
The prebuilt HRB retained its build-time definition state.

Each trial creates private loopback data and management listeners and
uses generated test tokens. The client sends two requests on the same
connection and validates a hash containing a date, a logical value and a
string with an embedded NUL. It then asks the upstream management
endpoint to stop. The runner also checks the server exit and stop log.

## Reproduce

After bootstrapping the managed toolchain, run the
[probe script](../../scripts/test-harbour-netio-rpc-modules.ps1).

```powershell
pwsh ./scripts/test-harbour-netio-rpc-modules.ps1
```

For the WSL2 reference run, select the GCC Harbour profile.

```bash
export HBBRIDGE_HARBOUR_COMPILER=gcc
pwsh -NoProfile ./scripts/test-harbour-netio-rpc-modules.ps1
```
