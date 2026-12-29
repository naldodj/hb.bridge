# Configuração por arquivo e linha de comando

O hbBridge aceita INI e JSON. Ambos produzem o mesmo hash interno e passam
pela mesma validação de tipos, capacidades, portas, diretórios e perfis SQL.
O arquivo não precisa listar todos os campos: os omitidos usam os padrões
do produto. A precedência é **padrões < um arquivo INI/JSON < CLI**.

Use `-config` no executável ou `-Config` nos launchers:

```powershell
.\scripts\run-hbbridge.ps1 -Config config/examples/hbbridge.ini
.\examples\sql\run.ps1 -Config config/examples/sqlite.ini
```

JSON continua aceito pelos mesmos comandos, trocando o nome do arquivo.
O launcher mínimo também aceita `-Config`. `-Port` e `-MaxWorkers` só
sobrepõem o arquivo quando informados; seus padrões pertencem ao servidor.

## Arquivo padrão

Sem `-config`, o executável procura **`hbbridge.ini` na sua própria pasta**.
Para o produto canônico, essa pasta é `out/`. Se o arquivo não existir,
usa os padrões do produto e os argumentos CLI. Um arquivo encontrado e
inválido impede o início; não é ignorado. Um `-config` explícito seleciona
outro arquivo em vez de mesclar os dois. Nenhum arquivo é criado pelo leitor.

Os exemplos ficam em [config/examples](../config/examples):
[hbbridge.ini](../config/examples/hbbridge.ini),
[sqlite.ini](../config/examples/sqlite.ini) e
[mssql.ini](../config/examples/mssql.ini), além dos equivalentes JSON.
Ao instalar um INI em outra pasta, ajuste seus caminhos relativos.

## Seções INI

A organização por seções segue o estilo dos arquivos AppServer/DBAccess
locais analisados; as chaves descrevem recursos próprios do hbBridge.

| Seção | Chaves |
| --- | --- |
| `[General]` | `MaxWorkers`, `AddonCatalogFile`, `AddonRoot`, `AddonAllowedDirectories`, `AddonModuleMode`, `AddonCacheMaxBytes`, `AddonCacheTTLms` |
| `[Addon/name]` | `Module`, `Enabled`, `Version`, `Contract`, `Action` do addon publicado |
| `[Protheus]` | `Host`, `Port`, `MaxPayloadBytes`, `MaxWireBytes`, `ReadChunkBytes`, `TimeoutMs` |
| `[NETIO]` | `Host`, `Port`, `Root`, `Password`, `TimeoutMs` |
| `[Admin]` | `Host`, `Port`, `Password` |
| `[HTTP]` | `Enabled`, `Host`, `Port`, `ListenBacklog`, `SendTimeoutMs`, `Compression`, `CompressionMinBytes`, `CompressionLevel`, `Password`, `TLS`, `Certificate`, `PrivateKey` |
| `[SQL]` | `ODBCPooling` (`off` ou `driver`), política física de conexões do processo |
| `[SQL/profile_name]` | SQLite: `Driver`/`Database`; MSSQL: campos estruturados abaixo ou `Driver`/`ConnectionString` |
| `[Credential/name]` | `User`, `KeyId`, `Password` cifrado para perfil SQL estruturado |
| `[Key/name]` | `Provider=file`, `Location` para a chave binária separada |

O catálogo define os nomes usados em `ADDON.Execute` e exibidos por
`ADDON.List`. Veja a [publicação de addons](addon-publication.pt-BR.md).
Defina `AddonCatalogFile` para carregar um INI de addons na inicialização.
`--config-info` informa `addonCatalogExternal` e `addonCatalogEntries`.

Exemplo mínimo para o teste SQLite:

```ini
[Protheus]
Host=0.0.0.0
Port=1512

[SQL/sqlite_demo]
Driver=sqlite
Database=:memory:
```

NETIO mantém seus padrões `0.0.0.0:2941`; admin permanece desativada sem
senha. Os perfis são os mesmos consumidos por `RPCRDD.Query`. Para MSSQL:

```ini
[SQL/mssql_demo]
Driver=mssql
DSN=hbBridgeMSSQL
Authentication=integrated
Encrypt=mandatory
TrustServerCertificate=false
```

Um INI com perfil MSSQL habilita o serviço, mas a consulta exige DSN/driver
ODBC disponíveis ao processo. O teste Protheus deve informar o perfil:

```powershell
.\examples\sql\run.ps1 -Config config/examples/mssql.ini -Profile mssql_demo
```

## Perfis MSSQL

Recompile o hbBridge antes de usar os campos MSSQL estruturados. Credenciais em
texto aberto são normalizadas para uma string ODBC; referências protegidas são
resolvidas apenas na tentativa de conexão. Escolha destino e autenticação:

| Chave INI | Chave JSON | Significado |
| --- | --- | --- |
| `Driver` | `driver` | `mssql`. |
| `DSN` | `dsn` | DSN ODBC existente; exclui `ODBCDriver` e `Server`. |
| `ODBCDriver` | `odbcDriver` | Nome do driver instalado; obrigatório com `Server` e `Database` quando não há DSN. |
| `Server` | `server` | Endpoint SQL Server, como `localhost,1433`; exige `ODBCDriver` e `Database`. |
| `Database` | `database` | Obrigatório sem DSN; opcional com DSN para substituir seu banco. |
| `Authentication` | `authentication` | Obrigatório: `sql` ou `integrated`. São modos do hbBridge. |
| `Username` | `username` | Login SQL não vazio com `Authentication=sql`, quando `Credential` é omitido. |
| `Password` | `password` | Senha SQL não vazia com `Authentication=sql`, quando `Credential` é omitido. |
| `Credential` | `credential` | Alternativa a `Username`/`Password`; identifica uma credencial SQL protegida. |
| `Encrypt` | `encrypt` | Opcional: `optional`, `mandatory`, `strict`, mapeados para ODBC `No`, `Yes`, `Strict`. A omissão mantém o padrão do driver. |
| `TrustServerCertificate` | `trustServerCertificate` | Booleano opcional: INI `true`/`false`, JSON `true`/`false`. |
| `LoginTimeoutSeconds` | `loginTimeoutSeconds` | Segundos inteiros não negativos, opcionais, para login ODBC nativo; a omissão mantém o padrão do driver e `0` explícito desativa esse timeout. |
| `QueryTimeoutSeconds` | `queryTimeoutSeconds` | Segundos inteiros não negativos, opcionais, para cada instrução ODBC nativa, incluindo a contagem separada da página; a omissão mantém o padrão do driver e `0` explícito desativa esse timeout. |

`Authentication=integrated` omite completamente `Username`, `Password` e `Credential`;
campos de credenciais são rejeitados mesmo vazios. Usa a identidade do processo
hbBridge no Windows. No Linux exige Kerberos configurado e credenciais de
serviço válidas. Veja o [guia Microsoft de autenticação integrada](https://learn.microsoft.com/en-us/sql/connect/odbc/linux-mac/using-integrated-authentication?view=sql-server-ver17).

Para autenticação SQL em texto aberto, preencha login e senha existentes em arquivo privado
fora do Git. O exemplo usa DSN com banco explícito; substitua os dois
placeholders de credenciais antes de ativar o perfil:

```ini
[SQL/MSSQL/pData]
Driver=mssql
DSN=pData
Database=pData
Authentication=sql
Username=<SQL_LOGIN>
Password=<SQL_PASSWORD>
Encrypt=mandatory
TrustServerCertificate=false
```

Para conectar sem DSN, substitua `DSN=pData` pelas duas linhas abaixo e
mantenha `Database=pData`, autenticação e demais opções:

```ini
ODBCDriver=ODBC Driver 18 for SQL Server
Server=localhost,1433
```

Não acrescente chaves ODBC nem aspas aos valores desses campos. O construtor
envolve driver/servidor/banco/login/senha em chaves e escapa `}` como `}}`,
preservando `;`, `#` e `=` internos. Nomes de DSN são validados e emitidos sem
chaves para a busca pelo Driver Manager; enums de autenticação/TLS usam valores
ODBC fixos. DSN não pode conter `\[]{}(),;?*=!@`, caracteres de controle ou
espaços externos. NUL e quebras de linha são rejeitados nos campos da conexão.
O INI remove espaços/tabs externos e não possui sintaxe de valores entre aspas,
inclusive para senhas.

Para instalações, os exemplos públicos usam `Encrypt=mandatory` e
`TrustServerCertificate=false`. Um perfil de desenvolvimento local pode
escolher explicitamente `Encrypt=optional` quando necessário ao seu ambiente;
o hbBridge nunca tenta novamente reduzindo criptografia ou validação do
certificado. O suporte do driver/servidor determina o uso de `strict`. Veja as
[opções de criptografia Microsoft](https://learn.microsoft.com/en-us/sql/connect/odbc/dsn-connection-string-attribute?view=sql-server-ver17#encrypt).

`Driver=mssql` com `ConnectionString` (`connectionString` no JSON) continua
aceito sem alteração. Pode incluir os dois campos de timeout acima, que são
atributos nativos em vez de partes da string de conexão. Não pode ser combinado
com campos estruturados da conexão, incluindo autenticação, banco ou
criptografia. Guarde strings com credenciais
no mesmo arquivo privado da instalação. Campos estruturados também podem
referenciar uma credencial cifrada conforme descrito adiante.

<a id="native-mssql-timeouts"></a>

### Timeouts nativos MSSQL

Essas opções pertencem ao perfil SQL do servidor, não à seção `[hbBridge]`
do INI do cliente AppServer. Funcionam com DSN, conexão estruturada sem DSN
ou `ConnectionString` privada. Por exemplo, acrescente estas linhas opcionais
à seção `[SQL/profile_name]` escolhida:

```ini
LoginTimeoutSeconds=5
QueryTimeoutSeconds=30
```

Omita cada chave para deixar seu atributo nativo intacto. Zero desativa
explicitamente aquele timeout e difere da omissão. O INI usa inteiros decimais
canônicos e o JSON usa inteiros numéricos. Valores negativos, fracionários,
texto, nulo, booleanos e fora da faixa são rejeitados. O validador C compartilhado
usa a capacidade nativa ODBC: login cabe em `SQLUINTEGER` (`0` a `4294967295`);
consulta cabe em `SQLULEN`, limitado aos inteiros exatos do JSON
(`9007199254740991` em build de 64 bits, `4294967295` em build de 32 bits).
São limites de representação, sem garantir que cada driver aceite toda a faixa.

O conector SDDODBC gerenciado define `SQL_ATTR_LOGIN_TIMEOUT` antes de conectar
e lê seu valor tanto antes quanto depois da conexão. Cada instrução recebe
`SQL_ATTR_QUERY_TIMEOUT` antes de executar e tem seu valor lido de volta.
Se a definição ou leitura de um atributo explícito falhar, ou o driver
substituir seu valor, a conexão/instrução falha e seus handles são liberados.
Não continua silenciosamente com outro timeout. As verificações seguem os
[atributos de conexão](https://learn.microsoft.com/en-us/sql/odbc/reference/syntax/sqlsetconnectattr-function?view=sql-server-ver17),
a [leitura dos atributos](https://learn.microsoft.com/en-us/sql/odbc/reference/syntax/sqlgetconnectattr-function?view=sql-server-ver17)
e os [atributos de instrução](https://learn.microsoft.com/en-us/sql/odbc/reference/syntax/sqlsetstmtattr-function?view=sql-server-ver17)
nativos.

O driver aplica esses limites nativos. Uma consulta paginada e seu `COUNT`
separado têm, cada um, seu próprio timeout de instrução; conexão, espera pelo
mutex SQL, materialização, serialização e transporte não formam um único prazo.
`TimeoutMs` TCP, timeout NETIO e timeout do cliente HTTP continuam separados.
A desconexão do cliente não comprova cancelamento no servidor. Esta implementação
não oferece API explícita de cancelamento nem prazo SQL para a requisição inteira.
SQLite rejeita essas chaves exclusivas do MSSQL.

Após recompilar, valide o arquivo privado preenchido sem abrir SQL:

```powershell
./out/hbbridge.exe --config-info "-config=C:/tmp/hbBridge.ini"
```

Mantenha comentado um template de autenticação SQL ainda incompleto:
`Username`/`Password` vazios em perfil ativo impedem a validação. Depois de
preencher e ativar o perfil, execute explicitamente o aceite nativo dedicado:

```powershell
./scripts/test-hbbridge-mssql.ps1 -Config C:/tmp/hbBridge.ini -Profile MSSQL/pData
```

O runner compila em diretório temporário isolado e usa o núcleo compartilhado
de consultas sem iniciar listeners. Configuração ausente/inválida, tipo de
perfil incorreto ou conexão indisponível retornam status de pré-requisito
`2`; não homologam MSSQL. Veja o [exemplo SQL](../examples/sql/README.pt-BR.md).

Em 2026-10-08, a rota nativa passou em **92 checks, zero falhas e nenhum skip**
com SQL Server `16.0.1200.5`, banco `pData`, ODBC Driver `18.6.2.1`, Windows x64
e Harbour `UTF8EX`, usando o perfil privado `MSSQL/pData` com autenticação SQL.
Separadamente, execuções manuais no AppServer passaram nos **29 checks TCP
de cada backend**, MSSQL e SQLite. Mais tarde no mesmo dia, execuções
manuais de `U_HBBridgeHTTPTestMSSQL()` e
`U_HBBridgeHTTPTestSQLite()` passaram nos **13 checks HTTP cada**, threads
25976 e 9916. Seus padrões de conveniência selecionam `MSSQL/pData` e
`sqlite_demo` sem alterar os padrões do cliente genérico. Identidades
integrada/de serviço, HTTPS, Linux e cenários ampliados de tipos
permanecem pendentes; veja [homologação](acceptance.pt-BR.md).

Em 2026-10-14, a suíte dedicada de falhas MSSQL reais passou em **46 checks,
zero falhas**, cobrindo envelopes de falha e recuperação local/NETIO/TCP/HTTP,
além do timeout nativo de uma instrução com atraso. Execute explicitamente
com driver instalado na arquitetura do processo hbBridge:

```powershell
./scripts/test-hbbridge-mssql.ps1 -Config C:/tmp/hbBridge.ini -Profile MSSQL/pData -Failures -FailureODBCDriver "ODBC Driver 18 for SQL Server"
```

A mesma fixture M06 passou depois na execução local AppServer por CLI com
**38 checks TCP e 51 HTTP, zero falhas**, após recompilar os 30 fontes TLPP.
Esses resultados Windows cobrem os casos escolhidos de falha/recuperação;
outros drivers e Linux mantêm aceite separado. Veja as
[evidências e o escopo da execução](acceptance.pt-BR.md#sql-native-timeouts-and-appserver-recovery-on-2026-10-14).

O build prepara o [patch SDDODBC](../config/patches/sddodbc.patch) revisado sem
alterar o fonte upstream fixado. Ele trata `SQL_NO_TOTAL` por leitura
incremental, usa a flag de campo binário e combina pares substitutos UTF-16
ao produzir UTF-8. Também implementa os atributos opcionais de timeout nativo
acima. A fixture nativa cobre texto/binário longos, NULs embutidos,
valores vazios e NULLs. Os chunks de transferência não impõem teto de payload
da aplicação; memória do runtime e capacidades nativas do driver continuam valendo.

## Regras de leitura

Seções e chaves INI ignoram maiúsculas/minúsculas; o nome do perfil SQL mantém
sua caixa, como no JSON. Valores INI de `Driver`, `Authentication` e `Encrypt`
são normalizados para minúsculas; booleanos ignoram caixa. JSON exige enums
exatos em minúsculas e booleanos nativos.
Use `chave=valor`, sem aspas adicionais. Espaços/tabs externos são removidos;
os internos permanecem. JSON preserva espaços na senha; no INI, a remoção
das extremidades também vale para senhas. Os demais campos de texto
estruturados devem conter algo além de espaços. Números são decimais
canônicos e devem respeitar
a validação compartilhada. Senhas de listeners vazias mantêm o comportamento
padrão/desativado. Perfil MSSQL ativo com autenticação SQL exige credenciais
não vazias.

Comentários começam por `;` ou `#` no início da linha, após espaços.
Não há comentários inline: o texto após o primeiro `=` permanece inteiro,
incluindo `;`, `#` e outros `=`, necessários a strings ODBC e senhas.
São aceitos UTF-8 com BOM opcional, LF e CRLF.

Chaves/seções desconhecidas, repetições, linhas incompletas e `include`
são rejeitados com indicação da linha. O adaptador é estrito porque
`hb_iniReadStr` do Harbour remove comentários `#` inline, lê includes e
tolera certas linhas inválidas/repetições; essas regras não preservariam
todas as strings de conexão esperadas aqui.

Diretórios e arquivos SQLite relativos informados no arquivo são resolvidos
pela pasta desse arquivo. Diretórios relativos na CLI e padrões omitidos
continuam relativos ao diretório de trabalho; os launchers posicionam esse
diretório na raiz do projeto.

## Verificar antes de iniciar

```powershell
.\out\hbbridge.exe --config-info "-config=config/examples/sqlite.ini"
```

Esse comando valida a configuração e retorna metadados JSON de host/porta,
workers e nomes/drivers dos perfis. Não inicia listeners, não abre bancos nem
cria diretórios. Não imprime senhas, strings de conexão ou caminhos de dados.
Ele verifica o arquivo selecionado, não a configuração de um processo ativo.
O launcher SQL usa esse comando para INI, evitando outra implementação do
parser em PowerShell. Para JSON, a preparação anterior permanece compatível.
Em PowerShell, passe o argumento nativo `"-config=..."` entre aspas para
preservar caminhos com `/` e extensão. Os launchers já fazem isso.

INI não altera os limites: payload/rede padrão zero, buffer e prazos
operacionais seguem as mesmas regras do [Marco 2](milestone2-framing.pt-BR.md).
Os arquivos de configuração não implementam criptografia nesta etapa.

## Listener HTTP

`[HTTP]` é opcional e desativado por padrão, com bind em loopback
`127.0.0.1:8080`. Ative-o explicitamente com senha de serviço própria;
admin usa o adminPassword existente e precisa de senha diferente. JSON
usa as chaves `http*` equivalentes. HTTPS exige build hbssl/OpenSSL,
certificado e chave privada. Rotas, autorização, comportamento HTTP nativo
e dependências de build estão no [guia HTTP](http.pt-BR.md).

O campo opcional `[HTTP] ListenBacklog`, JSON `httpListenBacklog` ou CLI
`-httplistenbacklog=<valor>` configura a fila nativa de conexões aguardando
aceitação. A omissão usa `SOMAXCONN` da plataforma de compilação; no Windows,
solicita ao provedor de sockets uma fila máxima razoável. Valores explícitos
precisam ser inteiros positivos dentro da faixa nativa de `int` em C. O sistema
operacional pode ajustar o tamanho solicitado; a configuração não pré-aloca
essa quantidade de workers nem altera `MaxWorkers`. Uma fila de conexões
pendentes cheia pode recusar a conexão antes de o hbBridge retornar um status
HTTP. Veja o [contrato nativo do Windows](https://learn.microsoft.com/pt-br/windows/win32/api/winsock2/nf-winsock2-listen).
`--config-info` inclui o `httpListenBacklog` solicitado, sem indicar o tamanho
efetivo observado da fila no sistema operacional.

## Pooling físico ODBC

A opção hbBridge `[SQL] ODBCPooling=driver`, JSON `sqlODBCPooling: "driver"`
ou CLI `-odbcpooling=driver` solicita reuso físico pelo gerenciador ODBC
nativo. O padrão `off` mantém o comportamento atual. Pertence ao
**hbbridge.ini**, não à seção do cliente no AppServer. Aliases e credenciais
SQL continuam em suas seções `[SQL/alias]`.

A política pertence ao processo e deve ser escolhida antes da primeira
conexão ODBC. Alterá-la depois exige reiniciar hbBridge; reiniciar somente um
listener não muda a política. Ler configuração ou usar `--config-info` não
ativa pooling. Modos/capacidades indisponíveis falham visivelmente. A primeira
homologação contempla Windows com gerenciador/driver ODBC 3.8; Linux mantém
`off` até validar execução e isolamento de sessão.

Conexões lógicas RDDSQL continuam pertencendo à chamada e são desconectadas
depois do fechamento das suas áreas. Sessões físicas podem permanecer no
gerenciador depois disso. Permanecem mutex SQL, contrato query/página/contagem
e duração do SQLite. `driver` significa `SQL_CP_ONE_PER_DRIVER`, sem indicar
`SQL_CP_DRIVER_AWARE`, pool por tenant Protheus ou execução SQL paralela.

A referência de ambiente nativo permanece entre chamadas lógicas e é liberada
ao sair do processo; expiração de conexões físicas ociosas segue a política
do gerenciador. `HBBridgeODBCPoolingInfo()` distingue modo solicitado, primeira
utilização, suporte do build e retenção desse ambiente próprio. Essas flags
sozinhas não comprovam reuso. O matching preserva opções/identidade; reset,
isolamento de transação/temporárias/SET e reuso físico no Windows têm
[evidências próprias](acceptance.pt-BR.md#odbc-physical-reuse-on-2026-10-15). Veja a
[análise de reuso](sql-connections.pt-BR.md) e o
[contrato ODBC nativo](https://learn.microsoft.com/en-us/sql/odbc/reference/develop-app/driver-manager-connection-pooling?view=sql-server-ver17).

## Cliente Protheus no INI do AppServer

Adicione a seção abaixo ao arquivo usado pelo AppServer. O
[template](../config/examples/protheus-appserver.ini) contém essa mesma seção.

```ini
[hbBridge]
Host=127.0.0.1
Port=1512
TimeoutMs=30000
MaxPayloadBytes=0
MaxWireBytes=0
ReadChunkBytes=65536
; Padrão opcional da instalação; cada consulta pode escolher outro alias.
SQLProfile=
HTTPURL=http://127.0.0.1:8080
HTTPToken=
HTTPTimeoutSeconds=30
HTTPAcceptEncoding=gzip
```

`Host`/`Port` indicam o endpoint Protheus do servidor hbBridge. Use seu IP
ou DNS; `0.0.0.0` serve ao bind do servidor, não é destino do cliente.
`SQLProfile` seleciona um alias declarado no INI/JSON do hbBridge; a conexão
ODBC e as credenciais do banco permanecem naquele servidor.
É opcional e vazio por padrão. Cada consulta/dataset pode informar outro
alias, como `MSSQL/pData`; `sqlite_demo` pertence somente ao exemplo SQLite.
Sem perfil explícito nem configuração, o teste retorna `PROFILE_REQUIRED`
antes do acesso à rede. Aliases são opacos e preservam maiúsculas/minúsculas;
não resolvem tenant, empresa, filial/xFilial ou tabelas físicas do Protheus.
Veja [arquitetura](architecture.pt-BR.md).

`TimeoutMs` mantém o prazo positivo do cliente. Payload/rede em `0` não
acrescentam tetos de aplicação; valores positivos ativam políticas locais.
`ReadChunkBytes` dimensiona uma chamada de socket, respeitando a capacidade
nativa de inteiro assinado de 32 bits. `MAXSTRINGSIZE` e a memória do AppServer
continuam condicionando a transferência; descoberta/negociação e blocos
ainda serão implementados. Nenhum valor é derivado automaticamente de
`MAXSTRINGSIZE` nesta entrega.

`HBBridgeHTTPClient` lê separadamente `HTTPURL`, o `HTTPToken` obrigatório e
`HTTPTimeoutSeconds` (inteiro positivo, padrão 30 segundos).
`HTTPAcceptEncoding` assume `gzip`; `identity` desativa a solicitação de
compressão. O quarto argumento explícito do construtor o sobrepõe. O cliente
expande gzip com validação nativa antes do parsing JSON; JSON já expandido
não é descompactado novamente. Veja [a política HTTP](http.pt-BR.md#compressão-de-respostas).
O token coincide
com `[HTTP] Password` no servidor; não é credencial de banco/administração.
Argumentos omitidos leem o INI ativo; argumentos explícitos prevalecem.
O timeout HTTP nativo difere de `TimeoutMs` TCP; não aplica frame TCP, gzip
nem budgets do socket. Veja o [exemplo TLPP](../examples/http/README.pt-BR.md).

A classe estática [HBBridgeConfig](../src/tlpp/hbbridge.config.tlpp), no namespace
`HBBridge.Client`, usa `GetSrvIniName()` para selecionar inclusive um nome
de INI customizado e `GetPvProfString()` para ler a seção. A seleção nativa
do arquivo é descrita no [TDN](https://tdn.totvs.com/display/tec/GetSrvIniName).
A precedência cliente é **padrões < seção INI < argumentos explícitos**;
seção/chaves ausentes mantêm os padrões. Números inválidos, portas fora da
faixa e valores obrigatórios vazios são recusados com `INVALID_CONFIGURATION` antes de
abrir o socket. Um argumento explícito válido pode substituir um valor INI
inválido da mesma chave.

```tlpp
// Uses [hbBridge] from the INI of this AppServer.
oClient := HBBridge.Client.HBBridgeClient():New()
// Overrides Host/Port; the other settings still come from the INI.
oClient := HBBridge.Client.HBBridgeClient():New("bridge.example.local", 1512)
```

Cada novo cliente guarda uma cópia dos valores lidos; objetos existentes
mantêm sua configuração. Os testes `U_HBBridgeConnectionTest()` e
`U_HBBridgeQueryTest()` sem argumentos seguem a seção, incluindo o alias
SQL. `U_HBBridgeConfigTest()` verifica resolução/precedência e erros sem
executar SQL. O launcher do servidor não altera o INI do AppServer.

A seção foi acrescentada ao `appserver.ini` local com cópia anterior em
`tmp`, preservando os bytes já existentes. A compilação via
`scripts/build-totvs.cmd` não começou porque a parada dos processos TOTVS
falhou naquela tentativa automatizada local. Posteriormente, resultados
manuais AppServer registrados na sessão de 2026-10-04 indicaram sucesso nos
três testes: configuração com 13 checks verdadeiros, incluindo
`activeAppServerIni`; relógio Windows/Health/ADDON/Echo;
e SQLite paginado com 29 checks verdadeiros. O aceite da configuração
cliente está registrado em [homologação](acceptance.pt-BR.md).

Não foram informados argumentos da chamada, valores efetivos de Host/Port,
horário/thread, hash dos artefatos nem log de compilação dessa rodada.
O check do INI ativo confirma a leitura válida; destino diferente dos
padrões e chamada sem argumentos precisam ser identificados em rodada
própria. As 412 verificações Harbour daquela rodada permanecem um resultado
independente. A validação gerenciada posterior teve 416 checks em 2026-10-04;
esse resultado permanece separado do aceite AppServer.

A recompilação manual relatada após a migração para `.hb` e o log AppServer
fornecido de 2026-10-07 (horários de São Paulo) aceitam as classes TLPP
renomeadas e os 16 checks de configuração revisados às 16:14:06, thread 30596,
incluindo `explicitProfile`, `noForcedProfile` e `invalidProfile`.
Query às 16:13:33, thread 27136, reconfirmou os 29 checks com
`profile=sqlite_demo`; Connection às 16:14:31, thread 27084, reconfirmou
relógio/Health/ADDON e os dois Echo exatos de 200.000 bytes. HTTP às
16:15:03–16:15:04, thread 25456, passou nos 13 checks em um segundo,
sem identificar o backend SQL. A execução manual fornece horários/threads,
mas não log real do compilador, hashes, argumentos ou Host/Port efetivos.
Esses resultados AppServer provêm de execuções manuais, separadas da validação
automatizada local. Os resultados MSSQL nativos e TCP/HTTP manuais no AppServer
posteriores, de 2026-10-08, estão registrados acima e em
[homologação](acceptance.pt-BR.md). Destino alternativo
com argumentos omitidos, Linux e falhas/relógio/tipos ampliados permanecem pendentes.

## Armazenamento portável de credenciais

**Comportamento atual:** INI/JSON aceitam campos MSSQL estruturados com referência
de credencial cifrada, usuário/senha em texto aberto ou string de conexão ODBC.
A autenticação integrada usa a identidade do processo servidor. O AppServer
usa `SQLProfile` para selecionar o perfil. O [contrato de credenciais](credentials.pt-BR.md#contrato-de-credencial-sql-estruturada)
define as configurações do perfil protegido e da chave em arquivo. Para
usar uma chave existente em mais de um perfil, siga o
[roteiro de configuração e teste](credentials.pt-BR.md#configurar-perfis-mssql-protegidos).

Essa separação do banco não elimina outros segredos cliente: `HTTPToken` no
AppServer também está em texto aberto. O mesmo desenho de provedores deve
abranger credenciais NETIO/admin/HTTP no hbBridge e as credenciais dos clientes,
com chaves provisionadas separadamente. Veja o [inventário](credentials.pt-BR.md).

**Arquitetura:** manter campos públicos do perfil e um envelope
versionado de senha cifrada em INI/JSON, com chave mestra fora desse arquivo
e do repositório. Uma abstração de provedor de chaves admite arquivo externo
protegido no Windows/Linux e provedores opcionais de ambiente/cofre/SO.
Usar criptografia autenticada de biblioteca existente e auditada, com versão,
salt/nonce, tag de autenticação e identidade explícita da chave. Chaves fixas
embutidas e ofuscação reversível não protegem senhas. O desenho usa credenciais
SQL estáveis: na instalação Protheus de referência, mudanças de senha de
banco são raras e exigem coordenação manual ODBC/DBAccess. OpenBao KV v2 opcional
armazenaria com segurança a credencial instalada e permitiria sua leitura.
OpenBao, mecanismo de segredos de banco, credenciais dinâmicas e plugin MSSQL
não são pré-requisitos do provedor inicial nem do aceite MSSQL atual.

A CLI local cria a chave em arquivo com `--credential-create-key --key=<caminho>`.
`--credential-create` usa uma chave existente para gerar o envelope de senha
e pode gravar a credencial no INI com `--write`. Para testar a conexão de um
perfil protegido, use `--credential-test --config=<arquivo.ini-ou-json> --profile=<alias>`.
Durante manutenção offline, `--credential-update --config=<caminho-absoluto-ini>
--profile=<alias>` lê a nova senha no terminal local e substitui a senha cifrada
existente no INI. Mudanças da senha no banco e atualizações do ODBC/DBAccess
continuam sendo operações administrativas separadas. A atualização admite NTFS
local com unidade mapeada diretamente no Windows e sistemas de arquivos locais
compatíveis da família ext no Linux. Cada plataforma aplica verificações de
caminho, metadados e permissões. Para validação da implantação sob a identidade
do serviço, migração, reversão e recuperação de atualizações, consulte o
[guia de credenciais](credentials.pt-BR.md).

Remoção de credenciais, troca opcional da chave mestra e interface
gráfica de administração continuam previstas. O provedor OpenBao opcional ainda
requer provisionamento inicial protegido da autenticação, validação da CA e do
nome do host, prazos e comportamento definido para renovação e falhas. O
Gerenciador de Credenciais do Windows é um candidato a provedor opcional.
Configure explicitamente a credencial SQL própria do hbBridge no perfil.
Veja o [TODO](../TODO.pt-BR.md).
