# Pacote 007 — Cache opcional de bytes de HRB

[English](package-007.md) · [Pacote ativo](../../WIP.pt-BR.md)

O pacote entregou o cache opcional de bytes dos HRBs publicados.
O limite zero desativa o cache. Cada requisição executa em seu
próprio handle HRB. A fixture de concorrência manteve uma chamada
na versão original enquanto outra usou o artefato novo após expirar
o cache. As suítes passaram 1.039 verificações no Windows e 1.043 no WSL2.

O [benchmark de transporte](hrb-cache-transport.pt-BR.md) mediu cinco
rodadas pareadas com quatro clientes. O p50 do Windows caiu em todos
os pares em ambos os transportes. Os resultados variaram no WSL2 e a
mediana do p95 subiu em TCP e HTTP.

As mudanças foram integradas no [PR #5](https://github.com/naldodj/hb.bridge/pull/5).
A [lista original](https://github.com/naldodj/hb.bridge/blob/4704da2d793ef05412daa042e033697042674e38/WIP.pt-BR.md)
registra C01–C03.
