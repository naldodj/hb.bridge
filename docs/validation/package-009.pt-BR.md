# Pacote 009 — Módulos RPC do NETIO upstream

[English](package-009.md) · [Pacote ativo](../../WIP.pt-BR.md)

O pacote verificou módulos fonte `.hb` e `.prg` e módulos pré-compilados
`.hrb` no utilitário NETIO do Harbour fixado. O host de teste registrou
um seletor de eco e o filtro `HBNETIOSRV_RPCMAIN` tratou as duas chamadas
tipadas em cada ensaio. Os três modos passaram no Windows e no WSL2.
Veja a [prova de compatibilidade](netio-rpc-modules.pt-BR.md).

O pacote foi integrado no [PR #7](https://github.com/naldodj/hb.bridge/pull/7).
A [lista original](https://github.com/naldodj/hb.bridge/blob/8bccce08eb9cb5f6e81298a0899d5ff8383c2b69/WIP.pt-BR.md)
registra E01–E03.
