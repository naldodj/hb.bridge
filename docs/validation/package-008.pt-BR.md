# Pacote 008 — Catálogo de addons em arquivo próprio

[English](package-008.md) · [Pacote ativo](../../WIP.pt-BR.md)

O pacote adicionou `AddonCatalogFile` no INI do servidor e
`addonCatalogFile` em JSON. O INI dedicado reúne as entradas publicadas
e as opções de execução. Caminhos relativos partem do arquivo que os
declara. O catálogo embutido continua disponível. Veja o
[guia de publicação](../addon-publication.pt-BR.md#guardar-o-catálogo-em-um-ini-próprio).

As suítes passaram 1.061 verificações no Windows e 1.065 no WSL2. Em
loopback no Windows, um addon publicado executou por TCP e HTTP com
gzip. O `--config-info` confirmou as cinco entradas e os parâmetros
de cache na configuração migrada.

O pacote foi integrado no [PR #6](https://github.com/naldodj/hb.bridge/pull/6).
A [lista original](https://github.com/naldodj/hb.bridge/blob/101ab7e6b1d6144cb32ff0da78d85e41be0aaacd/WIP.pt-BR.md)
registra D01–D03.
