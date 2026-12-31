# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 018 — Blocos de streams no transporte

Definir uma representação v1 para transportar blocos binários com os
mesmos campos em TCP do Protheus, HTTP e NETIO.

- [x] N01 — Definir os campos, a correlação e os limites de bytes.
- [x] N02 — Implementar o codec compartilhado e testar entradas inválidas.
- [x] N03 — Verificar ida e volta pelos três transportes nas suítes nativas
  do Windows e do WSL2.

As suítes nativas passaram em 1.339 verificações no Windows e 1.343 no
Ubuntu WSL2, sem falhas. Cada execução incluiu 90 verificações do codec e
três testes de ida e volta via `Echo`, pelo TCP com enquadramento Protheus,
HTTP e NETIO. Cada transporte preservou 65.539 bytes binários em dois blocos
ordenados, seguidos de um bloco vazio de EOF.

[Contrato dos blocos no transporte](docs/byte-streams.pt-BR.md#blocos-v1-no-transporte).

## Pacotes anteriores

- [017 — Streams versionados de bytes](docs/validation/package-017.pt-BR.md)
- [016 — Propriedade dos recursos de workers nativos](docs/validation/package-016.pt-BR.md)
- [015 — Buffers nativos em bytes](docs/validation/package-015.pt-BR.md)
- [014 — Vinculação nativa estática](docs/validation/package-014.pt-BR.md)
- [013 — ABI nativa versionada](docs/validation/package-013.pt-BR.md)
- [012 — Ciclo de vida dos HRBs publicados](docs/validation/package-012.pt-BR.md)
- [011 — Política de diretórios dos addons](docs/validation/package-011.pt-BR.md)
- [010 — Metadados dos addons publicados](docs/validation/package-010.pt-BR.md)
- [009 — Módulos RPC do NETIO upstream](docs/validation/package-009.pt-BR.md)
- [008 — Catálogo de addons em arquivo próprio](docs/validation/package-008.pt-BR.md)
- [007 — Cache opcional de bytes de HRB](docs/validation/package-007.pt-BR.md)
- [006 — Benchmark do carregador de HRB](docs/validation/package-006.pt-BR.md)
- [005 — Catálogo de addons](docs/validation/package-005.pt-BR.md)
