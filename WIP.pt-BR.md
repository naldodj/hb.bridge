# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 005: catálogo de addons

Publicar HRBs Harbour instalados sob nomes lógicos e versões. O servidor
seleciona o módulo instalado e, no pacote de exemplos, sua ação. Addons
são código confiável instalado pelo operador.

- [x] A01: Ler e validar o catálogo e o modo de chamada por módulo na
  configuração do servidor. Preservar instalações existentes no modo padrão.
- [x] A02: Resolver nomes publicados em `ADDON.Execute` e expor entradas
  habilitadas via `ADDON.List` sob a permissão de execução. Validar os
  artefatos sob a raiz configurada em Windows e Linux. Preservar o contrato
  direto de HRB e o envelope de ações do pacote de exemplos.
- [x] A03: Validar configuração, descoberta, execução, entradas indisponíveis
  e desabilitadas, compatibilidade legada e recusa de caminhos. Executar a
  fixture controlada de turnover pelo nome publicado via TCP e HTTP.
  As suítes nativas passaram no Windows e no WSL. Uma instância isolada
  no Windows confirmou o catálogo publicado, a autenticação HTTP e o
  turnover controlado nos dois transportes com MSSQL protegido.
- [x] A04: Documentar configuração, migração, descoberta e evidências de
  teste em português e inglês. Veja a [homologação](docs/acceptance.pt-BR.md#pacote-005--catálogo-de-addons-em-2026-12-13).
- [x] A05: Confirmar os nomes publicados `turnover` e `turnover-report` na
  fixture e no relatório mensal do FWWebEx via TCP e HTTP.
  As chamadas TLPP usam os nomes publicados. Passaram a compilação isolada
  no AppServer, as chamadas da fixture em CLI e as duas provas de markup.
  O operador confirmou os dois exemplos nas entradas TCP e HTTP do FWWebEx.
  As capturas mostram o resumo e a visão de funcionário da fixture, além
  do detalhe do funcionário no relatório mensal. Veja a
  [homologação](docs/acceptance.pt-BR.md#pacote-005--catálogo-de-addons-em-2026-12-13).

Cache de carregamento, addons nativos DLL/SO, recarga do catálogo em execução
e autorização por addon permanecem no roadmap. Veja o
[guia de publicação de addons](docs/addon-publication.pt-BR.md).

## Pacote anterior

O pacote 004 entregou credenciais MSSQL protegidas e o utilitário local
de credenciais nos escopos Windows e Linux registrados. Veja o
[histórico do pacote](docs/validation/package-004.pt-BR.md).
