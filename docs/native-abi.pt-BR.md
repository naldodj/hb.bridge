# ABI C nativa v1

[English](native-abi.md) · [Arquitetura](architecture.pt-BR.md) · [Cabeçalho](../includes/hbbridge.native.abi.h)

## Toolchain e linguagem de implementação

O toolchain Zig fixado gera a biblioteca estática `hbbridge_zig` com
`zig build`. O perfil gerenciado do Windows também usa Zig para compilar e
vincular o C gerado pelo Harbour e os adaptadores C. No Linux, `hbmk2` pode
usar o perfil GCC gerenciado enquanto Zig compila a biblioteca Zig. Veja as
[dependências de compilação](dependencies.pt-BR.md#seleção-de-compilador-no-linux).

Zig implementa o codec binary64 na biblioteca estática. O adaptador C do
Harbour converte valores da VM e chama o codec pela convenção de chamada C
da plataforma. Chamadores C e C++ com alvo compatível usam o mesmo cabeçalho
e ABI. A versão abrange esses símbolos nativos. Os contratos dos serviços e
o enquadramento `HBBRIDGE/1` têm versões próprias. [Interoperabilidade C no Zig](https://ziglang.org/documentation/0.16.0/#Exporting-a-C-Library).

## Vinculação estática e módulos nativos

O build gerenciado instala `zig-out/lib/hbbridge_zig.a` no Windows e
`zig-out/lib/libhbbridge_zig.a` no Linux. O arquivo Windows contém objetos
COFF. Os dois caminhos usam a extensão `.a`, que o `hbmk2` aceita para
arquivos estáticos explícitos. Os nomes distinguem as saídas de Windows
e Linux. `hbbridge.hbm` vincula o arquivo pelo caminho exato. Os launchers
independentes usam o mesmo nome dentro do prefixo Zig selecionado.
[Build Zig](../build.zig) · [Entradas do linker](../hbbridge.hbm).

O arquivo estático é usado na vinculação. O executável pode depender de
bibliotecas da plataforma, inclusive do gerenciador ODBC. Um módulo
nativo dinâmico exige uma necessidade concreta de atualização independente,
uma interface versionada com propriedade explícita e um ciclo coordenado
de carga e descarga. A integração com o Harbour deve usar a VM compatível
do host e ser validada no Windows e no Linux. Um processo separado cabe
quando há uma necessidade específica de isolamento. [Análise de addon nativo](addon-publication.pt-BR.md#análise-da-ideia-de-addon-nativo).

## Interface e propriedade dos resultados

O cabeçalho declara `HBBRIDGE_NATIVE_ABI_VERSION` e os símbolos versionados.
Mudanças incompatíveis exigem uma nova versão e novos símbolos.
`HBBridgeNativeStatus` é um inteiro de 32 bits com sinal. Comprimentos e
capacidades são `size_t` no C e `usize` no Zig. O codec numérico usa
`double` de C nos alvos IEEE 754 binary64 suportados.

| Função | Resultado em caso de sucesso |
| --- | --- |
| `HBBridgeNumberFormatV1` | Grava notação científica ASCII com a menor mantissa que preserva o valor na reconversão e informa seu tamanho em bytes por `written`. O buffer pode ter a capacidade exata. A função grava os bytes do valor, sem terminador NUL. `HBBRIDGE_NATIVE_NUMBER_BUFFER_V1` comporta qualquer valor aceito. |
| `HBBridgeNumberParseV1` | Lê o intervalo fornecido e grava um binary64 finito, preservando o zero com sinal. O chamador fornece o token numérico. O adaptador JSON verifica a gramática numérica de JSON antes de chamar a função. |

No codec numérico, o chamador possui as áreas de entrada e de saída e fornece
intervalos legíveis ou graváveis para os tamanhos informados. Buffers de bytes
usam alinhamento de um byte. As saídas `size_t *` e `double *` exigem
alinhamento nativo. O buffer de destino ocupa uma área distinta de `written`,
e `value` fica fora do intervalo de entrada. A entrada é emprestada ao codec
pelo tempo da chamada. As
saídas valem enquanto a memória do chamador estiver viva e podem ser usadas
após o retorno. O codec deixa os ponteiros e as alocações sob propriedade do
chamador, dispensando uma função de liberação pela ABI.

## Buffers em bytes do Health

`HBBridgeZigDispatchV1` recebe um ponteiro de entrada e o comprimento em bytes.
Uma entrada nula representa um intervalo vazio quando o comprimento é zero.
Um intervalo não vazio exige um ponteiro legível válido. O chamador fornece
áreas separadas e alinhadas para o ponteiro de resultado e o comprimento
`size_t`. Argumentos inválidos preservam as duas saídas.

O Health devolve seu JSON como um intervalo emprestado e imutável de bytes
com validade durante toda a vida do processo no build estático. O comprimento
cobre os bytes do conteúdo. O chamador pode ler o resultado após o retorno e
entre chamadas concorrentes. Zig usa a entrada pelo tempo da chamada. O
resultado dispensa liberação.

O adaptador `ZigEngineDispatch` usa os bytes da string Harbour durante a
chamada nativa. Ele confere o comprimento do resultado contra o menor de
`HB_SIZE_MAX - 1` e `HB_VMLONG_MAX` antes de copiar exatamente essa quantidade
de bytes para uma string gerenciada pelo Harbour. Um resultado não nulo de
comprimento zero retorna uma string vazia. Uma falha nativa, um resultado nulo ou um comprimento
fora do limite da VM retornam a resposta de erro do Health. O adaptador roda
na thread Harbour que o chamou. [Adaptador Harbour](../src/c/hbbridge.zig.c) ·
[Runtime Zig](../src/zig/runtime/hbbridge.runtime.zig).

## Status e concorrência

| Código | Significado |
| --- | --- |
| `HBBRIDGE_NATIVE_OK` (0) | Resultados gravados. |
| `HBBRIDGE_NATIVE_INVALID_ARGUMENT` (1) | Ponteiro obrigatório nulo, entrada nula do Health com comprimento positivo ou comprimento zero no parser. |
| `HBBRIDGE_NATIVE_BUFFER_TOO_SMALL` (2) | Capacidade de formatação menor que o resultado. |
| `HBBRIDGE_NATIVE_INVALID_VALUE` (3) | Valor não finito na formatação ou falha no parser, estouro ou arredondamento de um valor não zero para zero. |

Toda falha preserva o buffer e as variáveis de saída. As funções são
reentrantes com áreas de saída independentes. Uma entrada imutável pode ser
compartilhada entre threads. O codec opera com tipos nativos. A entrada na
VM, a conversão e a publicação do resultado cabem ao adaptador C na thread
do Harbour que o chamou. [Adaptador JSON](../src/c/hbbridge.json.c) · [Codec](../src/zig/runtime/hbbridge.number.zig).

As verificações em `scripts/test-hbbridge.ps1` chamam a ABI vinculada
estaticamente a partir de C, inclusive em workers Harbour. A mesma suíte
cobre o codec JSON e os contratos dos transportes. Uma fixture isolada do
adaptador Health verifica entrada binária, resultados grandes e o limite
de tamanho da VM. [Fixture C](../tests/unit/hbbridge.json.fixture.c) · [Fixture do adaptador Health](../tests/unit/hbbridge.health.adapter.test.hb) · [Suíte nativa](../scripts/test-hbbridge.ps1).

## Entrada na VM e workers nativos

Neste contrato, a entrada na VM ocorre em uma thread gerenciada pelo
Harbour com pilha ativa. Isso inclui a thread do programa e os workers iniciados com
`hb_threadStart()`. O adaptador C lê os argumentos e constrói os valores
Harbour na thread que o chamou. Um worker criado com `hb_threadCreate()`
executa uma função nativa na convenção de chamada da plataforma. Ele recebe
apenas dados nativos e chama uma entrada C/Zig reentrante.
[Implementação de threads na revisão fixada do Harbour](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/src/vm/thread.c).

1. Antes de iniciar o worker, copie a entrada da VM para memória nativa
   própria e preserve seu comprimento exato em bytes. Cada tarefa possui
   suas áreas mutáveis de entrada e saída. Uma área compartilhada para
   leitura precisa permanecer válida enquanto houver leitores.
2. Durante a espera, libere a participação da thread chamadora na VM com
   `hb_vmUnlock()` e restaure-a com `hb_vmLock()`. Entre as duas chamadas,
   opere apenas com dados nativos e identificadores de thread. O bloqueio
   da VM coordena o runtime e o coletor de memória. Recursos nativos
   mutáveis precisam de sincronização própria.
3. O sucesso de `hb_threadJoin()` confirma o término antes da leitura
   do resultado. Retome a VM antes de publicar um valor Harbour e libere
   a memória nativa pelo alocador responsável. Se a criação da thread
   falhar, o chamador libera a tarefa que ficou por iniciar. Se o join
   falhar, mantenha válidos os recursos de um worker possivelmente ativo
   até que ele termine.
   [Implementação da VM na revisão fixada do Harbour](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/src/vm/hvm.c).

A espera do join dura até o término. Uma operação nativa que pode bloquear
em E/S precisa de um caminho de encerramento adequado à operação.

A fixture de conformidade inicia um worker nativo a partir de cada uma de
duas threads gerenciadas pelo Harbour. Cada worker inspeciona uma cópia
binária própria e chama a ABI do Health. Uma referência atômica por lado
mantém a tarefa válida, inclusive após uma falha de join. Os chamadores
coletam o resultado nativo após o join e verificam os bytes das strings
Harbour originais.
Callbacks de workers nativos para a VM exigem um contrato próprio de entrada
e encerramento. [Fixture de worker](../tests/unit/hbbridge.json.fixture.c) ·
[Teste Harbour](../tests/unit/hbbridge.json.test.hb).
