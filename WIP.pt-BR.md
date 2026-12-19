# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 007 — Cache opcional de bytes de HRB

Validar um cache em memória com limite para HRBs publicados. O servidor
retém os bytes do artefato e continua carregando um handle HRB por chamada.

- [x] C01 — Adicionar a configuração opcional e integrar o cache ao registro
  de serviços compartilhado. Veja a [publicação de addons](docs/addon-publication.pt-BR.md).
- [x] C02 — Verificar padrão, limite do cache, expiração, troca do artefato
  e concorrência no Windows e no Linux sob WSL2.
  As suítes nativas passaram 1.039 verificações no Windows e 1.043 no WSL2.
  Uma segunda chamada usou o HRB novo após a expiração, enquanto a
  primeira concluiu com o original.
- [x] C03 — Comparar p50/p95 via TCP e HTTP com o cache ativo e desativado
  em cinco rodadas pareadas por plataforma. No Windows, o p50 caiu em
  todos os pares nos dois transportes. No WSL2, o ganho foi inconsistente
  e a mediana do p95 subiu nos dois transportes.
  Veja os [resultados e instruções de reprodução](docs/validation/hrb-cache-transport.pt-BR.md).

## Pacotes anteriores

- [006 — Benchmark do carregador de HRB](docs/validation/package-006.pt-BR.md)
- [005 — Catálogo de addons](docs/validation/package-005.pt-BR.md)
