# Pacote 005: catálogo de addons

[English](package-005.md) · [Pacote ativo](../../WIP.pt-BR.md)

O pacote adicionou um catálogo INI e JSON para HRBs instalados. O operador
publica o nome lógico, a versão, o artefato e o contrato de entrada.
`ADDON.List` informa as entradas públicas elegíveis, e `ADDON.Execute`
resolve o artefato e a ação configurada pelo nome. Os modos de compatibilidade
apoiam a migração de chamadas por caminho. Veja o
[guia de publicação de addons](../addon-publication.pt-BR.md).

- A01–A02 cobriram configuração estrita, descoberta e execução pelo catálogo,
  validação de caminhos e compatibilidade em Windows e Linux.
- A03–A04 registraram as suítes nativas, a fixture controlada de turnover por
  TCP e HTTP, MSSQL real com credencial protegida e autenticação HTTP.
- A05 confirmou os nomes publicados `turnover` e `turnover-report` no FWWebEx
  por TCP e HTTP até funcionário. Veja a
  [homologação](../acceptance.pt-BR.md#pacote-005--catálogo-de-addons-em-2026-12-13).

A implementação do catálogo foi integrada no [PR #2](https://github.com/naldodj/hb.bridge/pull/2).
O [PR complementar](https://github.com/naldodj/hb.bridge/pull/3) reúne os ajustes
TLPP e o registro final de aceite. A
[lista de tarefas do pacote](https://github.com/naldodj/hb.bridge/blob/381a4e5b2805272a65e4ab091887c7db2b01007a/WIP.pt-BR.md)
preserva o escopo original.
