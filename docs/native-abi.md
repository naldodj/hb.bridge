# Native C ABI v1

[Português](native-abi.pt-BR.md) · [Architecture](architecture.md) · [Header](../includes/hbbridge.native.abi.h)

## Toolchain and implementation language

The pinned Zig toolchain builds the static `hbbridge_zig` library through
`zig build`. The managed Windows profile also uses Zig to compile and link
the Harbour-generated C and the C adapters. On Linux, `hbmk2` can use the
managed GCC profile while Zig still builds the Zig library. See
[build dependencies](dependencies.md#linux-compiler-selection).

Zig implements the binary64 codec in the static library. The Harbour C
adapter converts VM values and calls the codec through the target platform's
C calling convention. A C or C++ caller with the matching target uses the
same header and ABI. The version applies to these native symbols. The service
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

The header declares `HBBRIDGE_NATIVE_ABI_VERSION` and the versioned symbols
`HBBridgeNumberFormatV1` and `HBBridgeNumberParseV1`. Incompatible changes
require a new version and symbols. `HBBridgeNativeStatus` is a signed 32-bit
integer. Buffer lengths and capacities are `size_t` in C and `usize` in Zig.
The value type is C `double` on the supported IEEE 754 binary64 targets.

| Function | Result on success |
| --- | --- |
| `HBBridgeNumberFormatV1` | Writes ASCII scientific notation with the shortest round-trip significand and returns the byte count through `written`. The buffer may fit the result exactly. The function writes no NUL terminator. `HBBRIDGE_NATIVE_NUMBER_BUFFER_V1` provides capacity for any accepted value. |
| `HBBridgeNumberParseV1` | Consumes the supplied byte range and writes a finite binary64 value, preserving signed zero. The caller supplies the numeric token. The JSON adapter checks the JSON number grammar before calling it. |

The caller owns the input and output storage. It provides valid readable or
writable ranges for the stated lengths. Byte buffers require byte alignment.
Output `size_t *` and `double *` require their native alignment. `written`
and the destination buffer occupy distinct storage, and `value` is separate
from the input range. Input is borrowed for the duration of the call. Outputs
remain valid for the lifetime of their caller-owned storage and can be reused
once the function returns. The codec retains no pointers and transfers no
allocation, so the ABI requires no release call.

## Status and threading

| Code | Meaning |
| --- | --- |
| `HBBRIDGE_NATIVE_OK` (0) | Results written. |
| `HBBRIDGE_NATIVE_INVALID_ARGUMENT` (1) | A required pointer is null or the parse length is zero. |
| `HBBRIDGE_NATIVE_BUFFER_TOO_SMALL` (2) | The format capacity is smaller than the rendered result. |
| `HBBRIDGE_NATIVE_INVALID_VALUE` (3) | Formatting received a nonfinite value, or parsing failed, overflowed or rounded a nonzero input to zero. |

Every failure preserves the caller's buffer and result storage. Calls are
reentrant with independent output storage. A caller may share a stable
read-only input across threads. The codec uses no Harbour APIs. VM entry,
conversion and result publication belong to the C adapter on the invoking
Harbour thread. [JSON adapter](../src/c/hbbridge.json.c) · [Codec](../src/zig/runtime/hbbridge.number.zig).

The conformance checks in `scripts/test-hbbridge.ps1` call the statically
linked ABI from C and exercise it from Harbour workers. The same suite covers
the shared JSON codec and the transport contracts. [C fixture](../tests/unit/hbbridge.json.fixture.c) · [Native suite](../scripts/test-hbbridge.ps1).
