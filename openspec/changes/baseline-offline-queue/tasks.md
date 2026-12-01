# Tasks

## 1. Setup do pacote

- [x] 1.1 Remover a classe `Calculator` de `lib/offline_sync_queue.dart` e o teste correspondente em `test/offline_sync_queue_test.dart`; verificar com `flutter test` que o pacote ainda compila sem referências ao `Calculator`
- [x] 1.2 Criar a estrutura de diretórios `lib/src/{models,ports,storage,http,services,connectivity,policy,merge,diagnostics,errors}` e `test/src/{models,storage,http,services,connectivity,policy,merge}`; verificar com `flutter analyze` que não há erros

## 2. Modelos de dados

- [x] 2.1 Implementar `QueueAttachment` (nome, tipo, conteúdo base64) com `toJson`/`fromJson`; verificar com teste unitário de round-trip preservando nome, tipo e conteúdo
- [x] 2.2 Implementar `QueueFormField` (nome, valor textual e/ou lista de anexos, `copyWith`); verificar com teste unitário de serialização de campo com e sem anexos
- [x] 2.3 Implementar `QueueItem` com os campos do Blueprint (id, método, endpoint, body, formData, timestamp, textos de alerta, `sendOnlyInWifi`, `idempotencyHeaderId`) e getter `isFormData`; verificar com teste de `isFormData` derivado de `formData`
- [x] 2.4 Implementar `toJson`/`fromJson` de `QueueItem` com `idempotencyHeaderId` string/null seguro (nunca `false`); verificar com teste de round-trip completo e teste de registro legado sem o campo produzindo `null`
- [x] 2.5 Implementar contrato `QueueLinkedEntity` (identificador de fila opcional) com factory de desserialização; verificar com teste de uma entidade mínima implementando o contrato

## 3. Portas e erros

- [x] 3.1 Definir as portas `QueueStorage`, `QueueHttpTransport`, `ConnectivityMonitor`, `QueueClock`, `QueueIdGenerator`, `QueueNotificationPort`, `QueueAlertPort` e `QueueAuthHook` como classes abstratas em `lib/src/ports/`; verificar com `flutter analyze` que os contratos compilam
- [x] 3.2 Definir as exceções da fila (`NetworkErrorException`, `NoWifiException`, exceção genérica) em `lib/src/errors/`; verificar com `flutter analyze`

## 4. Armazenamento

- [x] 4.1 Implementar `InMemoryQueueStorage` com upsert por identificador e separação leve/blob; verificar com teste de sobrescrita por identificador existente sem duplicação
- [x] 4.2 Implementar listagem FIFO (ordem ascendente de `timestamp`) sem anexos e recuperação completa por identificador com anexos; verificar com teste de ordenação e teste de merge de blobs
- [x] 4.3 Implementar remoção (blobs e leve) e atualização sem recriar anexos obsoletos; verificar com teste de remoção descartando anexos e teste de atualização sem anexos
- [x] 4.4 Implementar consultas de pendência (qualquer item / item não exclusivo de Wi-Fi); verificar com testes de fila vazia e fila apenas Wi-Fi-only

## 5. Política de envio e configuração

- [x] 5.1 Implementar `QueueConfig` (nome do header de idempotência, status de conflito, intervalo de revival, janela e limite de falhas offline); verificar com `flutter analyze`
- [x] 5.2 Implementar `QueueSendResult { remove, stop }` e `QueueSendPolicy` que classifica sucesso, rede/timeout/`409`/`401`/status nulo e falhas permanentes; verificar com testes unitários para cada categoria de resposta
- [x] 5.3 Implementar classificação de falha offline (rede e timeouts) em função pura; verificar com testes de cada tipo de erro classificado como offline ou permanente

## 6. Cliente de enfileiramento

- [x] 6.1 Implementar `QueuedRequestClient` que, com fila vazia e sem restrição de Wi-Fi, envia imediatamente com o header de idempotência e retorna o resultado real; verificar com teste de envio imediato com sucesso
- [x] 6.2 Implementar enfileirar-antes-de-tentar quando houver pendência (persiste, não envia, sinaliza enfileirado); verificar com teste de nova mutação com fila pendente
- [x] 6.3 Implementar restrição Wi-Fi-only (persiste com a marca e sinaliza Wi-Fi indisponível sem enviar); verificar com teste de mutação Wi-Fi-only fora do Wi-Fi
- [x] 6.4 Implementar persistência em falha de rede/timeout/`409` e propagação de falhas permanentes sem enfileirar; verificar com testes de falha de rede e conflito no envio imediato, e de erro permanente não enfileirado
- [x] 6.5 Implementar serialização da mutação enfileirada (URL com query mesclada, corpo/formData com anexos, flags e chave); verificar com teste de enfileirar mutação com parâmetros, corpo e anexos sem perda

## 7. Processador da fila

- [x] 7.1 Implementar `OfflineQueueManager` com guard de reentrância volátil e verificação de conectividade no início do ciclo; verificar com teste de reentrada ignorada e teste de ciclo sem internet
- [x] 7.2 Implementar consumo sequencial FIFO (um item por vez, remover após sucesso) e salto de Wi-Fi-only fora do Wi-Fi sem bloquear; verificar com testes de ordem de envio e de item Wi-Fi-only no meio da fila
- [x] 7.3 Implementar retenção+parada para rede/timeout/`409`/`401`/status nulo, preservando a ordem; verificar com testes de cada cenário de retenção
- [x] 7.4 Implementar remoção de falhas permanentes com continuação, notificação/alerta apenas quando o item tem título configurado; verificar com testes de falha permanente com e sem alerta
- [x] 7.5 Implementar isolamento de exceções inesperadas por item (log + continuação); verificar com teste de exceção inesperada no meio da fila

## 8. Conectividade e estado offline

- [x] 8.1 Implementar contrato `ConnectivityMonitor` (status de internet, tipo de conexão e fluxos de mudança) com fake em memória; verificar com teste de notificação de mudança de status
- [x] 8.2 Implementar gatilhos de revival (internet conectada, Wi-Fi+internet, timer periódico) e inicialização idempotente; verificar com testes de cada gatilho solicitando processamento e de reinicialização sem gatilhos duplicados
- [x] 8.3 Implementar `OfflineState` com histerese (janela de falhas, limite, duração do modo offline, saída ao conectar em Wi-Fi); verificar com testes de limite atingido e de Wi-Fi encerrando o modo offline
- [x] 8.4 Implementar bloqueio de mutações normais durante modo offline ou pendência não Wi-Fi-only, exceto com flag de ignorar modo offline; verificar com testes de mutação normal bloqueada e de mutação autorizada a ignorar

## 9. Idempotência

- [x] 9.1 Implementar geração de chave (reutiliza identificador informado ou gera novo) e envio do header em toda tentativa; verificar com testes de mutação com e sem identificador, e de reenvio usando a chave atual
- [x] 9.2 Implementar regeneração e persistência da chave após `401` e manutenção da chave em `409`; verificar com testes de chave substituída persistida e de conflito preservando a chave

## 10. Merge, diagnóstico e export público

- [x] 10.1 Implementar `OfflineMergeHelper` para mesclar itens locais pendentes com lista fresca; verificar com teste de mesclagem preservando itens pendentes
- [x] 10.2 Implementar `QueueDebugLogView` mínimo que lista itens leves (endpoint/método/timestamp); verificar com teste de listagem
- [x] 10.3 Preencher o export público em `lib/offline_sync_queue.dart` com as classes do pacote; verificar com `flutter analyze` que o barrel exporta sem conflitos

## 11. Verificação de integração

- [x] 11.1 Escrever teste de integração que percorre o ciclo completo enfileirar→processar com fakes em memória, relógio e transporte falsos, sem I/O real; verificar com `flutter test` o fluxo ponta a ponta
- [x] 11.2 Executar `flutter test` e `flutter analyze` e confirmar que toda a suíte passa sem erros
