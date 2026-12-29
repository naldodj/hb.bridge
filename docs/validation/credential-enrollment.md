# Initial credential enrollment on Windows NTFS

[Português](credential-enrollment.pt-BR.md) · [Credential guide](../credentials.md)

On 2026-12-29 the operator ran the synthetic enrollment suite in an elevated
Windows console with audit access. All five checks passed, including atomic
INI publication and refusal to overwrite an existing credential.

The operator then ran initial enrollment and the connection test against real
MSSQL profiles using a private INI copy on local NTFS. `MSSQL/pData` passed as
the connection reference. Its existing file-provider key was reused for two
new credential IDs, each with an envelope bound to its own profile.

| Profile | `--credential-create --write` | `--credential-test` |
| --- | --- | --- |
| `MSSQL/P1212610` | PASS | PASS |
| `MSSQL/P1212510` | PASS | PASS |

The run passed after the PowerShell test wrapper switched to `ReadAllLines()`
to close the INI before publication. PowerShell prepared the copy and supplied
arguments. The hbBridge executable read the password, sealed it, published the
INI and ran each connection check with `SELECT 1 AS ID`. This acceptance
covers the operator's console and private copy.
