# Pacote 010 — Metadados dos addons publicados

[English](package-010.md) · [Pacote ativo](../../WIP.pt-BR.md)

O pacote introduziu descrição, tipo de parâmetros, dependências de serviços
na versão 1 e permissões adicionais opcionais no catálogo. A descoberta
e a execução por nome aplicam essas regras. Quando há regras obrigatórias,
o catálogo usa o modo `auto` ou `catalog`.
Veja o [contrato de addons](../addon-publication.pt-BR.md#descrever-o-contrato-do-addon).

As suítes nativas passaram 1.118 verificações no Windows e 1.122 no WSL2.
Uma fixture SQLite local verificou a listagem, a execução e as respostas de
erro comuns por NETIO, TCP do Protheus e HTTP.

O pacote foi integrado no [PR #8](https://github.com/naldodj/hb.bridge/pull/8).
A [lista original](https://github.com/naldodj/hb.bridge/blob/ce36260de85188728a0c4998b37c7bc01e192f8f/WIP.pt-BR.md)
registra F01–F03.
