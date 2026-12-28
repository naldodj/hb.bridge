# Pacote 012 — Ciclo de vida dos HRBs publicados

[English](package-012.md) · [Pacote ativo](../../WIP.pt-BR.md)

A suíte nativa passou com 1.183 verificações no Windows e 1.187 no WSL2,
sem falhas. Com e sem cache de bytes, uma chamada ativa terminou no HRB
original enquanto outra executou o substituto. A rejeição tardia preservou
os bytes do substituto. A fixture TCP Protheus em loopback observou a descarga
após erro de execução e após a parada aguardar um addon publicado ativo.
Veja [substituição e reversão](../addon-publication.pt-BR.md#substituir-ou-restaurar-um-hrb-publicado).

O pacote também registrou os achados operacionais confirmados e incluiu a
[proposta de concorrência SQL](../../TODO.pt-BR.md#pacote-futuro-concorrência-sql) no roadmap.

As alterações foram integradas no [PR #10](https://github.com/naldodj/hb.bridge/pull/10).
O [checklist original](https://github.com/naldodj/hb.bridge/blob/945cd64cf6eaeeee4fdd876928a1e8f8eb624cb1/WIP.pt-BR.md)
registra H01–H03.
