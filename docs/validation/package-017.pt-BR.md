# Homologação do pacote 017

[English](package-017.md) · [Pacote ativo](../../WIP.pt-BR.md)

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

[Contrato dos streams de bytes](../byte-streams.pt-BR.md).
