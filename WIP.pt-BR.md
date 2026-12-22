# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 010 — Metadados dos addons publicados

Descrever o contrato de chamada de um addon publicado para clientes
NETIO e Protheus. Verificar os requisitos antes de carregar o HRB.

- [x] F01 — Adicionar metadados opcionais ao catálogo INI embutido ou
  externo e ao JSON. Preservar o contrato das entradas existentes.
- [x] F02 — Expor os metadados na listagem e aplicar tipo de parâmetro,
  dependências de serviços e permissão adicional na execução.
- [x] F03 — Verificar compatibilidade, erros e o contrato comum por
  NETIO, TCP do Protheus e HTTP no Windows e no WSL2.

As suítes nativas passaram 1.118 verificações no Windows e 1.122 no WSL2,
com zero falhas. A fixture SQLite local conferiu a listagem filtrada,
os três erros e a execução bem-sucedida nos três transportes. Veja o
[contrato dos addons](docs/addon-publication.pt-BR.md#descrever-o-contrato-do-addon).

## Pacotes anteriores

- [009 — Módulos RPC do NETIO upstream](docs/validation/package-009.pt-BR.md)
- [008 — Catálogo de addons em arquivo próprio](docs/validation/package-008.pt-BR.md)
- [007 — Cache opcional de bytes de HRB](docs/validation/package-007.pt-BR.md)
- [006 — Benchmark do carregador de HRB](docs/validation/package-006.pt-BR.md)
- [005 — Catálogo de addons](docs/validation/package-005.pt-BR.md)
