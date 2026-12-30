# Native C ABI v1

[Português](native-abi.pt-BR.md) · [Architecture](architecture.md) · [Header](../includes/hbbridge.native.abi.h)

## Toolchain and implementation language

The pinned Zig toolchain builds the static `hbbridge_zig` library through
`zig build`. The managed Windows profile also uses Zig to compile and link
the Harbour-generated C and the C adapters. On Linux, `hbmk2` can use the
managed GCC profile while Zig still builds the Zig library. See
[build dependencies](dependencies.md#linux-compiler-selection).

Zig implements the binary64 codec and the native Health response in the
static library. The Harbour C adapters call them through the target
platform's C calling convention. A C or C++ caller with the matching target
uses the same header and ABI. The version applies to these native symbols. The service
contract and `HBBRIDGE/1` framing have their own versions. [Zig C interop](https://ziglang.org/documentation/0.16.0/#Exporting-a-C-Library).

## Static linkage and native modules

The managed build installs `zig-out/lib/hbbridge_zig.a` on Windows and
`zig-out/lib/libhbbridge_zig.a` on Linux. The Windows archive contains COFF
objects. Both paths use the `.a` suffix accepted by `hbmk2` for explicit
archive inputs. The names keep the Windows and Linux outputs distinct.
`hbbridge.hbm` links the exact archive path. Standalone launchers use the
same installed name under their chosen Zig prefix. [Zig build](../build.zig) · [Link inputs](../hbbridge.hbm).

The archive is used at link time. The executable can still depend on
platform libraries, including the ODBC driver manager. A dynamic native
module needs a concrete independent update requirement and a versioned
interface with explicit ownership and a coordinated load and unload
lifecycle. Any integration with Harbour must use the host's compatible VM
and be validated on Windows and Linux. A separate process is suitable when
there is a specific isolation requirement. [Native addon notes](addon-publication.md#review-of-the-native-addon-idea).

## Interface and result ownership

The header declares `HBBRIDGE_NATIVE_ABI_VERSION` and the versioned symbols.
Incompatible changes require a new version and symbols.
`HBBridgeNativeStatus` is a signed 32-bit integer. Buffer lengths and
capacities are `size_t` in C and `usize` in Zig. The numeric codec uses C
`double` on the supported IEEE 754 binary64 targets.

| Function | Result on success |
| --- | --- |
| `HBBridgeNumberFormatV1` | Writes ASCII scientific notation with the shortest round-trip significand and returns the byte count through `written`. The buffer may fit the result exactly. The function writes no NUL terminator. `HBBRIDGE_NATIVE_NUMBER_BUFFER_V1` provides capacity for any accepted value. |
| `HBBridgeNumberParseV1` | Consumes the supplied byte range and writes a finite binary64 value, preserving signed zero. The caller supplies the numeric token. The JSON adapter checks the JSON number grammar before calling it. |

For the numeric codec, the caller owns the input and output storage and
provides valid readable or writable ranges for the stated lengths.
Byte buffers require byte alignment.
Output `size_t *` and `double *` require their native alignment. `written`
and the destination buffer occupy distinct storage, and `value` is separate
from the input range. Input is borrowed for the duration of the call. Outputs
remain valid for the lifetime of their caller-owned storage and can be reused
once the function returns. The codec retains no pointers and transfers no
allocation, so the ABI requires no release call.

## Health byte buffers

`HBBridgeZigDispatchV1` accepts an input pointer and byte length. A null input
represents an empty range when the length is zero. A nonempty range requires a
valid readable pointer. The caller supplies separate, aligned storage for the
result pointer and `size_t` length. Invalid arguments preserve both outputs.

Health returns its JSON as an immutable borrowed byte range with a process
lifetime in the statically linked build. The length covers just the payload
bytes. The caller may read the range after the call and across concurrent
calls. Zig borrows input only during the call. The result needs no release.

The `ZigEngineDispatch` adapter borrows the Harbour string bytes during the
native call. It checks the result length against the smaller of
`HB_SIZE_MAX - 1` and `HB_VMLONG_MAX` before copying exactly that many bytes
into a Harbour-managed string. A non-null zero-length result returns an empty
string. A native failure, null result
pointer or length outside the VM range returns the Health error response.
The adapter runs on the invoking Harbour thread. [Harbour adapter](../src/c/hbbridge.zig.c) ·
[Zig runtime](../src/zig/runtime/hbbridge.runtime.zig).

## Status and threading

| Code | Meaning |
| --- | --- |
| `HBBRIDGE_NATIVE_OK` (0) | Results written. |
| `HBBRIDGE_NATIVE_INVALID_ARGUMENT` (1) | A required pointer is null, a null Health input has a positive length, or the parse length is zero. |
| `HBBRIDGE_NATIVE_BUFFER_TOO_SMALL` (2) | The format capacity is smaller than the rendered result. |
| `HBBRIDGE_NATIVE_INVALID_VALUE` (3) | Formatting received a nonfinite value, or parsing failed, overflowed or rounded a nonzero input to zero. |

Every failure preserves the caller's buffer and result storage. Calls are
reentrant with independent output storage. A caller may share a stable
read-only input across threads. The codec uses no Harbour APIs. VM entry,
conversion and result publication belong to the C adapter on the invoking
Harbour thread. [JSON adapter](../src/c/hbbridge.json.c) · [Codec](../src/zig/runtime/hbbridge.number.zig).

The conformance checks in `scripts/test-hbbridge.ps1` call the statically
linked ABI from C and exercise it from Harbour workers. The same suite covers
the shared JSON codec and the transport contracts. An isolated Health adapter
fixture exercises binary input, large results and the VM size limit. [C fixture](../tests/unit/hbbridge.json.fixture.c) · [Health adapter fixture](../tests/unit/hbbridge.health.adapter.test.hb) · [Native suite](../scripts/test-hbbridge.ps1).

## VM entry and native workers

The supported VM entry point is a Harbour-managed thread with an active
VM stack. This includes the program thread and workers started with
`hb_threadStart()`. A C adapter reads arguments and constructs Harbour
values on its invoking thread. A raw worker started with `hb_threadCreate()`
runs a native callback with the platform thread calling convention. Its job
contains only native data and uses a reentrant C/Zig entry point.
[Pinned Harbour thread implementation](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/src/vm/thread.c).

1. Before launch, copy any VM-backed input into native-owned memory with its
   exact byte length. Each job owns its mutable input and output storage.
   Shared read-only ranges require a lifetime that covers all concurrent
   readers.
2. While waiting for a raw worker, release the invoking thread's VM
   participation with `hb_vmUnlock()` and restore it with `hb_vmLock()`.
   Between the pair, operate on native data and thread handles only. The VM
   lock coordinates the runtime and garbage collector. Protect mutable
   native resources with their own synchronization.
3. A successful `hb_threadJoin()` establishes worker completion before
   reading its output. Reacquire the VM before publishing a Harbour value,
   then release native storage through the owning allocator. If thread
   creation fails, the caller releases the unstarted job. If join fails,
   keep resources owned by a potentially active worker valid until it exits.
   [Pinned Harbour VM implementation](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/src/vm/hvm.c).

The raw join waits for completion. A native operation that can block on I/O
needs a shutdown path appropriate to that operation.

The conformance fixture launches a raw worker from each of two Harbour-managed
callers. Each worker inspects a private binary copy and calls the Health ABI.
An atomic reference keeps the job alive on each side, including after a
failed join.
The callers collect the native results after joining and verify that the
original Harbour strings retain their bytes. Raw worker callbacks into the
VM require a separate entry and shutdown contract. [Worker fixture](../tests/unit/hbbridge.json.fixture.c) ·
[Harbour test](../tests/unit/hbbridge.json.test.hb).
