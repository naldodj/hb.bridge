# Pacote 004: proteção portátil de credenciais

[English](package-004.md) · [Pacote ativo](../../WIP.pt-BR.md)

O pacote 004 entregou o envelope autenticado para perfis MSSQL estruturados,
o provedor com chave em arquivo externo, o teste de conexão e o utilitário
local de atualização de senha. As formas existentes de autenticação SQL
continuam disponíveis. O servidor resolve as credenciais. Veja o
[guia de credenciais](../credentials.pt-BR.md).

- C01–C03 cobriram ABI Harbour/C/Zig, entropia segura, ciclo de vida da chave,
  portabilidade, vínculo ao perfil SQL e falhas sanitizadas. Consultas MSSQL
  protegidas passaram no Windows e do WSL para o SQL Server no Windows.
- C04 cobriu atualização interativa de senha, preservação de permissões e
  metadados, edições concorrentes e recuperação. A publicação passou em NTFS
  com privilégio de auditoria e em ext4 nativo do WSL.
- C05–C06 registraram falhas concorrentes via TCP e HTTP, MSSQL somente para
  leitura sob uma unidade transitória systemd sem privilégios, checagens de
  caminhos diretos e por link no Windows e o procedimento de verificação da
  conta de serviço em cada instalação. Veja a
  [homologação](../acceptance.pt-BR.md#pacote-004--aceite-das-credenciais-sql-até-2026-12-12).

O pacote foi integrado à `main` com os commits reaplicados. A
[lista de tarefas final no GitHub](https://github.com/naldodj/hb.bridge/blob/b5b22371feee22c6bc1a674a51641a79b3793a25/WIP.pt-BR.md)
preserva o histórico técnico detalhado. A proteção para NETIO, administração,
HTTP e clientes TLPP, cofres opcionais e TLS por canal têm escopos próprios.
