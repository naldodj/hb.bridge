# Homologação do pacote 018

[English](package-018.md) · [Pacote ativo](../../WIP.pt-BR.md)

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

[Contrato dos blocos no transporte](../byte-streams.pt-BR.md#blocos-v1-no-transporte).
