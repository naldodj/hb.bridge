# Publicação e execução nativa de addons

[English](addon-publication.md) · [Pacote de exemplos](addon-bundle.pt-BR.md) · [Roadmap](../TODO.pt-BR.md)

## Publicar um HRB instalado

Instale HRBs confiáveis sob `AddonRoot`. Reinicie o hbBridge para aplicar
alterações no catálogo. Os addons executam com os privilégios do servidor.

Compile o pacote de exemplos com `pwsh ./scripts/build-hbbridge-addons.ps1`.
A seção a seguir publica a ação de turnover controlado:

```ini
[Addon/turnover]
Enabled=true
Version=1
Module=examples/hbbridgeaddons.hrb
Contract=bundle-action-v1
Action=turnover
```

`AddonRoot` é relativo ao arquivo de configuração. `Module` é o caminho
relativo de um `.hrb` sob essa raiz. Use um caminho direto, sem links
simbólicos ou junções. O nome lógico começa com uma letra ASCII minúscula
e contém até 64 letras ASCII minúsculas, dígitos, sublinhados ou hífens.
`Version` é um inteiro positivo e tem padrão 1. `Enabled` tem padrão `true`.

| Contrato | Parâmetros enviados ao HRB |
| --- | --- |
| `direct-v1` (padrão) | O valor de `params` da requisição. |
| `bundle-action-v1` | Um objeto com a ação configurada no servidor e os `params` da requisição. |

Informe `Action` apenas no contrato de pacote. A ação distingue maiúsculas de
minúsculas, começa com uma letra ASCII e contém até 64 letras ASCII, dígitos,
sublinhados ou hífens. O HRB define as ações que aceita. A configuração JSON
usa `addonModuleMode` e o objeto `addonCatalog` indexado pelo nome lógico.
Os campos de cada entrada são `module`, `version`, `enabled`, `contract`
e `action`.

## Guardar o catálogo em um INI próprio

Defina `AddonCatalogFile` no INI principal e mova as seções
`[Addon/name]` para o INI referenciado. Em JSON, use a string
`addonCatalogFile`.

```ini
[General]
AddonCatalogFile=hbbridge-addon.ini
```

Caminhos relativos do catálogo partem da pasta da configuração principal.
O INI próprio aceita `[Addon/name]`. As chaves opcionais de `[General]` são
`AddonRoot`, `AddonAllowedDirectories`, `AddonModuleMode`, `AddonCacheMaxBytes`
e `AddonCacheTTLms`. Um `AddonRoot` relativo parte da pasta do arquivo que o
define. Cada `Module` continua relativo a essa raiz. Veja o
[catálogo de exemplo](../config/examples/hbbridge-addon.ini).

Um arquivo ausente ou inválido reprova a validação de inicialização.
Combinar entradas no arquivo principal e um catálogo externo é erro.
Defina cada opção de addons em um dos arquivos. Os parâmetros de linha
de comando se aplicam à configuração efetiva. O catálogo é lido na
inicialização.

## Restringir os diretórios dos addons publicados

Defina `AddonAllowedDirectories` em `[General]` do INI principal ou do INI
dedicado. A chave opcional recebe diretórios separados por vírgula. Em
JSON, use o array `addonAllowedDirectories`.

```ini
[General]
AddonModuleMode=auto
AddonAllowedDirectories=examples,published/reports
```

Cada diretório é relativo a `AddonRoot` e cobre suas subpastas. Use as
mesmas regras de componentes portáveis dos módulos. O servidor normaliza
os separadores para `/` e compara componentes completos, distinguindo
maiúsculas de minúsculas. Por exemplo, `examples` permite
`examples/demo.hrb` e `examples/reports/demo.hrb`. Uma lista vazia admite
toda a raiz configurada.

A inicialização rejeita entradas do catálogo fora da lista, inclusive
as desabilitadas. Com uma lista preenchida, use `auto` ou `catalog`.
A execução então seleciona addons pelo nome, mesmo com catálogo vazio.
O `--config-info` informa `addonAllowedDirectoryCount`. A execução por
nome exige uma entrada publicada e a abertura verificada do artefato.

O administrador controla a configuração, os diretórios de instalação
e os HRBs publicados. O código publicado executa com os privilégios do
processo servidor. Cada handle HRB ativo usa símbolos locais. O Harbour
pode reutilizar valores STATIC inicializados após a descarga do módulo.
[Fixture de contrato](../tests/contract/hbbridge.services.test.hb)

## Descobrir e executar

`ADDON.List` retorna as entradas habilitadas com `name`, `version`, `contract`
e `available`. A disponibilidade indica que o servidor tem bytes de cache
válidos ou encontrou um arquivo legível e elegível. A carga e a execução
são verificadas na própria chamada.
A listagem omite caminhos e ações configuradas e não executa addons. Ambos os
serviços usam a permissão de canal `addon.execute`. O menu do Protheus pode
combinar os nomes e versões retornados com as permissões dos seus usuários.

Envie `name`, `params` e, se necessário, a `version` do addon para
`ADDON.Execute`. Em HTTP, envie o objeto interno no corpo de
`POST /api/v1/services/ADDON.Execute` com o token de serviço configurado.

```json
{"service":"ADDON.Execute","params":{"name":"turnover","version":1,"params":{"profile":"sqlite_demo","sql":"<SELECT confiável da fixture>","bindings":{}}}}
```

Uma entrada desconhecida ou desabilitada retorna `ADDON_NOT_PUBLISHED`. Uma
versão divergente retorna `ADDON_VERSION`. Um artefato ausente ou inelegível
retorna `ADDON_UNAVAILABLE`. Consulte a [fixture de turnover](turnover-addon.pt-BR.md)
para o contrato de parâmetros e SQL.

## Descrever o contrato do addon

Uma entrada publicada pode definir metadados públicos e requisitos de
execução. Os mesmos campos valem no catálogo embutido e no INI dedicado.

| Chave INI | Chave JSON | Regra |
| --- | --- | --- |
| `Description` | `description` | Linha opcional em UTF-8 com até 256 bytes. |
| `ParamsType` | `paramsType` | Tipo de entrada do chamador, com padrão `any`. Use `U` para nulo, `C` para string, `L` para lógico, `N` para número, `A` para array ou `H` para objeto. |
| `Dependencies` | `dependencies` | Nomes de serviços obrigatórios na versão 1. Use nomes separados por vírgula em INI e um array de strings em JSON. |
| `Permission` | `permission` | Uma permissão existente do canal, além do controle de acesso `addon.execute`. O padrão é `addon.execute`. |

As permissões aceitas são `addon.execute`, `service.call`, `core.call`,
`capabilities.read` e `admin.read`. O chamador precisa ter a permissão
configurada.

O catálogo de exemplo descreve o benchmark SQL com `ParamsType=H`,
`Dependencies=RPCRDD.Query` e `Permission=service.call`.
[Catálogo de exemplo](../config/examples/hbbridge-addon.ini)

`ADDON.List` inclui um objeto `metadata` nas entradas que o declaram. Ele
informa `paramsType`, `resultType` (sempre `H`), `dependencies`,
`permission` e `description` quando declarado. A listagem filtra as
entradas pelas permissões do chamador. `available` também exige que
cada dependência esteja registrada na versão 1 e disponível para o
canal. Um serviço SQL registrado ainda pode retornar erros de conexão
ou consulta quando for chamado. Use `ADDON.List` pelo `HBBridge.Call`
do NETIO, TCP do Protheus ou HTTP.

`ADDON.Execute` verifica a permissão adicional antes de carregar o HRB
e retorna `FORBIDDEN` quando falta autorização. O tipo de entrada
divergente retorna `INVALID_PARAMS`. Uma dependência ausente ou
indisponível para o canal retorna `ADDON_DEPENDENCY`. Em HTTP, os
códigos correspondem a 403, 400 e 503, respectivamente. Cada requisito
usa as permissões do chamador original. O servidor valida o tipo dos
`params` antes de o contrato do bundle acrescentar a ação configurada.

Entradas com tipo obrigatório, dependências ou permissão adicional
exigem o modo `auto` ou `catalog`. O modo `legacy` é inválido com esses
requisitos. Metadados descritivos e requisitos com valores padrão
são compatíveis com `legacy`.

## Migrar os chamadores atuais

| `AddonModuleMode` em `[General]` | Chamadas legadas com `module` |
| --- | --- |
| `auto` (padrão) | Permitidas com catálogo e lista de diretórios vazios. Entradas desabilitadas também contam. |
| `catalog` | Recusadas com `ADDON_MODULE_DISABLED`. |
| `legacy` | Permitidas junto das chamadas por nome durante a migração. |

Publique os nomes, passe `name` e `params` nos clientes e escolha `catalog`
quando todos usarem o registro. Chamadas legadas elegíveis preservam o
contrato existente para módulos `.hb`, `.prg` e `.hrb`.

## Cache dos bytes dos HRBs publicados

`AddonCacheMaxBytes` em `[General]` tem padrão `0`. Um inteiro positivo
define o limite de bytes de HRBs publicados retidos em memória, até o
limite `stringBytesMax` do runtime. `AddonCacheTTLms` tem padrão `1000`
e aceita inteiros de `1` a `2147483647`. Em JSON, use
`addonCacheMaxBytes` e `addonCacheTTLms`. Na linha de comando, use
`-addoncachemaxbytes` e `-addoncachettlms`.

O servidor compartilha os bytes entre chamadas TCP e HTTP e entre nomes
lógicos que apontam para o mesmo artefato. Cada chamada carrega e descarrega
seu próprio handle HRB. Chamadas legadas com `module` continuam lendo o
artefato a cada chamada. `ADDON.List` pode consultar uma entrada válida,
e `ADDON.Execute` preenche o cache.

O limite cobre os bytes dos artefatos retidos. Metadados do cache, leituras
em andamento e handles de chamadas usam memória adicional. Artefatos que
excedem o espaço disponível são executados sem ficar retidos. A leitura em
caso de falta no cache é serializada. A carga e a execução do HRB ocorrem
fora do bloqueio do cache.

## Substituir ou restaurar um HRB publicado

1. Compile e valide o HRB completo antes de publicar. Guarde uma cópia do
   artefato anterior e prepare o novo arquivo no mesmo sistema de arquivos.
2. Substitua o arquivo publicado no caminho atual em uma única operação.
   No Windows, uma leitura pode impedir a troca por instantes. Repita após
   o fechamento do arquivo.
3. Verifique uma chamada pelo nome publicado com o resultado esperado do
   novo HRB. Para reverter, publique o artefato anterior pelo mesmo processo
   e confira o resultado novamente.

Com o cache desligado, uma chamada que abrir o arquivo após a troca lê os
novos bytes. Com o cache ligado, o TTL de cada entrada começa ao fim da
leitura verificada. Uma leitura em andamento no momento da troca ainda pode
preencher o cache com os bytes anteriores até a entrada expirar. A primeira
execução após a expiração volta a ler o arquivo publicado. Se o arquivo
estiver ausente ou se a leitura ou a carga pela VM falhar, a execução retorna
`ADDON_UNAVAILABLE`. Uma falha na carga remove somente os bytes rejeitados
do cache, permitindo ler o arquivo reparado numa chamada seguinte.

A chamada em andamento mantém o handle original até concluir e descarregar
o módulo. Nome, caminho, `version` pública e permissões do catálogo vêm da
configuração lida na inicialização. Para alterá-los, pare e reinicie o servidor
com a configuração atualizada. Substitua no mesmo caminho quando a revisão
preservar o contrato publicado.

Addons confiáveis rodam no processo do servidor. A parada coordenada aguarda
o código em execução devolver o controle ao worker. Um processo separado
se justifica quando o addon exige contenção de falhas, privilégios próprios
ou um prazo máximo imposto independentemente da VM do Harbour.

O Harbour fixado pode reutilizar as variáveis `STATIC` do módulo em cargas
seguintes e omitir o `EXIT` em uma descarga posterior. Use estado local e
`BEGIN SEQUENCE`/`ALWAYS` no addon para liberar os recursos de cada chamada.

## Entrada de módulo do NETIO upstream

O utilitário NETIO fixado carrega um módulo RPC na inicialização com
`-rpc=<arquivo>`. Seu filtro `HBNETIOSRV_RPCMAIN` recebe um símbolo
resolvido pelo host, seguido dos argumentos nativos do NETIO. O
contrato de addons do hbBridge chama `Main` com JSON e contexto nativo
a cada execução. Veja a [prova de compatibilidade](validation/netio-rpc-modules.pt-BR.md)
para o ciclo de vida e os formatos aceitos.

## Análise da ideia de addon nativo

**Escopo pretendido:** caso addons nativos sejam adotados, eles devem funcionar
no Windows e no Linux sob os mesmos contratos lógicos de publicação e chamada.
O host pode usar mecanismos de carga e compilação específicos de cada plataforma
por trás desse contrato. Um protótipo apenas Windows seria uma etapa intermediária,
não a conclusão do recurso. Isso não altera o modelo atual de execução de HRBs.

Compilar funções Harbour via `-gc3` para C pode valer uma medição em trabalho
intensivo de CPU. A execução ainda usa operações da VM/runtime Harbour; não há
garantia de que toda expressão se torne aritmética nativa independente. No
[gerador C do Harbour fixado](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/src/compiler/gencc.c),
codeblocks ainda podem conter pcode. Um HRB compilado com `-gh` continua sendo
HRB; o `-gc3` do host não transforma as funções do HRB em nativas. Custos de SQL,
codificação, carregamento e transporte precisam ser medidos separadamente.

A ideia de DLL é plausível como prova de conceito, mas as premissas apresentadas
não demonstram uma implementação portátil:

- A [ponte `hbmaindllp` fixada](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/src/vm/maindllp/dllpcode.c)
  é específica do Windows; a observação se refere à ponte, não a uma limitação
  de plataforma do hbBridge. A [implementação de `hb_LibLoad` do Harbour](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/src/vm/dynlibhb.c)
  também possui um caminho com `dlopen` onde suportado. Esse caminho, por si só,
  não comprova que o addon nativo compartilha a VM pretendida com segurança. O
  Linux exige uma estratégia testada de vínculo e exportação de símbolos; macOS
  é uma avaliação futura separada.
- O projeto e o exemplo proposto têm contratos diferentes: o HRB atual recebe
  JSON e contexto nativo, enquanto o exemplo proposto recebe um hash. Um adaptador
  precisa preservar erros, posse de recursos e permissões.
- Um ponteiro `STATIC` no HRB não é um singleton confiável do processo no ciclo
  atual de carga e descarga. Primeiras cargas concorrentes, colisão global de
  símbolos, compatibilidade de ABI, classes retidas e chamadas ativas exigem
  tratamento explícito antes de manter biblioteca em cache ou descarregá-la.
- Os exemplos de `-ldflags=` da proposta não correspondem à opção de linha de
  comando/projeto do `hbmk2` fixado: a opção é `-ldflag=`. O significado e a
  disponibilidade das flags ainda exigem validação por linker e SO. `-static`,
  isoladamente, também não comprova um executável totalmente estático no sistema.
- Bibliotecas nativas executam dentro do processo do servidor como código
  confiável; exportar símbolos da VM não cria isolamento. A escolha entre
  `hb_DynCall`, símbolos Harbour diretos ou uma ABI C versionada depende da
  interface concreta; não se presume uma proibição geral ou garantia de segurança.

O [benchmark do WIP 006](validation/hrb-loader-benchmark.pt-BR.md) mede o
carregador atual e compara a leitura por chamada com bytes já em memória,
usando o mesmo HRB e um handle por invocação.

Antes de mudar o loader, medir resultados e contratos JSON equivalentes para o
HRB atual, um candidato que mantém em cache os **bytes** do HRB mas carrega um
handle separado por chamada, e um protótipo nativo. Medir separadamente carga
fria/aquecida, execução, SQL, serialização, memória e concorrência. Verificar
substituição de versão, recuperação de falhas, encerramento, posse de recursos e
compatibilidade entre plataformas. A [evolução do benchmark](benchmark-evolution.pt-BR.md)
já prevê comparações C/Zig. Adotar addon nativo somente se as medições e seu
ciclo de vida justificarem a complexidade adicional.

A prova de viabilidade por plataforma deve compilar e executar o mesmo pequeno
addon no Windows (`.dll`) e no Linux (`.so`, incluindo WSL como ambiente Linux
inicial), com a mesma identidade pública, entrada e resultado. Avaliar a ponte
para a VM no Windows e, no Linux, runtime Harbour compartilhado ou símbolos da VM
exportados pelo host; a escolha ainda não foi feita. Verificar que cada processo
usa a VM compatível pretendida, sem uma segunda runtime incompatível, e testar
concorrência, erros, ciclo de carga e troca de versões nos dois sistemas. Um build
bem-sucedido ou a existência de `dlopen`, isoladamente, não comprovam isso.
