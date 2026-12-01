# offline_sync_queue

Fila de requisições offline **agnóstica de domínio** para Flutter/Dart. Persiste mutações quando o dispositivo está sem rede, garante ordem FIFO por `timestamp`, envia com idempotência e respeita a restrição de Wi-Fi.

O pacote não conhece nenhum modelo de negócio: toda integração externa (HTTP, persistência, conectividade, relógio, geração de IDs, notificações e autenticação) é injetada por contratos (portas), o que mantém a biblioteca 100% testável com dublês em memória.

## Visão geral da arquitetura

### Agnóstica de domínio, baseada em portas

Toda dependência externa é um contrato implementado pelo app consumidor:

| Porta | Responsabilidade |
|---|---|
| `QueueStorage` | persistir, listar (FIFO), recuperar, atualizar e remover itens |
| `QueueHttpTransport` | executar uma requisição e devolver `QueueHttpResponse` |
| `ConnectivityMonitor` | expor status de internet, tipo de conexão e fluxos de mudança |
| `QueueClock` | fornecer o instante de enfileiramento |
| `QueueIdGenerator` | gerar identificadores únicos |
| `QueueNotificationPort` / `QueueAlertPort` | notificar o usuário em falha permanente |
| `QueueAuthHook` | rotacionar a chave de idempotência após `401` |

O pacote inclui adaptadores de referência `InMemoryQueueStorage` e `InMemoryConnectivityMonitor`, usados nos testes e em exemplos.

### FIFO por timestamp

`QueueItem` carrega `timestamp` (milissegundos desde a época). `QueueStorage.getAllRequests()` deve devolver os itens em ordem crescente de `timestamp`, e `OfflineQueueManager` consome um item por vez, sempre nessa ordem. O `QueuedRequestClient` também só tenta envio imediato quando a fila está vazia, preservando a ordem.

### Idempotência

- Cada item recebe uma chave `idempotencyHeaderId` (inicialmente igual ao `id` gerado).
- O transporte envia essa chave no header definido por `QueueConfig.idempotencyHeaderName` (padrão `X-Idempotency-Key`).
- Se a resposta trouxer uma chave diferente em `QueueHttpResponse.idempotencyHeaderId`, ela é persistida no item.
- Em `401`, o `QueueAuthHook.onUnauthorized` pode devolver uma nova chave, também persistida antes de nova tentativa.
- `QueueItem.fromJson` trata a chave como `String?`, nunca como booleano.

### Retenção/parada vs. remoção

A decisão de cada tentativa é um `QueueSendResult` puro com dois flags:

- `remove`: remover o item da fila.
- `stop`: interromper o ciclo atual.

Essa separação permite retentar itens que ainda podem ser enviados sem descartar dados, e remover apenas o que falhou de forma definitiva.

### Wi-Fi-only e conectividade

- Itens com `sendOnlyInWifi = true` são pulados quando a conexão não é `ConnectionType.wifi`, **sem bloquear** o restante da fila.
- `OfflineState` aplica histerese: conta falhas de rede/timeout dentro de `offlineWindowDuration`; ao atingir `offlineTriggerAttempts`, ativa o modo offline por `offlineModeDuration`. Conectar ao Wi-Fi com internet limpa o estado.

## Instalação

Adicione o pacote como dependência (caminho local, git ou publicação no seu registry):

```yaml
dependencies:
  flutter:
    sdk: flutter
  offline_sync_queue:
    path: ../offline_sync_queue
```

Importe o barril público:

```dart
import 'package:offline_sync_queue/offline_sync_queue.dart';
```

## Exemplo de uso

O exemplo usa apenas contratos e adaptadores reais do pacote. Implemente o transporte conforme sua stack HTTP; lance `NetworkErrorException` em falhas de rede e timeouts, e devolva erros HTTP normalmente em `QueueHttpResponse`.

```dart
import 'package:offline_sync_queue/offline_sync_queue.dart';

class HttpTransport implements QueueHttpTransport {
  @override
  Future<QueueHttpResponse> send(QueueItem request) async {
    // Converta request.method, request.endpoint, request.body/formData
    // em uma chamada real e devolva o resultado.
    // Em falha de rede ou timeout, lance NetworkErrorException.
    final String? key = request.idempotencyHeaderId; // envie no header configurado
    return const QueueHttpResponse(statusCode: 200, idempotencyHeaderId: key);
  }
}

class SystemClock implements QueueClock {
  @override
  DateTime now() => DateTime.now();
}

class SequentialIdGenerator implements QueueIdGenerator {
  int _counter = 0;

  @override
  String generate() => 'req-${++_counter}';
}

Future<void> main() async {
  final storage = InMemoryQueueStorage();
  final connectivity = InMemoryConnectivityMonitor();
  final transport = HttpTransport();

  final client = QueuedRequestClient(
    storage: storage,
    transport: transport,
    connectivity: connectivity,
    clock: SystemClock(),
    idGenerator: SequentialIdGenerator(),
  );

  final manager = OfflineQueueManager(
    storage: storage,
    transport: transport,
    connectivity: connectivity,
  );

  manager.init(); // registra os gatilhos de processamento

  try {
    final QueuedRequestResult result = await client.submit(
      method: 'POST',
      url: 'https://api.example.com/notes',
      queryParameters: <String, dynamic>{'draft': true},
      body: <String, dynamic>{'title': 'Minha nota'},
      sendOnlyInWifi: true,
      msgAlertError: 'Falha ao enviar nota',
      msgAlertContent: 'Tente novamente mais tarde.',
    );

    if (result.isSent) {
      // enviado imediatamente
    } else if (result.isEnqueued) {
      // persistido na fila para envio posterior
    } else if (result.isWifiUnavailable) {
      // persistido, aguardando Wi-Fi
    } else if (result.isFailed) {
      // falha permanente, não foi enfileirado
    }
  } finally {
    manager.dispose();
  }
}
```

Para inspecionar a fila em desenvolvimento, use `QueueDebugLogView(storage: storage)`. Para preservar entidades criadas offline ao substituir um cache por uma lista recém-buscada, use `OfflineMergeHelper().merge(...)` com entidades que implementem `QueueLinkedEntity`.

## Políticas de resposta e erro

### Envio imediato (`QueuedRequestClient.submit`)

| Situação | Comportamento |
|---|---|
| Fila vazia, sem restrição de Wi-Fi, `2xx` | `sent` — retorna a resposta |
| Já existe item pendente, modo offline ativo ou item Wi-Fi-only sem Wi-Fi | `enqueued` / `wifiUnavailable` — persiste sem tentar |
| Falha de rede, timeout, status nulo ou conflito (`409` por padrão) | `enqueued` — persiste para nova tentativa |
| Outro erro HTTP (ex.: `400`, `500`) | `failed` — não persiste |

`requestId` pode ser informado para reutilizar o mesmo `id` como chave de idempotência. `ignoreOfflineMode: true` ignora o bloqueio do `OfflineState`.

### Processamento da fila (`OfflineQueueManager`)

| Resultado | `remove` | `stop` | Significado |
|---|---|---|---|
| `QueueSendResult.success` | `true` | `false` | sucesso; remove e continua |
| `QueueSendResult.retainAndStop` | `false` | `true` | rede/timeout/`401`/`409`/status nulo; mantém e para o ciclo |
| `QueueSendResult.removeAndContinue` | `true` | `false` | falha permanente; remove e continua |

Falhas permanentes com `msgAlertError` preenchido disparam, quando configurados, `QueueNotificationPort.notifyFailure` e `QueueAlertPort.showAlert`. Exceções inesperadas por item são isoladas: `onItemError` é chamado e o ciclo continua. Um guard volátil (`isProcessing`) impede reentrância.

## Gatilhos de processamento

`OfflineQueueManager.init()` registra (e `dispose()` cancela) três gatilhos:

1. **Internet conectada** — `onInternetStatusChanged` para `InternetStatus.connected`.
2. **Wi-Fi com internet** — `onConnectionTypeChanged` para `ConnectionType.wifi` quando há internet.
3. **Timer periódico** — a cada `QueueConfig.queueRevivalInterval` (padrão 30s).

`init()` é idempotente (rechamadas não duplicam gatilhos) e **não** consome a fila por si só. O consumo também pode ser disparado manualmente com `processQueue()`.

## Configuração

`QueueConfig` centraliza os ajustes:

| Campo | Padrão | Uso |
|---|---|---|
| `idempotencyHeaderName` | `X-Idempotency-Key` | nome do header de idempotência |
| `conflictStatusCode` | `409` | status tratado como conflito (reter/parar) |
| `queueRevivalInterval` | `30s` | intervalo do timer de revival |
| `offlineWindowDuration` | `1min` | janela para contar falhas offline |
| `offlineTriggerAttempts` | `5` | falhas na janela para ativar modo offline |
| `offlineModeDuration` | `5min` | duração do modo offline |

## Evolução planejada via OpenSpec

O baseline é intencionalmente enxuto e é especificado por mudanças OpenSpec em `openspec/` (capabilities `offline-queue/enqueueing`, `processing`, `idempotency`, `storage` e `connectivity`). A evolução planejada cobre:

- **Observabilidade** — instrumentação do ciclo e das tentativas para diagnóstico em produção, além da view de debug atual.
- **Transporte e conectividade plugáveis de produção** — adaptadores concretos (HTTP, disco e plugins de plataforma) implementando os mesmos contratos, mantendo o núcleo testável.
- **Política de retry/dead-letter** — contador de tentativas, backoff e fila de mensagens mortas para tratar falhas permanentes sem descartá-las silenciosamente.

Esses itens são não-objetivos do baseline e serão introduzidos incrementalmente sem quebrar as portas existentes.

## Qualidade

```bash
flutter analyze
flutter test
```

Os testes cobrem modelos, armazenamento, enfileiramento, processamento, idempotência, políticas, conectividade, merge, diagnóstico e um ciclo de integração completo — sem rede, disco, plugins de plataforma ou relógio real.
