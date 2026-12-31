# Homologação do pacote 016

[English](package-016.md) · [Pacote ativo](../../WIP.pt-BR.md)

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
[Regras para workers nativos](../native-abi.pt-BR.md#entrada-na-vm-e-workers-nativos).
