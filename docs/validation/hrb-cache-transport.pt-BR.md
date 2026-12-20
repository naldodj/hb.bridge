# Cache de bytes de HRB via TCP e HTTP

[English](hrb-cache-transport.md) · [Pacote 007](package-007.pt-BR.md)

O benchmark de transporte mediu a ação publicada `sample` no hbBridge do
commit `d5d2ae9`. As duas plataformas usaram Harbour `r2609292008`, Zig
`0.16.0` e o mesmo HRB de 12.969 bytes do
[benchmark do carregador](hrb-loader-benchmark.pt-BR.md). O Windows x64
usou NTFS. O Kali GNU/Linux x64 sob WSL2 usou ext4 nativo e o build
Harbour com GCC. Os [dados por rodada](hrb-cache-transport.json) registram
as versões do sistema e do Python e o SHA-256 do artefato compartilhado.

Em cada uma das cinco rodadas pareadas, um processo novo por modo usou
um INI isolado em loopback. Os limites do cache foram zero e 12.969 bytes.
O TTL de 60 segundos manteve o artefato aquecido válido durante cada
medição. Cada transporte executou 200 chamadas de aquecimento e 1.000
medidas por modo e rodada, com quatro clientes. A ordem do cache e a
ordem dos transportes alternaram entre rodadas.

Cada amostra abriu uma conexão e incluiu envio, processamento no servidor,
recebimento, descompressão e validação do JSON. O TCP usou `HBBRIDGE/1`
com gzip na requisição e na resposta. O HTTP enviou o mesmo JSON por
`POST /api/v1/rpc` e exigiu gzip na resposta, inclusive para essa fixture
pequena. A requisição foi codificada antes da medição. Todas as chamadas
conferiram a mesma resposta. SQL e AppServer Protheus ficaram fora da carga.

## Resultados

Os valores estão em milissegundos. Cada p50 ou p95 é a mediana dos cinco
percentis das rodadas, calculados pelo método do posto mais próximo. A
diferença pareada é a mediana das cinco diferenças dentro da mesma rodada
(cache ligado menos desligado). Os parênteses mostram quantos pares
foram mais rápidos com o cache.

| Ambiente | Transporte | p50 sem → com | p95 sem → com | Diferença pareada p50 | Diferença pareada p95 |
| --- | --- | ---: | ---: | ---: | ---: |
| Windows | TCP | 4,742 → 2,766 | 25,909 → 24,918 | −2,116 (5/5) | −2,067 (3/5) |
| Windows | HTTP | 4,878 → 3,014 | 25,658 → 25,516 | −2,025 (5/5) | −0,461 (3/5) |
| WSL2 | TCP | 7,195 → 7,353 | 20,013 → 21,952 | −0,238 (3/5) | +4,116 (2/5) |
| WSL2 | HTTP | 10,263 → 10,524 | 20,331 → 22,432 | +0,505 (2/5) | +1,028 (2/5) |

No Windows, o p50 caiu em todos os pares nos dois transportes. O p95
caiu em três de cinco pares em cada um. No WSL2, o ganho de latência foi
inconsistente. A mediana do p95 subiu nos dois transportes, com queda em
dois de cinco pares em cada um. No TCP, a mediana do p50 subiu ligeiramente,
enquanto a mediana das diferenças pareadas caiu ligeiramente.

Os resultados descrevem esta fixture e carga. Eles dão base para avaliar
o cache como opção no Windows. A decisão de uso também depende do addon,
da carga e do sistema de arquivos da instalação.

## Reproduzir

Compile o servidor e o bundle de exemplos com a toolchain gerenciada e
execute o [cliente de benchmark](../../scripts/benchmark-hbbridge-hrb-cache.py)
com Python 3.8 ou superior. Use uma cópia do mesmo bundle em cada plataforma.
Passe em `--workdir` um diretório no sistema de arquivos em teste. Execute
as duas séries em sequência quando compartilharem a máquina.

```powershell
pwsh ./scripts/build-hbbridge.ps1 -OutputDirectory out/cache-benchmark
pwsh ./scripts/build-hbbridge-addons.ps1 -Output out/cache-benchmark/hbbridgeaddons.hrb
python ./scripts/benchmark-hbbridge-hrb-cache.py out/cache-benchmark/hbbridge.exe out/cache-benchmark/hbbridgeaddons.hrb --workdir out/cache-benchmark
```

No Linux, use o nome de executável `hbbridge` e chame `python3`.
Defina `HBBRIDGE_HARBOUR_COMPILER=gcc` para o build de referência no WSL2.
