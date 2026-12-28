# Package 012 — Published HRB lifecycle

[Português](package-012.pt-BR.md) · [Active package](../../WIP.md)

The native suite passed 1,183 checks on Windows and 1,187 on WSL2, with
zero failures. With and without byte caching, an active call completed on
the original HRB while a new call executed the replacement. A late cache
rejection preserved the replacement snapshot. The loopback Protheus TCP
fixture observed unload after a runtime error and after graceful stop drained
an active published addon. See [replacement and rollback](../addon-publication.md#replace-or-roll-back-a-published-hrb).

The package also recorded verified operational findings and scheduled the
[SQL concurrency proposal](../../TODO.md#future-package-sql-concurrency).

The changes were integrated in [PR #10](https://github.com/naldodj/hb.bridge/pull/10).
The [original checklist](https://github.com/naldodj/hb.bridge/blob/945cd64cf6eaeeee4fdd876928a1e8f8eb624cb1/WIP.md)
records H01–H03.
