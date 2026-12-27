# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 012 — Ciclo de vida dos HRBs publicados

Verificar a substituição, a expiração do cache e a descarga de addons
publicados durante o uso. Documentar a atualização e as condições que
justificam isolamento por processo.

- [x] H01 — Verificar a substituição com uma chamada ativa, com o cache
  ligado e desligado, e conferir se uma rejeição tardia preserva os bytes
  mais recentes.
- [x] H02 — Verificar a descarga após erro de execução e a parada com um
  addon publicado ativo via TCP Protheus em loopback.
- [x] H03 — Rodar as suítes nativas no Windows e no WSL2 e documentar
  a atualização e a decisão sobre isolamento por processo.

A suíte nativa (`scripts/test-hbbridge.ps1`) passou com 1.183 verificações
no Windows e 1.187 no WSL2, sem falhas. Uma chamada ativa terminou no HRB
original enquanto outra executou o substituto nos dois modos de cache.
A rejeição tardia preservou os bytes do substituto. A parada do TCP Protheus
encerrou a admissão, aguardou o worker ativo e retornou após a descarga.
A fixture observa `EXIT` em um HRB sem variáveis `STATIC`, para que a VM
execute o procedimento em cada descarga do teste.
Veja [substituição e reversão](docs/addon-publication.pt-BR.md#substituir-ou-restaurar-um-hrb-publicado).

## Pacotes anteriores

- [011 — Política de diretórios dos addons](docs/validation/package-011.pt-BR.md)
- [010 — Metadados dos addons publicados](docs/validation/package-010.pt-BR.md)
- [009 — Módulos RPC do NETIO upstream](docs/validation/package-009.pt-BR.md)
- [008 — Catálogo de addons em arquivo próprio](docs/validation/package-008.pt-BR.md)
- [007 — Cache opcional de bytes de HRB](docs/validation/package-007.pt-BR.md)
- [006 — Benchmark do carregador de HRB](docs/validation/package-006.pt-BR.md)
- [005 — Catálogo de addons](docs/validation/package-005.pt-BR.md)
