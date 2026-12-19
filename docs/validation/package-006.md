# Package 006 — HRB loader benchmark

[Português](package-006.pt-BR.md) · [Active package](../../WIP.md)

The package measured catalog dispatch, per-call file access and execution
from preloaded bytes. The harness uses the same HRB and a separate handle
per invocation. It reports first-call and steady-state latency, including
the costs of artifact access, VM load, JSON execution and unload.

Windows NTFS and native ext4 under WSL2 used the same fixture. The p50
with preloaded bytes fell in every paired round on both platforms. See the
[measurements and reproduction instructions](hrb-loader-benchmark.md).

The benchmark was integrated in [PR #4](https://github.com/naldodj/hb.bridge/pull/4).
The [original checklist](https://github.com/naldodj/hb.bridge/blob/4bf9726479104d092276bfe73b36e0371e380a38/WIP.md)
records B01–B03.
