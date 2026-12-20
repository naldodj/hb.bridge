# Package 007 — Optional HRB byte cache

[Português](package-007.pt-BR.md) · [Active package](../../WIP.md)

The package delivered optional byte caching for published HRBs. A budget
of zero disables the cache. A separate HRB handle executes each request.
The concurrency fixture kept a call on the original version while a
second call used the replacement after expiry. Windows and WSL2
passed 1,039 and 1,043 native checks, respectively.

The [transport benchmark](hrb-cache-transport.md) measured five paired
runs with four clients. Windows p50 fell in every pair in both
transports. WSL2 results varied and its median p95 rose for TCP and HTTP.

The changes were integrated in [PR #5](https://github.com/naldodj/hb.bridge/pull/5).
The [original checklist](https://github.com/naldodj/hb.bridge/blob/4704da2d793ef05412daa042e033697042674e38/WIP.md)
records C01–C03.
