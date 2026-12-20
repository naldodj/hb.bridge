# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 008 — Catálogo de addons em arquivo próprio

Permitir que a configuração principal do hbBridge aponte para um INI
dedicado aos addons publicados e às suas opções de execução.

- [x] D01 — Ler o INI referenciado na inicialização. Aceitar o catálogo
  inline existente e validar opções, caminhos e a origem das entradas.
- [x] D02 — Executar as regressões de configuração e serviços no Windows
  e WSL2.
- [x] D03 — Migrar as cinco entradas de exemplo instaladas e validar
  o catálogo externo e as opções efetivas de cache no Windows.

O Windows passou 1.061 verificações e o WSL2, 1.065. Um teste em loopback
no Windows executou um addon do INI externo por TCP e HTTP com gzip,
com o cache ativo e desativado. As cinco entradas e as opções de cache
da configuração migrada passaram no `--config-info`.

## Pacotes anteriores

- [007 — Cache opcional de bytes de HRB](docs/validation/package-007.pt-BR.md)
- [006 — Benchmark do carregador de HRB](docs/validation/package-006.pt-BR.md)
- [005 — Catálogo de addons](docs/validation/package-005.pt-BR.md)
