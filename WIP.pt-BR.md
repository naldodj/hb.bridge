# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 014 — Vinculação nativa estática

Vincular o runtime Zig pelo caminho exato do arquivo estático e verificar
os executáveis no Windows e no Linux. Registrar as condições para
vinculação dinâmica.

- [x] J01 — Selecionar o arquivo estático pelo caminho exato em
  `hbbridge.hbm` e nos launchers que vinculam o runtime Zig separadamente.
- [x] J02 — Verificar as entradas do linker, as importações do executável
  e a inicialização isolada no Windows e no WSL2.
- [x] J03 — Rodar as suítes nativas e documentar quando se justifica
  carregar um módulo nativo separadamente.

Os builds x64 do produto com Zig 0.16.0 no Windows e GCC com Zig no WSL2
usaram os caminhos exatos nos comandos de vinculação do `hbmk2 -trace`.
O `PEReader` encontrou 21 importações no Windows e o `readelf -dW`, sete
dependências no Linux, todas de bibliotecas da plataforma. Cada executável
retornou sucesso para `--help` em um diretório contendo apenas o binário.

A suíte nativa passou com 1.206 verificações no Windows e 1.210 no WSL2,
sem falhas, incluindo `Health` via C/Zig e a ABI numérica versionada. O
teste rápido do benchmark JSON passou nos dois sistemas. O teste do
provedor de credenciais no Windows também passou com 48 verificações
sintéticas. [Vinculação estática](docs/native-abi.pt-BR.md#vinculação-estática-e-módulos-nativos).

## Pacotes anteriores

- [013 — ABI nativa versionada](docs/validation/package-013.pt-BR.md)
- [012 — Ciclo de vida dos HRBs publicados](docs/validation/package-012.pt-BR.md)
- [011 — Política de diretórios dos addons](docs/validation/package-011.pt-BR.md)
- [010 — Metadados dos addons publicados](docs/validation/package-010.pt-BR.md)
- [009 — Módulos RPC do NETIO upstream](docs/validation/package-009.pt-BR.md)
- [008 — Catálogo de addons em arquivo próprio](docs/validation/package-008.pt-BR.md)
- [007 — Cache opcional de bytes de HRB](docs/validation/package-007.pt-BR.md)
- [006 — Benchmark do carregador de HRB](docs/validation/package-006.pt-BR.md)
- [005 — Catálogo de addons](docs/validation/package-005.pt-BR.md)
