# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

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
[ABI nativa](docs/native-abi.pt-BR.md#buffers-em-bytes-do-health).

## Pacotes anteriores

- [014 — Vinculação nativa estática](docs/validation/package-014.pt-BR.md)
- [013 — ABI nativa versionada](docs/validation/package-013.pt-BR.md)
- [012 — Ciclo de vida dos HRBs publicados](docs/validation/package-012.pt-BR.md)
- [011 — Política de diretórios dos addons](docs/validation/package-011.pt-BR.md)
- [010 — Metadados dos addons publicados](docs/validation/package-010.pt-BR.md)
- [009 — Módulos RPC do NETIO upstream](docs/validation/package-009.pt-BR.md)
- [008 — Catálogo de addons em arquivo próprio](docs/validation/package-008.pt-BR.md)
- [007 — Cache opcional de bytes de HRB](docs/validation/package-007.pt-BR.md)
- [006 — Benchmark do carregador de HRB](docs/validation/package-006.pt-BR.md)
- [005 — Catálogo de addons](docs/validation/package-005.pt-BR.md)
