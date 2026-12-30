# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 016 — Propriedade dos recursos de workers nativos

Definir como uma chamada Harbour entrega trabalho a um worker nativo e em
que momento o chamador pode publicar o resultado ou liberar seus recursos.

- [x] L01 — Documentar a entrada na VM, a propriedade de entrada e saída,
  a sincronização e a limpeza após falhas de criação ou de join.
- [x] L02 — Exercitar a ABI do Health em workers nativos com entrada binária
  copiada e resultados independentes.
- [x] L03 — Executar as suítes nativas no Windows e no WSL2.

A suíte nativa passou com 1.211 verificações no Windows e 1.215 no WSL2,
sem falhas. Em cada execução, duas threads gerenciadas pelo Harbour enviaram
entradas distintas de 65.539 bytes com NUL embutido a workers nativos. O
teste verificou cada cópia, o resultado coletado após o join e os bytes
originais das strings Harbour. A fixture isolada do adaptador Health passou
nas sete verificações em cada plataforma.

O pacote valida a fronteira do worker com a ABI existente. Streams de
serviço têm contrato versionado próprio no roadmap.
[Regras para workers nativos](docs/native-abi.pt-BR.md#entrada-na-vm-e-workers-nativos).

## Pacotes anteriores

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
