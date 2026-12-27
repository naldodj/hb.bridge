# Pacote 011 — Política de diretórios dos addons

[English](package-011.md) · [Pacote ativo](../../WIP.pt-BR.md)

`AddonAllowedDirectories` restringe os HRBs publicados a uma lista
opcional de diretórios sob `AddonRoot`. Quando a política está ativa,
a execução exige o nome publicado. Veja a [política de diretórios](../addon-publication.pt-BR.md#restringir-os-diretórios-dos-addons-publicados).

A suíte nativa passou com 1.168 verificações no Windows e 1.172 no WSL2,
sem falhas. Dois HRBs ativos ao mesmo tempo resolveram suas próprias
funções auxiliares e mantiveram contadores STATIC independentes.

As alterações foram integradas no [PR #9](https://github.com/naldodj/hb.bridge/pull/9).
O [checklist original](https://github.com/naldodj/hb.bridge/blob/63f39024c412211867a1c96a526cd72c1ae0848c/WIP.pt-BR.md)
registra G01–G03.
