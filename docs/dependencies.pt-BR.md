# Dependências gerenciadas de compilação

[English](dependencies.md)

hbBridge resolve seu próprio ambiente de build. PowerShell 7 e Git são os
pré-requisitos de bootstrap; pacotes de runtime Windows/Linux e SDK TOTVS
licenciado continuam externos quando aplicáveis. Não há dependência padrão
do checkout `C:\GitHub\hb_compile` do desenvolvedor nem de Zig global.

```powershell
./scripts/bootstrap.ps1
./scripts/build-hbbridge.ps1
./scripts/test-hbbridge.ps1
./scripts/commit-check.ps1
```

## Manifesto e diretórios

[config/dependencies.json](../config/dependencies.json) fixa revisões Git de
hb_compile/Harbour, versão Zig, URLs/checksums oficiais e contribs necessários.
O bootstrap obtém essas revisões em diretórios próprios. Revisão/origem
incompatíveis provocam erro, sem sobrescrever trabalho. A preparação pode
modificar fontes gerenciados; edições locais são preservadas. Checkouts
existentes do desenvolvedor permanecem intactos.

| Local | Finalidade |
| --- | --- |
| `.deps/hb_compile/` | Checkout próprio do orquestrador de compilação. |
| `.deps/harbour/` | Fontes Harbour fixados e próprios do projeto. |
| `.deps/tools/zig/` | Zig fixado, arquivo e executável, com SHA256 verificado. |
| `.deps/hb_compile/out/zig/` | Ferramentas, includes e bibliotecas Harbour Windows. |
| `.deps/hb_compile/out/linux-zig/` | Instalação Harbour Linux compilada com Zig (padrão). |
| `.deps/hb_compile/out/linux/` | Instalação Harbour Linux compilada com GCC. |
| `.deps/http/` | Preparo isolado hbhttpd/hbtcpio e registro de patch/build verificados. |
| `.deps/odbc/` | Preparo isolado SDDODBC e registro de patch/build verificados. |
| `.deps/sqlite/` | Preparo isolado do leitor tipado SDDSQLite3 e registro de patch/build verificados. |
| `.hbcommit/` | Fontes de manutenção; usam o mesmo `hbrun` compilado. |
| `out/` | Produto/addons gerados, reconstruídos por fontes/scripts mantidos. |
| `tmp/` | Trabalho/logs inteiramente descartáveis, nunca pré-requisitos. |
| `scripts/`, `tests/` | Automação, fixtures e probes reutilizáveis versionados. |
| `docs/validation/` | Resumos históricos sanitizados e comandos de reprodução. |

O perfil Zig no Linux mantém os estágios de preparação e registros HTTP,
ODBC e SQLite em um subdiretório `linux-zig/` de cada raiz de preparação.

`.deps/`, resultados de build e identidade local são ignorados pelo Git.
Não se distribui outro runtime `bin/harbour`. Um build concluído grava
`hbbridge-toolchain.json` com hash do manifesto, plataforma, compilador e
revisões. O bootstrap reaproveita a instalação completa do perfil
selecionado. `-ForceBuild` recompila esse perfil. `-SkipHarbourBuild` obtém
as dependências. Atualizar versões fixadas exige manutenção explícita,
novo build, regressões e atualização dos registros de procedência/licença.

## Integração hb_compile

A próxima integração delega resolução seletiva de SDKs externos ao hb_compile,
consumindo ambiente gerado, artefatos de destino/runtime e cache por capacidade.
O resolvedor Windows fixado já suporta OpenSSL; Linux nativo depende de recurso
upstream ou rota WSL/Docker suportada e explícita. Isso permanece pendente;
o fluxo TLS com SDK informado abaixo continua aplicável. Veja a
[análise de dependências](evolution.pt-BR.md#um-único-resolvedor-de-dependências).

[hb_compile](https://github.com/DNATechByNaldoDJ/hb_compile) orquestra compilação
Harbour e preparação de compatibilidade. Windows usa seu runner Zig nativo,
com caminhos próprios de fonte/instalação e seleção de contribs: NETIO, ZIP,
SQLite, SQLRDD/SQLMIX e ODBC. Zig vem da distribuição oficial com checksum.
Bibliotecas GUI não relacionadas e repositórios privados HBDAP não são
dependências implícitas.

HTTP acrescenta **hbhttpd** e **hbtcpio** nativos. O bootstrap chama
[prepare-http.ps1](../scripts/prepare-http.ps1) para compilar essas contribs
de uma cópia isolada. O manifesto fixa o checksum de
[hbhttpd.patch](../config/patches/hbhttpd.patch): acesso ao corpo bruto,
workers configuráveis, prontidão/parada coordenada do listener e rejeição
de Transfer-Encoding não suportado e Content-Length duplicado/não decimal,
além da preservação dos corpos de erro estruturados dos handlers e
enquadramento/Content-Length HTTP por bytes e prazo de envio configurável com
blocos limitados e tratamento de envios parciais/não bloqueantes. Respostas
incompletas encerram antes de registrar acesso ou reutilizar keep-alive. O
checkout Harbour fixado permanece íntegro. `-hblib` é o modo de compilação
de biblioteca do hbmk2, não uma dependência contrib separada.
Os [atributos Git](../.gitattributes) impõem LF em `config/patches/*.patch`,
mantendo checksums do manifesto iguais em clones Windows/Linux.

O patch também usa C nativo em trechos do processamento de requisições e
respostas. Ele permanece como patch sobre a versão fixada porque altera partes
internas do servidor; uma substituição independente exigiria manter um fork.
O parser rejeita Content-Length fora da capacidade do inteiro nativo com
sinal. Revalide comportamento e desempenho ao mudar a versão fixada do Harbour.

`hbbridge.hbm` seleciona `-gc3` para os fontes do executável do projeto,
gerando operações C em vez de um array compacto de p-code. Isso pode melhorar
cargas limitadas por CPU, mas pode aumentar o tempo de compilação ou o tamanho
do executável; meça cada cenário. A opção não altera a geração de addons HRB
nem força a recompilação do Harbour e das contribs. O bootstrap preserva as
opções de compilação informadas pelo ambiente.

O aceite MSSQL identificou uma falha de leitura variável do SDDODBC quando a
sondagem Unicode de tamanho com `SQLGetData` retorna `SQL_NO_TOTAL`. O patch
gerenciado [sddodbc.patch](../config/patches/sddodbc.patch) corrige esse caminho,
flags de campos binários e conversão de pares substitutos UTF-16 para codepages
UTF-8, preservando NUL embutido e vazio/nulo entre blocos. Sem teto de payload.
O mesmo patch gerenciado acrescenta timeouts nativos ODBC de login/consulta,
opcionais por perfil, validação C pela capacidade inteira nativa e leitura
exata dos atributos. Atributos explícitos que falham ou mudam são rejeitados;
login é verificado novamente após conectar e toda instrução, inclusive a
contagem separada da página, recebe seu timeout de consulta configurado.
A omissão mantém padrões do driver e zero explícito os desativa. Veja
[configuração e escopo dos timeouts](configuration.pt-BR.md#native-mssql-timeouts).
Isso altera a interface do conector em staging, sem editar o checkout upstream
fixado nem corrigir a perda fracionária de FLOAT bruto registrada em D03.
[prepare-odbc.ps1](../scripts/prepare-odbc.ps1)
verifica o checksum `harbour.odbcPatch` do manifesto e aplica o patch revisado
em um estágio isolado de `sddodbc` sob `.deps/odbc/`, preservando o checkout
de fontes fixado.
Compila somente SDDODBC e instala biblioteca/metadados na instalação Harbour
gerenciada selecionada. Windows usa bibliotecas ODBC nativas; Linux exige
headers e bibliotecas de desenvolvimento unixODBC.

Os patches gerenciados ODBC e SQLite também fornecem o caminho identificado
`RDDI_EXECUTE` usado por `RPCRDD.QueryTyped`, preservando o caminho existente
de strings/Query. Os leitores nativos executam na conexão pertencente ao SDD
e compartilham a concessão/mutex SQL habituais; não acrescentam segundo login
nem exportação de handles nativos. O
[patch SQLite](../config/patches/sddsqlt3.patch) é fixado por
`harbour.sqlitePatch` e preparado por
[prepare-sqlite.ps1](../scripts/prepare-sqlite.ps1). A preparação ODBC o chama
antes de verificar seu próprio cache. Os dois patches copiam os
[helpers compartilhados](../src/c/hbbridge.sql.typed.h) do projeto e seus
respectivos leitores [ODBC](../src/c/hbbridge.odbc.typed.c)/
[SQLite](../src/c/hbbridge.sqlite.typed.c) para fontes descartáveis em staging.

O bootstrap prepara esses conectores após Harbour, inclusive quando reaproveita
o toolchain base. Builds do produto e launchers de testes Harbour os preparam
antes de vincular. Os registros sob `.deps/odbc/` e `.deps/sqlite/` incluem
revisão Harbour, SHA256 do patch, hashes dos helpers nativos,
plataforma/compilador e SHA256 da biblioteca instalada. Alterações dos helpers
invalidam o cache, assim como alterações do patch/biblioteca.
`./scripts/prepare-odbc.ps1 -ForceBuild` recompila os dois conectores em staging;
`./scripts/prepare-sqlite.ps1 -ForceBuild` recompila apenas SQLite. O aceite
permanece separado da compilação: patches revisados e builds concluídos não
homologam todos os drivers, Linux ou AppServer. Veja
[integração tipada dos conectores e evidências](typed-sql-connectors.pt-BR.md).

HTTP aberto não exige SDK OpenSSL. HTTPS direto é um build opcional com
`HB_HTTP_TLS=1`, **hbssl**, SDK/runtime OpenSSL da arquitetura e
`HB_WITH_OPENSSL` indicando seu diretório de include. A configuração TLS
exige a biblioteca vinculada, certificado e chave privada; somente dispor
dos fontes Harbour não basta. HTTPS e Linux precisam de aceite próprio.
Veja [configuração/rotas HTTP](http.pt-BR.md).
Deixe HB_HTTP_TLS ausente no build HTTP padrão; outros valores não vazios falham.

## Seleção de compilador no Linux

O runner PowerShell do hb_compile fixado compila com Zig no Windows. No
Linux, o hbBridge usa o mesmo preparador de compatibilidade e compila o
Harbour fixado com GNU make e o compilador selecionado. A revisão atual
do hb_compile fornece os dois pontos de integração.

Instale PowerShell 7, Git, GNU make e os arquivos de desenvolvimento do
unixODBC no Linux. O perfil GCC também exige GCC e binutils. O Zig 0.16.0
gerenciado é o compilador padrão e gera a biblioteca estática Zig do produto
nos dois perfis. O `hbmk2` usa o perfil selecionado para compilar e vincular
o código C.

Para executar o bootstrap com GCC e selecioná-lo nos builds e testes
seguintes, execute os comandos na raiz do repositório, na mesma sessão do
PowerShell.

```powershell
pwsh ./scripts/bootstrap.ps1 -Compiler gcc
$env:HBBRIDGE_HARBOUR_COMPILER = 'gcc'
pwsh ./scripts/build-hbbridge.ps1
pwsh ./scripts/test-hbbridge.ps1
```

O bootstrap também aceita `HBBRIDGE_HARBOUR_COMPILER`. A opção explícita
`-Compiler` tem precedência. Para voltar ao Zig nos comandos seguintes,
remova a variável com `Remove-Item Env:HBBRIDGE_HARBOUR_COMPILER`. O Windows
usa Zig.

`scripts/toolchain.ps1` centraliza caminhos e versões. Build/teste/commit usam
seus `hbrun`, `hbmk2`, Zig e compilador. `-HbCompileRoot` e `-ZigPath` permitem
sobrescrita explícita para ferramentas externas mantidas; o padrão é próprio
do projeto. Alterações de compilador/PATH ficam restritas ao script e são
restauradas. O build não encerra servidores: `-OutputDirectory tmp/candidate`
gera um candidato em paralelo à instalação ativa.

## Banco de dados e Protheus

SQLite vem dos contribs selecionados. MSSQL usa SQLMIX/SDDODBC, gerenciador
ODBC e driver SQL Server da arquitetura do processo. A configuração do driver
e do DSN e as credenciais pertencem à instalação. No Linux, o build exige
arquivos de desenvolvimento unixODBC. Instale o gerenciador ODBC e o driver SQL
Server na implantação. O aceite somente de leitura usou o Microsoft ODBC Driver
18 com o executável nativo do Ubuntu WSL2 acessando SQL Server no Windows.
Configure a identidade Windows ou o Kerberos Linux para autenticação integrada,
ou um login SQL privado. Perfis MSSQL protegidos também exigem que a identidade
do serviço hbBridge tenha acesso à chave configurada em arquivo. Consulte o
[guia de credenciais](credentials.pt-BR.md) para validação da implantação e
migração e o [exemplo SQL](../examples/sql/README.pt-BR.md).

Compilar Protheus exige AppServer licenciado, includes, ambiente e RPO da
instalação. [build-totvs.cmd](../scripts/build-totvs.cmd) aceita argumentos ou
`HBBRIDGE_TOTVS_APPSERVER_DIR`, `HBBRIDGE_TOTVS_INCLUDES`,
`HBBRIDGE_TOTVS_ENV`. Caminhos de scripts de parada/início são opcionais e
explícitos. hbBridge não baixa nem presume instalação fixa TOTVS. Compile
`src/tlpp/` inteiro; classes renomeadas precisam ser recompiladas antes do
aceite do cliente atual.

Licenças acompanham os fontes das dependências. Exceções de link Harbour não
se aplicam automaticamente aos utilitários GPL; Zig e zlib mantêm seus termos.
A licença global do projeto permanece em [análise de procedência](licensing.pt-BR.md).

## Possíveis contribuições ao Harbour

Os patches gerenciados são artefatos de integração. Correções genéricas devem
ser propostas separadamente: enquadramento HTTP por bytes, flags binárias ODBC
e leitura variável/tratamento de falhas de leitura. APIs adicionais de
`Ready`, workers e corpo precisam de revisão própria de compatibilidade.
Helpers de timeout com nome hbBridge, capacidade inteira JSON e leitura
estrita de atributos são políticas do projeto; uma interface de timeout no
Harbour deve ser genérica. Evidências Windows/MSSQL atuais não homologam
outros drivers nem plataformas.

`SO_REUSEADDR` incondicional precisa de política separada por plataforma:
Windows pode permitir binds concorrentes com entrega indeterminada. Veja
a [semântica de sockets Microsoft](https://learn.microsoft.com/en-us/windows/win32/winsock/using-so-reuseaddr-and-so-exclusiveaddruse).
Preservar formato/avisos do projeto oficial e seguir o [processo de contribuição Harbour](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/README.md#how-to-participate).
A anotação registra candidatos; nenhuma contribuição foi enviada.
