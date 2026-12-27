# Revisão operacional: segurança, capacidade e resiliência

[English](operational-review.md) · [Roadmap](../TODO.pt-BR.md) · [Pacote atual](../WIP.pt-BR.md)

Esta revisão registra achados conferidos no código, incluindo os da avaliação
de 2026-12-26 sobre o commit `43e6fd0`. O roadmap acompanha implementação e
homologação separadamente.

## Limites existentes

- O TCP Protheus atual não possui autenticação de cliente ou camada TLS e o
  bind padrão do servidor é `0.0.0.0`. HTTP é opcional e separa credenciais
  de serviço e administração; seu TLS não protege TCP ou NETIO. Restringir o
  acesso aos listeners até implementar e homologar a proteção correspondente.
  TLS HTTP direto e Linux exigem aceitação própria. Ver
  [credenciais](credentials.pt-BR.md), [HTTP](http.pt-BR.md) e
  [configuração](configuration.pt-BR.md).
- O Protheus resolve e fornece o contexto ERP quando o serviço precisa dele;
  o dispatcher não autentica automaticamente um tenant nem deduz empresa ou
  filial. Um addon confiável de aplicação pode implementar regras de negócio.
- `MaxWorkers` limita workers ativos, não todas as filas ou recursos. O TCP
  fecha conexões ao atingir a capacidade; o adaptador HTTP pode retornar
  `BUSY`/503, mas o hbhttpd lê o corpo antes da autenticação do adaptador e
  sua fila de sockets aceitos não tem teto explícito. Ver [limites HTTP](http.pt-BR.md).
- Syslog está vinculado, mas não conectado ao ciclo do host/RPC. O hbBridge
  acompanha empréstimos lógicos SQL; o reuso físico opcional pertence ao
  gerenciador ODBC. A quantidade de empréstimos não mede a ocupação física
  do pool. Ver [arquitetura](architecture.pt-BR.md) e [conexões SQL](sql-connections.pt-BR.md).
- `RPCRDD.Execute` pode ter resultado desconhecido após o envio ou a perda da
  resposta. Os timeouts atuais são separados por camada e não estabelecem um
  prazo universal de ponta a ponta. Não repetir automaticamente uma operação
  que possa ter produzido efeitos apenas porque a resposta se perdeu. Ver
  [execução SQL](sql-execution.pt-BR.md) e [enquadramento TCP](milestone2-framing.pt-BR.md).
- O TCP Protheus atende uma requisição por conexão. O servidor fecha o socket
  ao atingir o limite de workers, e a parada aguarda os workers admitidos.
  O timeout padrão de 30 segundos é de I/O e não estabelece prazo para SQL ou
  addons. Os eventos de exaustão de portas no Windows vieram de um teste de
  carga específico. [Servidor TCP](../src/hb/transports/protheus/hbbridge.server.hb) · [Evidência de carga](sql-connections.pt-BR.md).
- `RPCRDD.Query`, `RPCRDD.QueryTyped` e `RPCRDD.Execute` compartilham um mutex
  do processo ao longo do ciclo de conexão SQLMIX. Chamadas de perfis
  independentes esperam pelo mesmo bloqueio. O gerenciador ODBC pode reutilizar
  conexões físicas enquanto as consultas continuam serializadas.
  [Executor SQL](../src/hb/services/hbbridge.query.hb).
- O orçamento do cache de addons cobre os bytes retidos. A leitura ainda
  pode alocar o HRB inteiro. O mutex ordena consultas e atualizações do cache,
  e uma leitura lenta pode atrasar buscas por outros artefatos. Cada execução
  tem seu próprio handle HRB. [Cache e atualização](addon-publication.pt-BR.md).

## Oportunidades para pacotes futuros

1. **Admissão e sobrecarga:** medir filas, workers e esperas por transporte;
   desenhar admissão e prazos limitados e configuráveis na camada que consome
   recursos. Definir rejeição, considerando 503 para capacidade indisponível e
   429 quando existir política explícita de taxa por cliente. Testar clientes
   lentos, sobrecarga concorrente, recuperação e carga normal. São políticas
   operacionais, sem criar limites fixos de payload.
   Medir o GC completo em recusas NETIO antes de alterá-lo. Incluir liberação
   de sockets, latência da recusa e recuperação após sobrecarga no aceite.
   Avaliar prazo de parada separadamente do I/O e preservar os resultados de
   operações SQL já enviadas. [Listener NETIO](../src/hb/transports/netio/hbbridge.netio.hb).
2. **Telemetria operacional:** definir contadores e histogramas limitados de
   latência por serviço, transporte e resultado, permitindo calcular percentis.
   Distinguir trabalho admitido/ativo/rejeitado, espera pelo SQL ou conexão e
   empréstimos lógicos. Informar métricas de pool físico somente quando houver
   fonte comprovada. Limitar a cardinalidade, excluir SQL/credenciais/dados
   pessoais, testar falha do coletor e medir overhead. Avaliar exportador
   Prometheus opcional e protegido depois de definir o contrato interno.
   Definir quem possui o socket do Syslog e validar os argumentos de abertura
   antes de integrá-lo aos workers. [Syslog](../src/hb/telemetry/hbbridge.syslog.hb).
3. **Resiliência do cliente:** avaliar circuit breaker opcional por endpoint,
   com limiares, espera, sondas de recuperação e estado visível ao chamador.
   Separar reconexão de reenvio; respeitar o prazo total e permitir nova tentativa
   somente quando o contrato da operação comprovar que ela é segura.
4. **Contratos e fronteiras nativas:** avaliar envelope comum de sucesso/erro
   versionado, sem quebrar silenciosamente clientes nem expor descrições
   nativas sensíveis. Manter testes de contrato por transporte e testar entradas
   malformadas, posse, limpeza e ABI C/Zig/Harbour em falhas e concorrência.
5. **Dependências e comparações:** o manifesto já fixa Zig 0.16.0 com
   checksums e revisões exatas de Harbour/hb_compile; os propósitos dos patches
   estão em [dependências](dependencies.pt-BR.md). Continuar testando aplicação
   e revisando upstream antes de atualizar. Comparar desempenho com cargas
   equivalentes e metodologia documentada; um addon que devolve somente métricas
   não equivale à transferência de todo o dataset.
6. **Limites de recursos nativos:** avaliar um teto de leitura por artefato,
   separado do orçamento do cache. Medir a contenção do mutex antes de dividir
   a atualização por chave e testar a ordem das versões e a rejeição tardia
   sob leituras concorrentes. [Leitor de artefatos](../src/c/hbbridge.addon.path.c).
7. **Durabilidade da criação da chave no Linux:** tratar interrupções da
   sincronização e sincronizar o diretório após publicar o nome da chave.
   Testar a falha após a entrada ficar visível e garantir que uma nova
   tentativa preserve a chave existente. [Armazenamento da chave](../src/c/hbbridge.credentials.native.c) · [Manual de fsync no Linux](https://man7.org/linux/man-pages/man2/fsync.2.html).
8. **Entrega reproduzível:** executar a suíte nativa existente em CI no
   Windows e no Linux, com dependências fixadas e fixtures sintéticas.
   Tratar os aceites de banco e AppServer separadamente. Registrar a decisão
   dos titulares sobre a licença e os avisos de terceiros antes de distribuir
   releases. [Executor da suíte](../scripts/test-hbbridge.ps1) · [Licenciamento](licensing.pt-BR.md).

A [proposta de concorrência SQL](../TODO.pt-BR.md#pacote-futuro-concorrência-sql)
fica em um WIP próprio. A medição do caminho atual precede o protótipo, e a
rota SQLMIX mantém o mutex do ciclo de conexão.
