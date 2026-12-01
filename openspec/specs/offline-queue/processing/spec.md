# offline-queue/processing Specification

## Purpose

Define como a fila é consumida em ordem, quando o processamento para ou continua diante de cada tipo de falha e como o worker se protege de reentrância.

## Requirements

### Requirement: Consumo sequencial em ordem FIFO

O sistema SHALL consumir os itens um por vez, na ordem crescente do instante de enfileiramento, sem paralelismo, e SHALL remover o item após o envio bem-sucedido.

#### Scenario: Envio em ordem

- **WHEN** a fila contém itens com instantes de enfileiramento distintos e há conectividade
- **THEN** os itens são enviados do mais antigo para o mais recente
- **AND** cada item é removido após o sucesso antes do próximo ser enviado

### Requirement: Bloquear reentrância do processamento

Enquanto um ciclo de processamento estiver em andamento, o sistema SHALL ignorar novas solicitações de processamento até que o ciclo termine.

#### Scenario: Processamento solicitado durante ciclo ativo

- **WHEN** uma nova solicitação de processamento chega enquanto um ciclo está ativo
- **THEN** a nova solicitação retorna sem iniciar outro ciclo
- **AND** a fila não é consumida em paralelo

### Requirement: Não processar sem conectividade

Quando não houver conectividade de internet no início de um ciclo, o sistema SHALL encerrar o ciclo sem consumir nenhum item e SHALL liberar o bloqueio de reentrância.

#### Scenario: Ciclo iniciado sem internet

- **WHEN** um ciclo de processamento inicia sem conectividade de internet
- **THEN** nenhum item é enviado nem removido
- **AND** o ciclo termina liberando o bloqueio para o próximo gatilho

### Requirement: Pular itens Wi-Fi-only fora do Wi-Fi sem bloquear a fila

Quando um item exigir Wi-Fi e a conexão atual não for Wi-Fi, o sistema SHALL pular esse item sem removê-lo e SHALL continuar processando os demais itens elegíveis.

#### Scenario: Item Wi-Fi-only no meio da fila

- **WHEN** um item exclusivo de Wi-Fi é encontrado sem conexão Wi-Fi
- **THEN** esse item permanece na fila
- **AND** os itens seguintes elegíveis são processados normalmente

### Requirement: Reter e parar em falha de rede, timeout, conflito, não autorizado ou status nulo

Quando o envio de um item falhar por rede, timeout, `409`, `401` ou status HTTP ausente, o sistema SHALL manter o item na fila e SHALL interromper o ciclo, preservando a ordem para os itens seguintes.

#### Scenario: Falha de rede durante o envio

- **WHEN** o envio de um item falha por queda de rede ou timeout
- **THEN** o item permanece na fila
- **AND** o ciclo é interrompido sem processar os itens seguintes

#### Scenario: Conflito durante o envio

- **WHEN** o envio de um item retorna `409`
- **THEN** o item permanece na fila
- **AND** o ciclo é interrompido

#### Scenario: Não autorizado durante o envio

- **WHEN** o envio de um item retorna `401`
- **THEN** o item permanece na fila com a chave de idempotência atualizada
- **AND** o ciclo é interrompido

### Requirement: Remover falhas permanentes e continuar

Quando o envio de um item falhar com um status HTTP de erro permanente que não seja `409` nem `401`, o sistema SHALL remover o item da fila e SHALL continuar processando os itens seguintes.

#### Scenario: Erro permanente no meio da fila

- **WHEN** o envio de um item retorna um status HTTP de erro permanente
- **THEN** esse item é removido da fila
- **AND** os itens seguintes são processados normalmente

### Requirement: Notificar falha permanente apenas quando configurado

Ao remover um item por falha permanente, o sistema SHALL emitir notificação e alerta somente quando o item possuir título de alerta configurado; caso contrário, SHALL remover o item silenciosamente.

#### Scenario: Falha permanente com alerta configurado

- **WHEN** um item com título de alerta configurado é removido por falha permanente
- **THEN** uma notificação de falha e um alerta são emitidos
- **AND** o conteúdo do alerta usa o texto configurado no item quando presente

#### Scenario: Falha permanente sem alerta configurado

- **WHEN** um item sem título de alerta é removido por falha permanente
- **THEN** nenhuma notificação ou alerta é emitido
- **AND** o item é removido da fila

### Requirement: Isolar exceções inesperadas por item

Quando ocorrer uma exceção inesperada ao processar um item, o sistema SHALL registrar a falha e SHALL continuar o ciclo com os próximos itens, sem abortar o processamento.

#### Scenario: Exceção inesperada em um item

- **WHEN** o processamento de um item lança uma exceção inesperada
- **THEN** a falha é registrada
- **AND** os itens seguintes continuam sendo processados
