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

The stream version applies to this in-process frame. A remote service needs
an explicit wire representation of binary data, negotiated limits, ownership
and cleanup across calls. The pinned NETIO data stream buffer can truncate
or drop pending bytes at its limit. Lossless remote delivery needs its own
flow control and acceptance. [Pinned NETIO reader](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/contrib/hbnetio/netiocli.c) · [Roadmap](../TODO.md#incremental-framing-and-consumption).
