# Package 016 validation

[Português](package-016.pt-BR.md) · [Active package](../../WIP.md)

## Package 016 — Native worker ownership

Define how work crosses from a Harbour-managed caller to a native worker
and when the caller may publish the result or release its resources.

- [x] L01 — Document VM entry, ownership of input and output, synchronization
  and cleanup after launch or join failures.
- [x] L02 — Exercise the Health ABI from raw native workers with copied
  binary input and separate results.
- [x] L03 — Run the native suites on Windows and WSL2.

The native suite passed 1,211 checks on Windows and 1,215 on WSL2, with
zero failures. In each run, two Harbour-managed callers passed distinct
65,539-byte inputs containing NUL to raw native workers. The test
verified each private copy, the result collected after join and the
original Harbour strings. The isolated Health adapter fixture passed
all seven checks on each platform.

The package validates the worker boundary with the existing ABI. Service
streams have their own versioned contract on the roadmap.
[Native worker rules](../native-abi.md#vm-entry-and-native-workers).
