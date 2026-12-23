# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 011 — Política de diretórios dos addons

Permitir que o operador limite os HRBs publicados a diretórios definidos
sob `AddonRoot`. Usar o carregador com abertura verificada e exercitar
o ciclo de vida de dois módulos publicados ativos ao mesmo tempo.

- [x] G01 — Normalizar e validar as regras opcionais de diretório em INI
  e JSON e verificar cada módulo configurado em relação à política.
- [x] G02 — Aplicar a política ao registro compartilhado e verificar o
  isolamento de símbolos e STATIC entre dois HRBs publicados ativos.
- [x] G03 — Rodar as suítes nativas no Windows e no WSL2 e documentar o
  modelo de publicação e confiança.

A suíte nativa (`scripts/test-hbbridge.ps1`) passou com 1.168 verificações
no Windows e 1.172 no WSL2, sem falhas. O teste de contrato manteve dois
HRBs publicados ativos ao mesmo tempo. Cada módulo resolveu sua função
auxiliar e manteve seu contador STATIC durante a liberação em sequência.
Veja a [política de diretórios](docs/addon-publication.pt-BR.md#restringir-os-diretórios-dos-addons-publicados).

## Pacotes anteriores

- [010 — Metadados dos addons publicados](docs/validation/package-010.pt-BR.md)
- [009 — Módulos RPC do NETIO upstream](docs/validation/package-009.pt-BR.md)
- [008 — Catálogo de addons em arquivo próprio](docs/validation/package-008.pt-BR.md)
- [007 — Cache opcional de bytes de HRB](docs/validation/package-007.pt-BR.md)
- [006 — Benchmark do carregador de HRB](docs/validation/package-006.pt-BR.md)
- [005 — Catálogo de addons](docs/validation/package-005.pt-BR.md)
