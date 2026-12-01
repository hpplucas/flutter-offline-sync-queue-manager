# Design

## Context

O pacote `offline_sync_queue` hoje é apenas o scaffold padrão (classe `Calculator` e um teste trivial). A motivação e o escopo estão na `proposal.md`; os requisitos comportamentais estão em `specs/offline-queue/*`. Este documento decide **como** implementar a linha de base preservando o comportamento do Blueprint de forma agnóstica de domínio e 100% testável com `flutter test`.

Restrições que moldam as decisões:

- Nenhuma dependência de runtime obrigatória além do Flutter SDK. Toda integração externa (HTTP real, disco/Hive, plugins de plataforma) fica atrás de contratos.
- Todo comportamento observável deve ser exercitável com dublês em memória, sem rede, disco, plugins ou relógio real.
- A ordem FIFO é garantida exclusivamente pelo `timestamp` de enfileiramento; não há índice sequencial nem prioridade.
- Não há estado persistido de "em processamento", contador de tentativas nem backoff; a reentrância é um guard volátil.

## Goals / Non-Goals

**Goals:**

- Definir contratos (portas) mínimos e estáveis para persistência, envio HTTP, conectividade, relógio, geração de idempotência, notificação, alerta e hook de autenticação.
- Isolar as regras de decisão (quando enfileirar, quando reter, quando remover) em unidades puras e testáveis, sem I/O.
- Tornar o fluxo completo enfileirar→processar reproduzível em teste com fakes e relógio injetado.
- Corrigir o parsing de `idempotencyHeaderId` para string/null seguro, nunca booleano.

**Non-Goals:**

- Não implementar adaptadores concretos de produção (Hive, Dio, `connectivity_plus`) neste baseline; apenas os contratos e um adaptador em memória de referência.
- Não introduzir retry com backoff, dead-letter, prioridade ou contador de tentativas (o Blueprint não os possui).
- Não expor política de negócio de domínio; apenas o contrato genérico de entidade vinculada à fila.

## Decisions

### D1. Portas sobre dependências concretas

Cada dependência externa vira uma interface (classe abstrata) no pacote, consumida por construtor/DI:

| Porta | Responsabilidade | Substitui no app original |
|---|---|---|
| `QueueStorage` | gravar/listar FIFO/recuperar completo/atualizar/remover/consultar pendências | `SyncQueueLocalDatasource` |
| `QueueHttpTransport` | executar uma requisição e devolver sucesso ou erro classificado | `Dio` |
| `ConnectivityMonitor` | expor status de internet, tipo de conexão e fluxos de mudança | `internet_connection_checker_plus` + `connectivity_plus` |
| `QueueClock` | fornecer o instante atual (`now`) | `DateTime.now()` |
| `QueueIdGenerator` | gerar identificador único | `Uuid().v4()` |
| `QueueNotificationPort` | emitir notificação local de falha | `NotificationService` |
| `QueueAlertPort` | exibir alerta ao usuário | `AlertService` |
| `QueueAuthHook` | sinalizar refresh/logout e substituir a chave no 401 | `AuthInterceptor` |

**Rationale:** permite injetar fakes em memória nos testes e deixa adaptadores de produção como código opcional fora do caminho de teste. **Alternativas consideradas:** usar `Dio`/Hive/GetIt diretamente (acoplado, não testável isoladamente — rejeitado); injeção por service locator global (impede instâncias isoladas — rejeitado).

### D2. Layout por camadas com barrel público

Estrutura em `lib/src/**` espelhando as responsabilidades do Blueprint, com export único em `lib/offline_sync_queue.dart`:

- `src/models/` — `QueueItem`, `QueueFormField`, `QueueAttachment`, `QueueLinkedEntity`.
- `src/ports/` — as portas de D1.
- `src/storage/` — `QueueStorage` (contrato) + `InMemoryQueueStorage` (adaptador de referência).
- `src/http/` — `QueuedRequestClient` (enfileiramento) e resultado de envio.
- `src/services/` — `OfflineQueueManager` (worker).
- `src/connectivity/` — `ConnectivityMonitor` + estado offline por histerese (`OfflineState`).
- `src/policy/` — `QueueConfig`, `QueueSendResult`, `QueueSendPolicy`.
- `src/merge/` — `OfflineMergeHelper`.
- `src/diagnostics/` — `QueueDebugLogView` (opcional).
- `src/errors/` — exceções da fila.

**Rationale:** a organização espelha o código real (modelos/datasource/serviço, extensão HTTP, interceptor, helper e diagnóstico), tornando a extração fiel. **Alternativas:** um único arquivo (impede leitura e evolução); estrutura orientada a domínio (contraria o agnosticismo).

### D3. Separação leve/blob como detalhe interno do contrato

O contrato `QueueStorage` opera em nível de `QueueItem` (itens completos). A otimização de registrar "leve" (sem anexos) para listagem e "blobs" para anexos é responsabilidade do adaptador, não vazada na API.

- `getAllRequests()` retorna itens **sem** anexos (ordem FIFO por `timestamp` ASC).
- `getById(id)` retorna o item **completo** (faz o merge dos blobs).
- `remove(id)` descarta blobs e leve; `upsert(id, item)` substitui conteúdo (update = remove + upsert).

**Rationale:** economiza memória como no original sem expor o esquema de dois boxes. **Alternativas:** retornar sempre itens completos (simples, porém perde a economia de RAM); expor duas listas (vaza detalhe — rejeitado).

### D4. Decisão de envio como resultado puro

A decisão por item é codificada em `QueueSendResult { bool remove; bool stop; }`, produzida por uma política (`QueueSendPolicy`) que classifica a resposta do transporte:

- sucesso → `remove=true, stop=false` (atualiza chave se mudou);
- `statusCode == null` / rede / timeout / `409` / `401` → `remove=false, stop=true` (retenção + parada);
- demais status HTTP → `remove=true, stop=false` (falha permanente; notifica/alerta apenas se configurado).

**Rationale:** a política é pura e testável sem I/O; o worker apenas executa o resultado (`remove`/`break`). **Alternativas:** espalhar `if/else` no worker (difícil testar e acopla); `switch` sobre tipos de exceção (depende da tipagem concreta do transporte — rejeitado).

### D5. Enfileirar antes de tentar quando há pendência

O cliente (`QueuedRequestClient`) segue a ordem exata do Blueprint: com qualquer item pendente, persiste e sinaliza "enfileirado" sem tentar; caso contrário, tenta enviar e só persiste em falha de rede/timeout/`409`. Wi-Fi-only fora do Wi-Fi persiste com a marca e sinaliza Wi-Fi indisponível.

**Rationale:** preserva a invariante de nunca furar a ordem FIFO. **Alternativas:** tentar sempre (permite furar fila — rejeitado); fila paralela por Wi-Fi (não existe no original).

### D6. Relógio e gerador de idempotência injetados

`QueueClock` fornece o `timestamp` de enfileiramento; `QueueIdGenerator` gera a chave/id. Ambos são portas com implementações triviais e dublês determinísticos em teste.

- A chave de idempotência é `String?`, inicializada como o `id` do item; ausente/inválida desserializa como `null`, nunca `bool` (corrige o bug de `?? false`).
- A regeneração no 401 é detectada comparando a chave enviada com a devolvida pelo transporte; quando difere, o worker persiste a nova chave antes de parar.

**Rationale:** determinismo em teste (ordenamento FIFO, chaves previsíveis) e correção do tipo. **Alternativas:** gerar UUID no construtor do modelo (não injetável, impossível de prever em teste); manter `?? false` (bug de tipo — rejeitado).

### D7. Worker com guard volátil e gatilhos por inicialização

`OfflineQueueManager` expõe `init()`/`dispose()`/`processQueue()`. O guard `_isProcessingQueue` é volátil (nasce `false` a cada instância). `init()` apenas registra os gatilhos (status de internet, Wi-Fi+internet, timer periódico) e é idempotente; `dispose()` cancela tudo. `init()` não consome a fila imediatamente.

**Rationale:** fiel ao Blueprint (sem estado persistido de processamento; retomada via evento ou timer). **Alternativas:** disparar `processQueue()` em `init()` (reduz atraso de cold start, mas muda o comportamento observado — rejeitado neste baseline).

### D8. Testabilidade: adaptador em memória + teste de contrato

O baseline entrega `InMemoryQueueStorage` e fakes de transporte/conectividade. Um conjunto de testes de contrato roda sobre qualquer `QueueStorage` (em memória agora; adaptador de produção depois), garantindo paridade.

**Rationale:** os testes da lógica ficam independentes de implementação concreta e reutilizáveis quando os adaptadores reais forem adicionados. **Alternativas:** testar só o fake (não cobre futuras implementações — rejeitado).

## Risks / Trade-offs

- **[Colisão de `timestamp`] → Mitigação:** relógio injetado nos testes garante ordenação determinística; em produção a granularidade é milissegundo e o sort é estável o suficiente para o baseline.
- **[Remoção concorrente entre `getAllRequests` e `getById`] → Mitigação:** o worker trata item ausente como exceção isolada por item (log + `continue`), sem derrubar o ciclo.
- **[Enfileirar-antes-de-tentar pode reter mutações durante janela offline longa] → Mitigação:** comportamento intencional do Blueprint (ordem > latência); documentado, não alterado.
- **[Paridade fake vs. adaptador real] → Mitigação:** testes de contrato compartilhados; adaptadores reais fora do baseline.
- **[`sendOnlyInWifi` perdido no caminho de catch de rede] → Mitigação:** comportamento atual preservado (item salvo sem a marca no catch de rede); sinalizado como quirk conhecido, não corrigido neste baseline.
- **[Falhas `5xx`/`429` descartadas sem retry] → Mitigação:** fiel ao Blueprint (falha permanente); aceito como trade-off, sem perda de dados em conflito/rede (que retêm).

## Migration Plan

Não há migração: o pacote está em estado de scaffold. O baseline substitui o `Calculator` pelo export público do pacote e seus testes; nenhum consumidor existente precisa migrar. A introdução de adaptadores concretos (Hive, Dio, plugins de conectividade) é incremental e posterior, sem alterar os contratos.
