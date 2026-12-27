# Package 011 — Addon directory policy

[Português](package-011.pt-BR.md) · [Active package](../../WIP.md)

`AddonAllowedDirectories` restricts published HRBs to an optional list
of directories under `AddonRoot`. An active policy requires named addon
execution. See the [directory policy](../addon-publication.md#restrict-published-addon-directories).

The native suite passed 1,168 checks on Windows and 1,172 on WSL2, with
zero failures. Two concurrently active HRBs resolved their independently
defined helper symbols and kept separate STATIC counters.

The changes were integrated in [PR #9](https://github.com/naldodj/hb.bridge/pull/9).
The [original checklist](https://github.com/naldodj/hb.bridge/blob/63f39024c412211867a1c96a526cd72c1ae0848c/WIP.md)
records G01–G03.
