# Proposal

## Why

O pacote `offline_sync_queue` existe hoje apenas como scaffold. É preciso estabelecer a linha de base de uma fila offline de requisições totalmente agnóstica de domínio, que preserve o comportamento real descrito no Blueprint (FIFO, retenção/remoção por tipo de falha, idempotência persistida e Wi-Fi-only) e seja 100% testável com `flutter test` usando dublês em memória, sem rede real ou disco.

## What Changes

- Introduz os modelos de dados da fila (item, campo de formulário, anexo e entidade vinculada) com serialização round-trip segura.
- Introduz o contrato de persistência da fila com adaptador em memória, separação entre registro leve e blobs, ordenação FIFO e atualização/remoção idempotentes.
- Introduz o cliente de enfileiramento: tenta enviar somente quando a fila está vazia e sem restrição de Wi-Fi; caso contrário enfileira antes de tentar e sinaliza "enfileirado" ao chamador.
- Introduz o processador da fila: consumo sequencial por timestamp, bloqueio de reentrância, retenção+parada para falhas de rede/timeout/409/401/status nulo, remoção em falhas permanentes e salto de itens Wi-Fi-only fora do Wi-Fi sem bloquear a fila.
- Introduz idempotência persistida: chave gerada no enfileiramento, enviada em header configurável, regenerada após 401 e persistida no item; corrige o bug de tipo em `fromJson` de `idempotencyHeaderId` (string/null seguro, nunca `false`).
- Introduz monitor de conectividade abstrato e os três gatilhos de revival (status de internet, conexão Wi-Fi e timer periódico), mais a histerese de janela offline.
- Define contratos (portas) para transporte HTTP, persistência, conectividade, relógio, geração de idempotência, notificação e alerta, de modo que todo o comportamento seja exercitável com fakes.
- Adiciona testes unitários por camada cobrindo os cenários do Blueprint com implementações em memória, sem I/O real.

## Capabilities

### New Capabilities

- `offline-queue/enqueueing`: decisão de enviar versus enfileirar, ordenação FIFO na entrada, restrição Wi-Fi-only e sinalização de resultado ao chamador.
- `offline-queue/processing`: consumo sequencial da fila, bloqueio de reentrância, política de retenção/parada versus remoção/continuação e tratamento de exceções por item.
- `offline-queue/idempotency`: geração, envio, regeneração no 401 e persistência da chave de idempotência, incluindo parsing tolerante de registros legados.
- `offline-queue/storage`: contrato de armazenamento, modelo leve/blob, upsert, remoção em ordem segura e listagem FIFO.
- `offline-queue/connectivity`: abstração de conectividade, gatilhos de processamento e janela de modo offline por histerese.

### Modified Capabilities

_Nenhuma capability existente; o projeto não possui specs anteriores._

## Impact

- Novo código em `lib/src/**` organizado por camadas (modelos, armazenamento, serviços, http, conectividade, política, portas, merge, diagnóstico, erros) e export público em `lib/offline_sync_queue.dart`.
- Novos testes em `test/**` executáveis via `flutter test`, usando fakes em memória e um transporte HTTP falso; nenhum teste depende de rede, disco, plugins de plataforma ou relógio real.
- Dependências: nenhuma dependência de runtime obrigatória além do Flutter SDK; bibliotecas concretas (HTTP, persistência em disco, conectividade de plataforma) ficam atrás de contratos, com adaptadores opcionais fora do caminho de teste.
- Remove o exemplo `Calculator` do scaffold.
