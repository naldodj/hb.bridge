# Pacote 006 — Benchmark do carregador de HRB

[English](package-006.md) · [Pacote ativo](../../WIP.pt-BR.md)

O pacote mediu a chamada pelo catálogo, o acesso ao arquivo a cada chamada
e a execução com bytes já em memória. O teste usa o mesmo HRB e um handle
por chamada. Ele mede a primeira chamada e o estado aquecido, incluindo
acesso ao artefato, carga na VM, execução com JSON e descarga.

Windows NTFS e ext4 nativo no WSL2 usaram a mesma fixture. O p50 com bytes
pré-carregados caiu em todas as rodadas pareadas nas duas plataformas. Veja
as [medições e instruções de reprodução](hrb-loader-benchmark.pt-BR.md).

O benchmark foi integrado no [PR #4](https://github.com/naldodj/hb.bridge/pull/4).
A [lista original](https://github.com/naldodj/hb.bridge/blob/4bf9726479104d092276bfe73b36e0371e380a38/WIP.pt-BR.md)
registra B01–B03.
