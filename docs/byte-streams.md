# In-process byte streams v1

[Português](byte-streams.pt-BR.md) · [Native C ABI](native-abi.md)

The Harbour API passes binary data to a consumer one block at a time. Each
consumer call finishes before the next source read. File consumption uses a
single reusable read buffer. A consumer that retains frames owns those
references and controls its own memory use.

| Function | Source |
| --- | --- |
| `HBBridgeStreamFromBytesV1(cBytes, cStreamId, nBlockBytes, bSink)` | A Harbour byte string, including a result copied from a native adapter. |
| `HBBridgeStreamFromFileV1(pFile, cStreamId, nBlockBytes, bSink)` | An open Harbour VF handle, borrowed at its current position. |
| `HBBridgeStreamPumpV1(cStreamId, nBlockBytes, bRead, bSink)` | A callback that returns bytes, `""` at confirmed EOF, or `NIL` on failure. It receives the maximum number of bytes for the next block. |

`cStreamId` is an opaque string of 1 to 128 bytes supplied by the caller.
`nBlockBytes` is an integer from 1 to 65,536. Sizes and offsets count bytes
under every codepage. The producer may return a short nonempty block and
continue on the next read. The consumer accepts a frame by returning `.T.`.

| Frame key | Value |
| --- | --- |
| `version` | `1` |
| `streamId` | The supplied identifier |
| `sequence` | Sequential integer, starting at zero |
| `byteCount` | Exact byte length of `data` |
| `final` | `.T.` on the empty frame sent at EOF, including for an empty source |
| `data` | A binary Harbour string |

Success reports `success`, `byteCount` and `blockCount`. The counts cover
accepted data blocks. A consumer must accept the final frame for the call to
succeed. Invalid arguments, source failure and consumer refusal return
`INVALID_STREAM`, `STREAM_READ_FAILED` and `STREAM_CONSUMER_STOPPED`,
respectively. The pump stops reading after a refusal and propagates callback
exceptions to its caller. A source error ends the pump without an EOF frame.
Previously consumed data and side effects remain with the caller. The file
owner closes the VF handle, and a read may already have advanced its position
when the consumer refuses the frame.

VF reads use Harbour's `hb_vfRead()`, which dispatches through `hb_fileRead()`.
The adapter checks the read result and `FError()` and confirms EOF after a
zero-byte read. [Pinned Harbour VF implementation](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/src/rtl/vfile.c) · [Stream implementation](../src/hb/core/hbbridge.stream.hb).

## Wire blocks v1

The wire block uses the same fields over JSON and native NETIO. A producer
calls `HBBridgeStreamToWireV1(hFrame, cCallId, nMaxBlockBytes)` with an
in-process frame. A consumer calls
`HBBridgeStreamFromWireV1(hWire, cCallId, cStreamId, nSequence, nMaxBlockBytes)`
with its expected correlation fields and byte limit. Each function returns a
new hash on success or `NIL` on rejection.

| Field | Rule |
| --- | --- |
| `version` | Integer `1` |
| `callId`, `streamId` | Opaque ASCII identifiers of 1 to 128 bytes. Allowed characters are letters, digits, dot, underscore and hyphen. Comparison is case-sensitive. |
| `sequence` | Integer from 0 to 4,294,967,295. The first block uses zero. |
| `byteCount` | Decoded payload length. The caller supplies a maximum of 1 to 65,536 bytes. |
| `wireBytes` | Byte length of the Base64 `data` value, excluding the enclosing JSON or NETIO envelope. |
| `final` | `.T.` only for the empty EOF block. |
| `encoding`, `compression` | `base64` and `none` |
| `data` | Canonical standard Base64 with required padding and no whitespace. EOF uses an empty string. |

The decoder requires exactly these fields and checks correlation and lengths
before decoding. A payload of `n` bytes requires `4 * Int((n + 2) / 3)`
encoded bytes. The maximum is 87,384 encoded bytes. The decoded size must
match `byteCount`, and re-encoding must yield the original `data` value.
[RFC 4648, sections 3 and 4](https://www.rfc-editor.org/rfc/rfc4648.html#section-3) ·
[Wire codec](../src/hb/core/hbbridge.stream.wire.hb).

The receiver supplies the expected sequence for each block. Correlation
identifiers associate blocks with a call and stream. Authentication,
ownership across calls, negotiated transport budgets, remote flow control
and cleanup require a service lifecycle. The pinned NETIO data stream buffer
can truncate or drop pending bytes at its limit. The transport tests use
ordinary `Echo` calls, with one block per exchange, over Protheus TCP framing,
HTTP and NETIO. [Pinned NETIO reader](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/contrib/hbnetio/netiocli.c) ·
[Roadmap](../TODO.md#incremental-framing-and-consumption).
