# Streams de bytes v1 no processo Harbour

[English](byte-streams.md) · [ABI C nativa](native-abi.pt-BR.md)

A API Harbour entrega dados binários ao consumidor um bloco por vez. Cada
chamada ao consumidor termina antes da próxima leitura. A leitura de arquivo
reutiliza um buffer. O consumidor que retém os blocos assume a propriedade
das referências e controla seu uso de memória.

| Função | Fonte |
| --- | --- |
| `HBBridgeStreamFromBytesV1(cBytes, cStreamId, nBlockBytes, bSink)` | Uma string binária do Harbour, incluindo resultados copiados de um adaptador nativo. |
| `HBBridgeStreamFromFileV1(pFile, cStreamId, nBlockBytes, bSink)` | Um handle VF aberto, emprestado na posição atual. |
| `HBBridgeStreamPumpV1(cStreamId, nBlockBytes, bRead, bSink)` | Um callback que retorna bytes, `""` em EOF confirmado ou `NIL` em caso de falha. Ele recebe a quantidade máxima de bytes para o próximo bloco. |

`cStreamId` é uma string opaca de 1 a 128 bytes informada pelo chamador.
`nBlockBytes` é um inteiro de 1 a 65.536. Tamanhos e deslocamentos são em
bytes em qualquer página de código. A fonte pode retornar um bloco parcial
com dados e continuar na próxima leitura. O consumidor aceita o bloco com
retorno `.T.`.

| Chave | Valor |
| --- | --- |
| `version` | `1` |
| `streamId` | Identificador informado pelo chamador |
| `sequence` | Inteiro sequencial a partir de zero |
| `byteCount` | Comprimento exato em bytes de `data` |
| `final` | `.T.` no bloco vazio enviado ao atingir EOF, inclusive para fonte vazia |
| `data` | Uma string binária do Harbour |

O resultado de sucesso contém `success`, `byteCount` e `blockCount`. As
contagens abrangem os blocos de dados aceitos. O consumidor precisa aceitar
o bloco final para a chamada ter sucesso. Argumentos inválidos, falha da
fonte e recusa do consumidor retornam `INVALID_STREAM`, `STREAM_READ_FAILED`
e `STREAM_CONSUMER_STOPPED`, respectivamente. Após uma recusa, a leitura é
encerrada. Exceções dos callbacks propagam-se ao chamador. Um erro da fonte
encerra o consumo antes do bloco de EOF. Dados já consumidos e seus efeitos
ficam sob responsabilidade do chamador. O dono do arquivo fecha o handle VF.
A posição pode ter avançado quando o consumidor recusa um bloco.

A leitura usa `hb_vfRead()` do Harbour, que chama `hb_fileRead()`. O
adaptador verifica o resultado da leitura e `FError()` e confirma EOF
após uma leitura de zero bytes. [Implementação VF do Harbour fixado](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/src/rtl/vfile.c) · [Implementação do stream](../src/hb/core/hbbridge.stream.hb).

## Blocos v1 no transporte

O bloco usa os mesmos campos em JSON e NETIO nativo. O produtor chama
`HBBridgeStreamToWireV1(hFrame, cCallId, nMaxBlockBytes)` com um bloco do
processo Harbour. O consumidor informa a correlação esperada e o limite em
`HBBridgeStreamFromWireV1(hWire, cCallId, cStreamId, nSequence, nMaxBlockBytes)`.
Cada função retorna um hash novo em caso de sucesso ou `NIL` em caso de recusa.

| Campo | Regra |
| --- | --- |
| `version` | Inteiro `1` |
| `callId`, `streamId` | Identificadores opacos de 1 a 128 bytes ASCII. São aceitos letras, dígitos, ponto, sublinhado e hífen. A comparação diferencia maiúsculas de minúsculas. |
| `sequence` | Inteiro de 0 a 4.294.967.295. O primeiro bloco usa zero. |
| `byteCount` | Comprimento dos dados decodificados. O chamador informa um máximo de 1 a 65.536 bytes. |
| `wireBytes` | Comprimento em bytes do valor Base64 de `data`, excluindo o envelope JSON ou NETIO. |
| `final` | `.T.` apenas no bloco vazio de EOF. |
| `encoding`, `compression` | `base64` e `none` |
| `data` | Base64 padrão canônico, com preenchimento obrigatório e sem espaços. EOF usa uma string vazia. |

O decodificador exige exatamente esses campos e verifica a correlação e os
comprimentos antes de decodificar. Um conteúdo de `n` bytes ocupa
`4 * Int((n + 2) / 3)` bytes codificados. O máximo é de 87.384 bytes
codificados. O tamanho decodificado deve coincidir com `byteCount`, e a
recodificação deve reproduzir o valor original de `data`.
[RFC 4648, seções 3 e 4](https://www.rfc-editor.org/rfc/rfc4648.html#section-3) ·
[Codec dos blocos](../src/hb/core/hbbridge.stream.wire.hb).

O receptor informa a sequência esperada em cada bloco. Os identificadores
associam os blocos a uma chamada e a um stream. Autenticação, titularidade
entre chamadas, negociação de limites de transporte, controle de fluxo e
limpeza exigem um ciclo de vida de serviço. O buffer de streams de dados do
NETIO fixado pode truncar ou descartar bytes pendentes ao atingir seu limite.
Os testes usam chamadas comuns a `Echo`, com um bloco por troca, pelo TCP
com enquadramento Protheus, HTTP e NETIO. [Leitor NETIO fixado](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/contrib/hbnetio/netiocli.c) ·
[Roadmap](../TODO.pt-BR.md).
