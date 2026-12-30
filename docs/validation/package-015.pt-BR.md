# Validação do pacote 015

[English](package-015.md) · [Pacote ativo](../../WIP.pt-BR.md)

## Pacote 015 — Buffers nativos em bytes

Migrar a ponte nativa do Health para intervalos de bytes explícitos
nas duas direções e verificar o comportamento pelo adaptador Harbour.

- [x] K01 — Versionar a entrada C/Zig com ponteiro e comprimento em
  bytes, status de largura fixa e resultado imutável emprestado.
- [x] K02 — Preservar os bytes na entrada Harbour e rejeitar comprimentos
  fora dos limites da VM antes de copiar o resultado.
- [x] K03 — Verificar os limites da ABI e do adaptador e executar as
  suítes nativas no Windows e no WSL2.

A suíte nativa passou com 1.209 verificações no Windows e 1.213 no WSL2,
sem falhas. A fixture isolada do adaptador passou em sete verificações por
plataforma, incluindo NUL embutido, resposta de 65.539 bytes, resultado
vazio e rejeição antes da cópia quando o tamanho excede o limite da VM.
A suíte nativa também verificou argumentos inválidos da ABI C, a duração
do resultado emprestado e o JSON exato do Health na entrada Harbour.

O aceite cobre a ponte nativa e a chamada Health existente. Streams de
serviço e buffers de arquivos têm itens próprios no roadmap.
[ABI nativa](../native-abi.pt-BR.md#buffers-em-bytes-do-health).
