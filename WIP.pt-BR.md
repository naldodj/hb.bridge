# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 019 — Limites e ciclo de vida do receptor de streams

Negociar os limites de bytes e controlar a entrega de blocos entre chamadas
em um receptor por stream, associado a uma identidade local confiável.

- [x] O01 — Definir limites efetivos por bloco, valor Base64 e stream.
- [x] O02 — Implementar titularidade, sequência, um bloco em processamento
  por vez, encerramento e expiração.
- [x] O03 — Validar concorrência, falhas e consumo via TCP, HTTP e NETIO no
  Windows e no WSL2.

As suítes nativas passaram em 1.402 verificações no Windows e 1.406 no
Ubuntu WSL2, sem falhas. As 60 verificações de negociação e do receptor
incluem um consumidor bloqueado, a recusa de um bloco concorrente e a
supressão da confirmação após cancelamento e expiração. O TCP com
framing Protheus, o HTTP e o NETIO preservaram 65.539 bytes e EOF via
`Echo` com limite de 64 KiB e com limite negociado de 32 KiB. O receptor
local confirmou cada bloco em ordem.

[Contrato do receptor](docs/byte-streams.pt-BR.md#ciclo-do-receptor-v1).

## Pacotes anteriores

- [018 — Blocos de streams no transporte](docs/validation/package-018.pt-BR.md)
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
