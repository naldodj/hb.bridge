# Pacote de trabalho ativo do hbBridge

[English](WIP.md) · [Roadmap](TODO.pt-BR.md) · [Homologação](docs/acceptance.pt-BR.md)

## Pacote 004: proteção portátil de credenciais no servidor

A primeira entrega protege uma credencial SQL configurada no hbBridge em repouso
no Windows e no Linux. O Protheus continua enviando somente o perfil SQL opaco e
o contexto de aplicação. O desenho comum deve permitir os consumidores NETIO,
administração e HTTP posteriormente; a proteção do cliente TLPP exige provedor
próprio comprovado. Armazenamento de segredos e segurança em trânsito exigem
aceites separados. Veja a [análise de credenciais](docs/credentials.pt-BR.md).

- [x] C01: inventariadas configuração atual, consumidores, exposição em
  diagnósticos e toolchain. Definidos envelope autenticado versionado para a
  senha SQL, provedor com chave em arquivo separado, compatibilidade e limites
  de recuperação. As provas Windows x64 e Linux x86_64 no WSL2 passaram em
  serialização binária, cifragem autenticada, entropia segura do SO e ABI
  sintética Harbour/C/Zig com Harbour e Zig 0.16.0 fixados. O Windows Authz e
  unidades transitórias no Linux verificaram o modelo de acesso com dados
  sintéticos. C02 e C05 registram a validação do provedor e dos ambientes
  de referência.
  Veja o [desenho e as evidências C01](docs/credentials.pt-BR.md#c01-recursos-nativos-e-administração-local).
- [x] C02: implementar e testar o provedor local portátil e ciclo da chave;
  cifragem autenticada, nonce único, vínculo ao contexto, erros explícitos,
  sem chave mestra embutida e com vida útil reduzida do segredo. Impedir fallback
  silencioso e uso do texto cifrado como senha quando a resolução falhar.
  Ponte Harbour/C/Zig e teste sintético inicial passaram 45 verificações no
  Windows, com DACL restrita ao usuário atual e LocalSystem. No WSL Ubuntu,
  passaram 45 verificações como root, com modo 600, tanto usando Harbour global
  r2610242111 quanto a toolchain isolada gerenciada, com Harbour r2609292008 e
  Zig 0.16. Preparação privada e publicação exclusiva passaram
  em cenários normais, concorrentes e de interrupção controlada nos dois sistemas.
  Uma interrupção pode deixar chave temporária restrita. No Windows e no WSL, a
  prova sintética remove o temporário após a saída do processo interrompido, cria uma
  chave completa e confirma que novas tentativas não a substituem. A garantia
  de publicação da chave exclui a durabilidade dos metadados do diretório
  após perda de energia. Falhas de limpeza
  simuladas preservaram uma chave existente no Windows e no WSL e, após a
  publicação no WSL, preservaram a chave final e a cópia temporária. O leitor
  agora rejeita permissões inseguras de chaves existentes: testes sintéticos
  Windows cobriram acesso Everyone e DACL herdada; no WSL foram testados modo
  0644 e criação e uso de chave sintética pela identidade sem privilégios
  `nobody`. Envelope e chave sintéticos foram transferidos e decifrados nos dois
  sentidos entre Windows e WSL; alterações em cada campo de contexto vinculado
  foram rejeitadas. No Windows, caminhos de chave UTF-8 agora são decodificados
  independentemente da code page do Harbour; a suíte sintética do provedor passou
  48 verificações no Windows e no WSL como root com Harbour global e Zig 0.16,
  incluindo acesso entre code pages. A prova valida o formato do provedor, não a migração do INI
  nem a autenticação SQL. O provedor está integrado ao SQL estruturado e ao
  editor local aceito no C04. Verifique o acesso sob as identidades escolhidas
  durante a instalação.
- [x] C03: integrar o provedor a um perfil MSSQL com autenticação SQL e escape
  ODBC correto. Preservar autenticação integrada e configurações existentes;
  rejeitar combinações ambíguas e não expor segredos em diagnósticos, erros,
  config-info, descoberta ou logs.
  O patch ODBC gerenciado deixou de solicitar a string de conexão de saída e de
  incluir a entrada em erros de alocação; falha de conexão informa SQLSTATE e
  mensagem fixa. A prova com DSN sintético ausente e a suíte MSSQL real somente
  de leitura passaram no Windows. Referências estruturadas em INI/JSON agora
  sobrevivem às normalizações e são resolvidas apenas na conexão; testes
  sintéticos cobrem escape, conflitos, chave ausente, envelope alterado e
  sanitização. A suíte sintética focada passou 24 verificações no Windows e
  no Ubuntu WSL como root, com toolchain Harbour/Zig gerenciada e isolada.
  Uma prova Windows/MSSQL somente de leitura cifra em memória a
  senha configurada, cria um perfil JSON protegido temporário e usa a consulta
  normal. A fixture isolada em loopback passou em 23 verificações por
  execução no Windows e no Ubuntu WSL, com chave ausente e tag adulterada
  por TCP e HTTP. As causas permanecem distintas no provedor. Ambos retornaram
  `CONNECTION_FAILED` sanitizado, com status 500 no HTTP. Respostas e saída
  capturada não continham marcadores de credencial sintética, Echo respondeu
  após cada falha e nenhuma conexão ODBC foi iniciada. A suíte completa
  Harbour passou em 920 verificações no Windows. A conexão posterior com
  SQL Server real a partir do Linux está registrada no C05. A conta de serviço
  é verificada pelo procedimento de instalação de credenciais.
- [x] C04: oferecer utilitário local com entrada sem eco, segredos fora de
  argumentos, gravação atômica e orientações para permissões de chave, backup,
  atualização manual e migração. Sem rotação automática de senha do banco.
  Disponibilizar teste explícito de conexão com perfil e credencial salvos,
  consulta inofensiva, diagnóstico sanitizado e liberação da conexão; não
  iniciar listeners, exibir segredos ou alterar dados no banco.
  Um primeiro modo local `--credential-test` testa um perfil MSSQL protegido
  existente com `SELECT 1` fixo e retorna apenas PASS/FAIL. A validação Windows
  usou perfil protegido temporário em MSSQL e executou o produto sem exibir a
  senha ou o envelope. Um comando local de criação de chave usa o provedor de
  arquivos existente, com criação exclusiva e permissões restritas. Um
  preparador interno altera apenas a senha cifrada existente em memória e
  preserva os demais bytes; ele não autentica o novo envelope nem grava arquivos.
  Testes sintéticos passaram em Windows e Ubuntu WSL com o parser Harbour
  independente. Um segundo preparador autentica o envelope anterior no contexto
  do perfil, cifra e verifica a substituição e rejeita credenciais referenciadas
  por múltiplos perfis. Testes sintéticos no Windows cobrem a preparação e os
  casos de falha; ele também não grava arquivos. Um protótipo isolado de leitura
  no terminal recusa entrada redirecionada e restaura o estado nos cancelamentos
  testados. As verificações sintéticas passaram no Windows e no WSL com
  PTY quando o leitor ainda integrava apenas as provas. Uma verificação prévia
  por bytes rejeita alterações de INI já observadas, sem impedir mudanças entre
  a comparação e a publicação. Provas sintéticas de substituição local passaram
  em Windows/NTFS e WSL; no Windows, `ReplaceFileW` alterou metadados de herança
  da DACL nos dois cenários, mantendo iguais os titulares e direitos observados.
  Uma implementação candidata isolada para Linux passou em testes sintéticos no
  WSL de bloqueio cooperativo, snapshots, metadados, arquivos inseguros e falhas.
  A prova isolada retornou operação não suportada no Windows. Em NTFS,
  `MoveFileExW` preservou o descritor testado sem leitor aberto, mas falhou com um.
  Uma prova sintética em NTFS com `FileRenameInfoEx` preservou proprietário, grupo
  e DACL com leitor aberto, mas perdeu um fluxo alternativo; a identidade de teste
  não teve acesso à SACL. Uma prova nativa isolada detecta o fluxo alternativo e
  link físico testados e informa a ausência de privilégio para ler a SACL sem
  modificar o arquivo; acesso privilegiado e preservação seguem sem teste. Ela não
  autoriza publicação. Testes de compartilhamento Windows bloqueiam gravações,
  mas mostram que compartilhar exclusão permite a substituição por outro processo.
  No Linux, testes também cobrem alteração após o staging e interrupção que deixa
  um órfão restrito; editores externos ainda podem disputar.
  Um teste sintético integrado liga a preparação autenticada ao publicador isolado:
  no Windows a publicação é recusada sem alterar o INI; no WSL a fixture é
  publicada, a substituição é decifrada e uma repetição com snapshot antigo é
  rejeitada. A suíte focal passou 51 verificações no Windows e 53 no WSL com
  Harbour global, Zig e o core ODBC com patch do projeto. Não houve conexão SQL real.
  O publicador Linux isolado agora verifica cada diretório a partir da raiz.
  No sistema de arquivos Linux do Ubuntu WSL, passaram 25 verificações como
  root e 24 como `nobody`. Ancestrais inseguros foram recusados antes de abrir
  o lock. Um diretório privativo sob um ancestral confiável com sticky bit
  continuou utilizável. A suíte focal de credenciais passou em 51
  verificações no Windows, incluindo a recusa sem alterar o INI.
  Um modo exclusivo de teste liga a leitura no terminal, a preparação
  autenticada e o publicador sobre um INI sintético isolado. No Ubuntu WSL,
  passaram 53 verificações da suíte padrão. Os quatro cenários interativos
  passaram tanto como root quanto como `nobody`. Foram
  verificados gravação e releitura, entrada redirecionada, cancelamento e
  edição concorrente do INI. No Windows, passaram 51 verificações e o modo
  de atualização recusou a operação antes do prompt ou da gravação. Os
  testes usaram dados sintéticos e nenhum SGBD real.
  A fixture interativa agora usa a leitura nativa limitada do INI antes e
  depois da entrada. O leitor e o publicador compartilham a validação do
  caminho, do arquivo regular e dos metadados. A publicação anterior descartava
  a flag de inode `nodump` mesmo com a lista de atributos estendidos vazia.
  As duas operações agora recusam esse arquivo, preservando o original e
  a flag. O leitor e o publicador compartilham o limite de 1 MiB para que
  um INI aceito após a troca possa ser lido novamente. No Ubuntu WSL,
  passaram 41 verificações em tmpfs e 41 em ext4 como root, além de 40 em
  tmpfs como `nobody`. No Windows, a leitura foi recusada sem criar arquivos.
  A suíte integrada passou 53 verificações no WSL e os quatro cenários de
  terminal passaram como root e como `nobody`. A mudança segue restrita às provas.
  No Windows/NTFS, a inspeção prévia somente de leitura agora reúne atributos,
  fluxos e descritor de segurança no mesmo handle quando há acesso à SACL.
  A prova diferencia conflito de compartilhamento, metadados não suportados
  e privilégio ausente. Passaram 19 verificações, incluindo a preservação dos
  bytes, da segurança observada e do conteúdo do diretório após recusa. O
  token de teste não tinha `SeSecurityPrivilege`.
  A prova de auditoria ativa o privilégio em um token privado da thread e
  identifica falhas pela etapa e pelo código Win32. A recusa sem atribuição
  retornou 1300 e não criou arquivo. Em 2026-11-27, uma conta local temporária
  passou nas 21 verificações, incluindo leitura e comparação da SACL
  protegida com uma ACE de auditoria e recusa de sobrescrever uma fixture.
  O direito, a conta, o perfil e o diretório de arquivos sintéticos foram
  removidos.
  A prova anterior de renomeação agora termina o caminho UTF-16 entregue a
  `FileRenameInfoEx`. Cinco rodadas passaram em seis verificações cada em
  NTFS, incluindo as duas renomeações e a limpeza da fixture. A nova prova
  opcional compara proprietário, grupo, DACL e SACL não vazia na preparação
  e após reabrir o destino, e confere o leitor que já estava aberto. A rodada
  com privilégio recusou o descritor do temporário antes de renomear. A conta
  temporária, o perfil e a fixture foram removidos. A prova revisada compara
  os componentes do descritor e reaplica a SACL protegida no temporário.
  As 41 verificações com token comum passaram, incluindo representações
  equivalentes, diferenças reais de ACL e recusa sem privilégio de auditoria.
  Em 2026-11-28, a prova revisada passou nas 44 verificações com uma conta
  temporária de auditoria. Após a substituição, o NTFS preservou o
  descritor de segurança observado e a ACE de auditoria protegida. O
  direito, a conta, o perfil e os arquivos sintéticos foram removidos.
  A suíte focada no Windows agora passa a atualização autenticada do INI
  para a fixture NTFS e recarrega o perfil publicado com a chave original.
  Na ausência do privilégio de auditoria, verifica a recusa antes de criar
  os arquivos da fixture NTFS. Esse fluxo opera no executável de teste sintético.
  Em 2026-11-29, a suíte padrão do Windows passou nas 51 verificações
  e a recusa integrada no NTFS passou em cinco, sem deixar destino ou
  temporário. A rodada integrada com token de auditoria passou nas oito
  verificações. Reabriu a nova credencial com a chave original, recusou
  a preparação obsoleta e removeu o INI sintético. O Ubuntu WSL passou nas
  53 verificações da suíte focada com root. Os quatro casos de terminal
  passaram com root e com `nobody`. A prova isolada do publicador passou
  em 41 verificações com root e 40 com `nobody`.
  Em 2026-11-29, o console Win32 separado reproduziu a leitura que continuava
  aguardando depois de Ctrl+C. O cancelamento agora interrompe a thread de
  leitura antes de restaurar o modo do console. A prova independente usa
  GTCGI no Windows para preservar o modo de entrada herdado.
  Passaram sete casos em console, incluindo Unicode com espaços nas
  extremidades, caractere suplementar, entrada vazia, limite de 4096 bytes,
  entrada acima do limite e Ctrl+C antes e após entrada parcial. A prova
  conferiu a ausência de eco e a restauração exata do modo. A entrada
  redirecionada foi recusada.
  No Ubuntu WSL, as 16 verificações de terminal passaram com root e com `nobody`.
  O executável Linux agora oferece `--credential-update` em manutenção para
  entradas MSSQL protegidas existentes em INI. O escopo do produto exige
  INI do próprio usuário, com um único link e modo `0600`, em sistema de
  arquivos ext local compatível. A prova de acesso aos atributos estendidos
  usa um inode sem nome. Metadados incompatíveis são recusados. Conflitos
  e falhas de E/S são distintos. O código 2 indica que a renomeação ocorreu
  e a sincronização do diretório falhou.
  Em 2026-11-30, os oito casos do executável passaram no WSL com ext4.
  O perfil publicado foi decifrado com a chave original. O leitor aberto
  manteve os bytes anteriores, e o restante do INI e suas permissões foram
  preservados. O produto também recusou a operação por falta de visibilidade
  dos metadados com `nobody` e em tmpfs. A suíte focada passou nas 53
  verificações, e os quatro casos de terminal passaram com root e com
  `nobody`. No Windows, o executável recusou o comando antes de solicitar
  entrada ou criar arquivos. A suíte focada passou nas 51 verificações e
  nas cinco de recusa NTFS sem privilégio de auditoria.
  A revisão de 2026-12-01 resultou em verificação do EOF exato e em novas
  conferências da origem e do lock persistente antes da renomeação.
  A sincronização repete a chamada em `EINTR`, e a publicação exige o
  argumento de saída do status. A política de arquivos da prova exige
  build de teste explícito. Builds sem modo de publicação recusam a
  operação. A prova Linux passou em 43 verificações com root e 42 com
  `nobody`. Preservou o INI quando o lock foi trocado e quando faltou o
  argumento de status. Passaram novamente os oito casos do produto no
  WSL, as duas recusas de admissão no Linux e a recusa do produto no
  Windows. A janela entre a checagem final e a renomeação continua
  exigindo manutenção coordenada.
  A prova independente do Windows agora lê um INI sintético existente em
  NTFS por um único identificador. Confere metadados do arquivo e de
  segurança antes e depois da leitura limitada, verifica o fim exato e
  impede o compartilhamento para escrita e exclusão durante a leitura.
  A árvore de diretórios é controlada pelo teste. Em 2026-12-02,
  passaram quatro verificações de leitura e 41 de regressão de metadados
  com um token comum. A rodada manual com privilégio de auditoria atribuído
  passou nas 19 verificações de leitura e nas 44 de metadados e substituição.
  Confirmou igualdade binária até 1 MiB, recusa nos conflitos de
  compartilhamento e pontos de reanálise testados e preservação da ACE de
  auditoria protegida durante a substituição.
  A fixture integrada agora cria um INI sintético e faz sua leitura em
  NTFS. Usa os bytes lidos para preparar a troca autenticada e os passa ao
  publicador de arquivo existente, que mantém o lock exclusivo. A fixture
  exercita bytes obsoletos, lock ocupado e limpeza em diretório próprio
  e estável. No WSL, passaram 53 verificações da suíte focada e os quatro
  casos de terminal com root e com `nobody`. Em 2026-12-03, passaram
  51 verificações da suíte Windows e as seis da fixture integrada com
  token comum. As duas operações NTFS recusaram antes de criar
  artefatos. A rodada manual elevada com `SeSecurityPrivilege` atribuído
  passou nas dez verificações (`NTFS_PREPARED_STATUS=0`). Reabriu o INI
  publicado, decifrou a nova credencial com a chave original, recusou o lock
  ocupado e o snapshot obsoleto e removeu os arquivos sintéticos.
  Uma entrada de teste separada agora aceita caminhos absolutos comuns
  de INI em unidades locais com atribuição direta e confere o nome
  resolvido no próprio identificador do NTFS antes de ler. Em 2026-12-03,
  passaram as 14 verificações com token comum, incluindo a recusa de
  caminhos inválidos, de um ancestral com ponto de reanálise e da falta
  do privilégio de auditoria. Uma verificação separada recusou uma
  unidade criada com `SUBST`. A rodada manual elevada passou nas 28
  verificações com um caminho comum de INI em Unicode. Confirmou os
  bytes exatos, o limite de 1 MiB, os conflitos de compartilhamento
  e uma ACE de auditoria protegida. A fixture de publicação com caminho
  comum aplica as mesmas verificações à substituição. Confere o destino,
  o descritor de segurança e o lock exclusivo antes da renomeação. Em
  2026-12-05, passaram as 11 verificações integradas com token Windows
  comum, incluindo a recusa antes da criação de arquivos na ausência do
  privilégio de auditoria. A rodada manual elevada passou nas 20
  verificações (`NTFS_INI_PUBLICATION_STATUS=0`) e nas dez do publicador
  anterior. Confirmou a releitura autenticada e as recusas por snapshot
  obsoleto, segurança incompatível, lock ocupado ou inválido e temporário
  preexistente. Os dois diretórios ficaram vazios. A prova independente
  do publicador Linux passou nas 43 verificações no WSL.
  O executável Windows integra o leitor e o publicador NTFS testados.
  Confere o arquivo e o descritor antes do prompt, seleciona o GT de
  fluxo para o comando de atualização e lê caminhos UTF-8 a partir dos
  argumentos originais do Windows. Em 2026-12-06, passaram as duas
  verificações do executável com token comum, incluindo a recusa antes
  do prompt num console privativo com configuração de GT herdada. A suíte
  SQL passou nas 51 verificações. As duas fixtures de recusa NTFS passaram
  nas 6 e 11, e a regressão do publicador no WSL passou nas 43.
  A rodada elevada do executável passou nas seis verificações, incluindo
  publicação com releitura autenticada, argumentos inválidos, entrada
  redirecionada, cancelamento, edição concorrente do INI e recusa de
  descritor incompatível. A prova conferiu a supressão do eco e a
  restauração do modo do console. C04 foi aceito nos escopos locais
  registrados em Windows e Linux. As verificações dos sistemas de arquivos de
  referência constam no C05.
- [x] C05: testar adulteração, chave errada/ausente, provedor indisponível,
  Unicode, concorrência, limpeza e sanitização; homologar SQL real com segredos
  sintéticos quando possível no Windows, além de build, execução e identidade
  de serviço no Linux. Registrar ambientes e escopos ainda não cobertos.
  Em 2026-12-06, passaram as 48 verificações do provedor no Windows, incluindo
  recusa de chave incorreta, caminhos Unicode entre codepages e criação
  concorrente de chave. Passaram as 23 verificações Windows em loopback com
  chave ausente e tag de autenticação adulterada por TCP e HTTP, incluindo
  sanitização, recuperação e ausência de chamadas ODBC.
  A suíte ampliada passou nas 31 verificações no Windows e no Ubuntu WSL2
  em 2026-12-12. Ambos os transportes recusaram uma chave de arquivo válida
  que não correspondia ao envelope, retornaram erro sanitizado e responderam
  ao Echo após a falha.
  A suíte seguinte liberou seis clientes juntos, um por transporte e
  falha. Cada cliente verificou o erro sanitizado e seu próprio Echo.
  As três rodadas por plataforma passaram nas 50 verificações, com
  limpeza das fixtures e sem inicializar ODBC.
  O executável nativo do Ubuntu WSL2 usou o Microsoft ODBC Driver 18 para
  acessar o SQL Server no Windows pelo loopback da rede espelhada. A prova
  somente de leitura com perfil protegido passou como root em 2026-12-06
  e com uma conta Linux sem privilégios em 2026-12-12. Ambas executaram
  o comando de conexão do produto e `RPCRDD.Query` com `SELECT 1 AS ID`.
  O perfil cifrado e as duas chaves temporárias foram removidos. Em
  2026-12-12, uma unidade systemd transitória repetiu a consulta MSSQL
  real com uma conta sem privilégios. Uma chave criada pelo produto
  pertencia a essa conta e tinha modo `0600`. Uma segunda identidade
  Linux teve o acesso de leitura recusado no diretório privativo de
  teste. A unidade e os artefatos foram removidos. No Windows, a prova recusou
  `C:\tmp` por conter um link simbólico. O caminho direto `F:\tmp` chegou à
  checagem de auditoria e foi recusado como esperado sob o token comum. No
  ext4 do WSL, passaram 42 verificações do publicador com conta sem privilégios
  sob `/var/tmp` e oito do editor do produto com privilégios. O pacote aceita
  os ambientes de referência registrados. Cada instalação deve validar os
  caminhos e as identidades de serviço escolhidos.
- [x] C06: atualizar documentação bilíngue de configuração, instalação,
  dependências e segurança, evidências e ChangeLogs. Documentar migração e
  retorno à configuração anterior; preservar o uso atual de arquivo protegido
  até a aceitação da alternativa.
  Os guias já descrevem os comandos disponíveis, as restrições por
  plataforma, a migração manual e a reversão. O guia de credenciais
  registra o procedimento de homologação com as contas e os sistemas de
  arquivos da implantação. O guia de homologação registra os resultados de
  referência e aponta o procedimento para cada instalação.

**Conclusão:** a entrega SQL e o utilitário funcionam nos escopos Windows/Linux
registrados e nas falhas previstas, com checks reproduzíveis e sem segredos nas
saídas verificadas. Integração de segredos NETIO/admin/HTTP, armazenamento
no Protheus/TLPP, cofres de SO/OpenBao opcionais e TLS por canal são etapas
futuras separadas, salvo inclusão explícita com aceite próprio. `RPCRDD`
permanece genérico.

## Pacote anterior

O pacote 003 entregou os exemplos de turnover controlado e de consultas
cadastradas e o drill-down Protheus real por TCP/HTTP no escopo registrado.
A evidência visual posterior confirmou uma transferência da SRE por TCP e HTTP;
a reconciliação histórica e o relatório mensal isolado seguem pendentes. Veja o
[histórico do pacote 003](docs/validation/package-003.pt-BR.md).
