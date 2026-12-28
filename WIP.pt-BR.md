# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 013 — ABI nativa versionada

Distinguir o toolchain de compilação da linguagem das extensões nativas.
Definir a primeira versão da ABI C para o codec numérico existente.

- [x] I01 — Documentar versão, ponteiros e comprimentos, status,
  alinhamento, propriedade, tempo de vida e concorrência da ABI C.
- [x] I02 — Usar a v1 no codec JSON compartilhado e verificar o contrato
  a partir de C, incluindo falhas e chamadas concorrentes com buffers próprios.
- [x] I03 — Rodar as suítes nativas no Windows e no WSL2 e registrar o aceite.

O codec passou nos três testes unitários do Zig 0.16.0 no Windows e no WSL2.
A suíte nativa passou com 1.206 verificações no Windows e 1.210 no WSL2,
sem falhas. A fixture C verificou leitura pelo comprimento informado,
escrita com capacidade exata, conversão binary64 com preservação inclusive
do zero com sinal e saídas intactas em caso de erro. Dois workers Harbour
executaram 1.024 rodadas cada com buffers próprios. O teste rápido do
benchmark JSON produziu saídas idênticas byte a byte entre as duas variantes
do serializador nos dois ambientes. Veja o [contrato da ABI nativa](docs/native-abi.pt-BR.md).

## Pacotes anteriores

- [012 — Ciclo de vida dos HRBs publicados](docs/validation/package-012.pt-BR.md)
- [011 — Política de diretórios dos addons](docs/validation/package-011.pt-BR.md)
- [010 — Metadados dos addons publicados](docs/validation/package-010.pt-BR.md)
- [009 — Módulos RPC do NETIO upstream](docs/validation/package-009.pt-BR.md)
- [008 — Catálogo de addons em arquivo próprio](docs/validation/package-008.pt-BR.md)
- [007 — Cache opcional de bytes de HRB](docs/validation/package-007.pt-BR.md)
- [006 — Benchmark do carregador de HRB](docs/validation/package-006.pt-BR.md)
- [005 — Catálogo de addons](docs/validation/package-005.pt-BR.md)
