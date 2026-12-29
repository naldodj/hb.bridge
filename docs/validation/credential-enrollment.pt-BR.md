# Cadastro inicial de credenciais em NTFS no Windows

[English](credential-enrollment.md) · [Guia de credenciais](../credentials.pt-BR.md)

Em 2026-12-29, o operador rodou o teste sintético de cadastro em um console
Windows elevado com acesso à auditoria. As cinco verificações passaram,
incluindo a publicação atômica do INI e a recusa de sobrescrever uma
credencial existente.

Em seguida, o operador cadastrou e testou perfis MSSQL reais em uma cópia
privada do INI em NTFS local. `MSSQL/pData` passou como referência de
conexão. A chave em arquivo desse perfil foi reutilizada em dois novos IDs
de credencial, cada um com um envelope vinculado ao respectivo perfil.

| Perfil | `--credential-create --write` | `--credential-test` |
| --- | --- | --- |
| `MSSQL/P1212610` | PASS | PASS |
| `MSSQL/P1212510` | PASS | PASS |

A rodada passou após a troca para `ReadAllLines()` no bloco de teste em
PowerShell, que libera o INI antes da publicação. O PowerShell preparou a
cópia e passou os argumentos. O executável do hbBridge leu a senha, cifrou,
publicou o INI e testou cada conexão com `SELECT 1 AS ID`. O aceite cobre
o console do operador e a cópia privada.
