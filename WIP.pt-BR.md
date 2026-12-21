# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 009 — Módulos RPC do NETIO upstream

Validar a carga de módulos fonte e pré-compilados no utilitário NETIO
do Harbour fixado. Usar uma fixture em loopback com uma operação de eco
registrada e comparar seu ciclo de vida com a execução de addons do
hbBridge.

- [x] E01 — Revisar a compilação de fonte, a carga com símbolos locais e
  a resolução de `HBNETIOSRV_RPCMAIN` no utilitário fixado.
- [x] E02 — Adicionar uma prova reproduzível para `.hb`, `.prg` e `.hrb`.
  Verificar o eco tipado, a entrada do filtro, a inicialização e a parada.
- [x] E03 — Executar a prova no Windows e no WSL2 e registrar a
  compatibilidade e as implicações para o contrato de addons do hbBridge.

Os três formatos passaram no Windows e no WSL2. O host de teste
forneceu o seletor de eco e o filtro do módulo tratou as duas
chamadas. Veja os [resultados da prova](docs/validation/netio-rpc-modules.pt-BR.md).

## Pacotes anteriores

- [008 — Catálogo de addons em arquivo próprio](docs/validation/package-008.pt-BR.md)
- [007 — Cache opcional de bytes de HRB](docs/validation/package-007.pt-BR.md)
- [006 — Benchmark do carregador de HRB](docs/validation/package-006.pt-BR.md)
- [005 — Catálogo de addons](docs/validation/package-005.pt-BR.md)
