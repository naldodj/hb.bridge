# Benchmark do carregador de HRB em 2026-12-15

[English](hrb-loader-benchmark.md) · [Pacote 006](package-006.pt-BR.md)

A ação `sample` do `hbbridgeaddons.hrb` retornou a mesma resposta de dois
campos em todos os modos. As plataformas usaram o mesmo artefato de 12.969
bytes com SHA-256 `84912DABB659B3FC5F5C1C77759026C8A8B8DBC4300D3C4E54ADBD7A236838A6`,
Harbour `r2609292008` e Zig `0.16.0`. O Windows x64 usou NTFS local e
QueryPerformanceCounter. O Linux x64 usou ext4 nativo no WSL2, GCC e
`CLOCK_MONOTONIC`.

O [script](../../scripts/benchmark-hbbridge-hrb-loader.ps1) iniciou um processo
novo por modo em cinco rodadas. Cada processo fez uma primeira chamada,
200 de aquecimento e 1.000 medições. A ordem de arquivo e memória alternou
entre rodadas. A tabela mostra a mediana das cinco estatísticas por processo,
em microssegundos. A primeira chamada pode se beneficiar do cache de arquivos
do sistema operacional. No modo memória, os bytes são lidos antes da primeira
chamada. Cada chamada carrega e descarrega seu próprio handle HRB.

| Modo | Windows primeira | Windows p50 | Windows p95 | WSL2 primeira | WSL2 p50 | WSL2 p95 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Chamada pelo catálogo | 575,100 | 171,800 | 403,600 | 246,784 | 65,084 | 137,552 |
| Leitura do arquivo e execução | 511,300 | 145,200 | 442,100 | 206,119 | 33,725 | 79,812 |
| Execução com bytes já em memória | 165,800 | 36,700 | 55,400 | 118,988 | 25,798 | 48,787 |

| Etapa medida | Windows p50 | Windows p95 | WSL2 p50 | WSL2 p95 |
| --- | ---: | ---: | ---: | ---: |
| Acesso, leitura e assinatura do artefato | 88,900 | 262,500 | 9,108 | 33,295 |
| Carga do HRB | 17,800 | 53,200 | 17,775 | 37,852 |
| Codificação do JSON de entrada e execução | 11,300 | 26,700 | 8,564 | 20,785 |
| Descarga do HRB | 4,200 | 8,400 | 4,854 | 9,075 |

Os percentis por etapa vêm do modo instrumentado. Os percentis de etapas
diferentes podem vir de chamadas distintas. A mediana da leitura inicial
para o modo memória foi de 394,600 µs no Windows e 63,346 µs no WSL2.

A mediana da diferença pareada de p50 entre `file` e `memory` foi de
114,700 µs no Windows e 8,904 µs no WSL2. O p50 caiu nos cinco pares em
cada plataforma. A repetição sequencial dos dois modos com os binários já
compilados resultou em 245,000 µs e 12,204 µs, respectivamente, com queda do
p50 em todos os pares. A magnitude da redução variou entre rodadas.
Os dois executáveis recusaram modo desconhecido e artefato ausente com código 1.

A carga mede uma ação determinística dentro do processo por chamadas seriais.
A medição cobre acesso ao artefato, o ciclo de vida do HRB e JSON. A
avaliação de um cache de produção inclui concorrência, custo de memória e
comportamento após substituição do artefato. SQL, sockets e AppServer exigem
cargas próprias de benchmark.
