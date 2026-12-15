# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 006: benchmark do carregador de HRB

Medir o custo de carregar o pacote publicado de exemplos no Windows e
no Linux sob WSL2. Executar em processo Harbour isolado, com addon
determinístico e sem uso de SQL ou rede.

- [x] B01: Adicionar um benchmark reproduzível para a chamada completa
  pelo catálogo, a leitura direta do arquivo seguida da execução e a
  execução com os mesmos bytes lidos antes da medição. Conferir que os modos
  retornam a mesma resposta do addon.
- [x] B02: Medir a primeira chamada de cada processo e p50 e p95 após
  aquecimento. Medir separadamente acesso e leitura do artefato, carga na
  VM, execução com JSON e descarga. Cada chamada tem seu próprio handle HRB.
- [x] B03: Executar no Windows e no sistema de arquivos nativo do Linux
  no WSL2 e registrar ambientes, medições e limites.
  O p50 com bytes em memória caiu em todos os pares nas duas plataformas.
  Veja os [resultados do benchmark](docs/validation/hrb-loader-benchmark.pt-BR.md).

A comparação entre arquivo e memória isola o custo de obter o HRB para
esse artefato e essa carga. O modo catálogo serve de referência da chamada
completa dentro do processo. A primeira chamada de um processo ainda pode
se beneficiar do cache de arquivos do sistema operacional. Concorrência,
cache de produção, recarga do catálogo e carregamento nativo DLL/SO são
itens distintos do roadmap. Veja o [guia de publicação de addons](docs/addon-publication.pt-BR.md).

## Pacote anterior

O pacote 005 entregou o catálogo de addons e a homologação das chamadas
de turnover por nome no FWWebEx via TCP e HTTP. Veja o
[histórico do pacote](docs/validation/package-005.pt-BR.md).
