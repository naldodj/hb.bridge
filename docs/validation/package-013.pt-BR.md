# Pacote 013 — ABI nativa versionada

[English](package-013.md) · [Pacote ativo](../../WIP.pt-BR.md)

O codec binary64 adotou símbolos C versionados e buffers do chamador.
A fixture C verificou comprimentos explícitos, capacidade exata,
preservação da saída em falhas e concorrência com memória independente.
Veja o [contrato da ABI](../native-abi.pt-BR.md).

O codec Zig passou em três testes por plataforma. A suíte nativa passou
com 1.206 verificações no Windows e 1.210 no WSL2, sem falhas. O teste
rápido do benchmark JSON apresentou saídas idênticas byte a byte.

As alterações foram integradas no [PR #11](https://github.com/naldodj/hb.bridge/pull/11).
O [checklist original](https://github.com/naldodj/hb.bridge/blob/4124f9b2ad571108c0bd4fe23a853743cfa6821c/WIP.pt-BR.md)
registra I01–I03.
