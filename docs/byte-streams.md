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

## Receiver lifecycle v1

`HBBridgeStreamNegotiateV1(hProducer, hConsumer)` intersects two offers.
It returns a new hash with the effective limits or `NIL` for an invalid offer.
Each offer contains exactly these integer fields.

| Field | Offer | Effective limit |
| --- | --- | --- |
| `blockBytes` | 1 to 65,536 decoded bytes | Smaller block allowance, total allowance and capacity of the shared Base64 budget. |
| `wireBytes` | 4 to 4,294,967,295 bytes for the Base64 value | `4 * Int((blockBytes + 2) / 3)` for the effective block. |
| `totalBytes` | 1 to 9,007,199,254,740,991 decoded bytes | Smaller total allowance. The empty EOF block uses zero bytes. |

The Base64 budget fits three data bytes per complete four-character group.
The caller supplies budgets after accounting for envelopes, framing and
transport compression. Transport admission needs to bound the complete
message before parsing it.

Create a receiver with
`HBBridgeStreamReceiver():New(hOwner, cCallId, cStreamId, hLimits, nLifetimeMs, bSink)`.
The trusted caller assigns a private Harbour hash as the owner marker and
uses that same object for subsequent calls. Its identity is independent of
its contents and the wire identifiers. The receiver keeps a private copy
of the limits and uses a fixed lifetime of 1 to 4,294,967,295 milliseconds
on the monotonic clock.

`Accept(hOwner, hWire)` checks limits and sequence, then calls the sink
with the decoded frame. The sink returns `.T.` to accept. A successful
acknowledgment includes `success`, `sequence`, `byteCount` and `final`.
The receiver advances after acceptance. Replayed or malformed blocks
leave the expected sequence intact. A concurrent or reentrant call while
the sink is active receives `STREAM_BUSY`. The sink runs outside the
receiver lock. Counters are independent of changes to its frame.

EOF, sink refusal or exception, `Close(hOwner)` and expiry release the
retained sink. The owner can close repeatedly. The trusted caller can
sweep receivers with `Expire()`, which returns `.T.` on transition to
expired. Close or expiry during a sink call invalidates its acknowledgment.
The in-flight sink can finish, and effects already applied belong to the
caller. The caller owns external resources, including file handles.

The transport tests feed real TCP, HTTP and NETIO `Echo` responses into a
local receiver. Remote session admission needs authenticated owner binding,
message budgets and cleanup on disconnect.
[Receiver implementation](../src/hb/core/hbbridge.stream.receiver.hb) ·
[Roadmap](../TODO.md#incremental-framing-and-consumption).
