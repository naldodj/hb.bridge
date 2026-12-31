# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 017 — Streams versionados de bytes

Consumir buffers binários do Harbour e arquivos abertos em blocos com
sequência, contagem em bytes e um evento final explícito.

- [x] M01 — Definir o contrato v1, a propriedade do buffer e o comportamento
  em EOF, recusa do consumidor e erro de leitura.
- [x] M02 — Implementar o consumo síncrono em Harbour para strings binárias e
  arquivos abertos via VF, com um bloco pendente por vez.
- [x] M03 — Testar o adaptador nativo, os limites e os casos de falha no
  Windows e no WSL2.

O contrato é para chamadas no processo Harbour. O roadmap trata o acesso
remoto, a negociação e a titularidade entre chamadas.

As suítes nativas passaram em 1.246 verificações no Windows e 1.250 no
Ubuntu WSL2, sem falhas. Cada execução incluiu 35 verificações de streams
para bytes binários, limites, leituras parciais, EOF, recusas e propriedade
do handle VF. O adaptador isolado do Health passou em nove verificações
por plataforma, incluindo a entrega de 65.539 bytes em dois blocos de
dados seguidos do bloco final vazio.

[Contrato dos streams de bytes](docs/byte-streams.pt-BR.md).

## Pacotes anteriores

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
