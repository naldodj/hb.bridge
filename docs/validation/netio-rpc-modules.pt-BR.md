# Compatibilidade de módulos RPC no NETIO upstream

[English](netio-rpc-modules.md) · [Pacote 009](package-009.pt-BR.md)

## Entrada e ciclo de vida

O utilitário do Harbour fixado reconhece `.hb`, `.prg` e `.hrb` em
`-rpc=<arquivo>`. O código-fonte é compilado em memória com a definição
`__HBSCRIPT__HBNETIOSRV`. A carga usa `HB_HRB_BIND_FORCELOCAL`,
resolve `HBNETIOSRV_RPCMAIN` do módulo carregado e retém o handle
durante a vida do servidor.
[Utilitário upstream](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/contrib/hbnetio/utils/hbnetio/hbnetio.prg#L160-L225)

O servidor NETIO resolve o nome do RPC no host antes de chamar o filtro.
A prova vincula um único seletor público de eco ao utilitário upstream.
O módulo aceita esse seletor e devolve um eco com tipos nativos e
contadores de inicialização e de chamadas. Assim se exercita o caminho
real de carga da CLI com um símbolo de teste explícito.
[Servidor upstream](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/contrib/hbnetio/netiosrv.c#L1457)

O executor de addons do hbBridge também usa compilação em execução e
carga com símbolos locais. Sua entrada para `ADDON.Execute` é
`Main(JSON, contexto)`, com um handle por chamada. O RPC upstream usa
valores nativos e um filtro de módulo com a vida do processo.
[Executor de addons](../../src/hb/addons/hbbridge.addon.hb)

## Validação

Windows x64 com Zig e Linux x64 sob WSL2 com GCC passaram nos três
formatos, com zero falhas, usando Harbour `r2609292008`.

| Módulo | Windows | WSL2 | Marcador da compilação de fonte |
| --- | --- | --- | ---: |
| `.hb` | Passou | Passou | 1 |
| `.prg` | Passou | Passou | 1 |
| `.hrb` | Passou | Passou | 0 |

Cada teste retornou `calls=2`, `init=1`, `main=0` e `shutdown=1`.
Os dois formatos fonte receberam a definição da compilação em execução.
O HRB pré-compilado usou o estado de definição registrado em seu build.

Cada teste cria listeners de dados e administração em loopback com
tokens de teste gerados na execução. O cliente faz duas chamadas na
mesma conexão e valida um hash com data, valor lógico e string com NUL
embutido. Depois solicita a parada ao endpoint de administração
upstream. O script confere a saída do processo e o log de parada.

## Reproduzir

Após preparar a toolchain gerenciada, execute o [script da prova](../../scripts/test-harbour-netio-rpc-modules.ps1).

```powershell
pwsh ./scripts/test-harbour-netio-rpc-modules.ps1
```

Para reproduzir no WSL2 de referência, selecione o perfil Harbour com GCC.

```bash
export HBBRIDGE_HARBOUR_COMPILER=gcc
pwsh -NoProfile ./scripts/test-harbour-netio-rpc-modules.ps1
```
