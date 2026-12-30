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

A versão do stream aplica-se ao formato do bloco dentro do processo. Um
serviço remoto precisa de representação explícita de bytes, negociação de
limites, titularidade e limpeza entre chamadas. O buffer de streams de
dados do NETIO fixado pode truncar ou descartar bytes pendentes ao atingir
seu limite. A entrega remota sem perdas requer controle de fluxo e
homologação próprios. [Leitor NETIO fixado](https://github.com/harbour/core/blob/6deac9cf3ad977ae829e5bca543d553b92dd4b6d/contrib/hbnetio/netiocli.c) · [Roadmap](../TODO.pt-BR.md).
