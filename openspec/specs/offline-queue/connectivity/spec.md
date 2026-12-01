# offline-queue/connectivity Specification

## Purpose

Define as fontes de conectividade, os gatilhos que retomam o processamento da fila, o ciclo de vida de listeners e a janela de modo offline por histerese.

## Requirements

### Requirement: Expor status de internet e tipo de conexão

O sistema SHALL obter o status de conectividade de internet e o tipo de conexão atual por meio de uma fonte substituível, notificando consumidores quando esses valores mudarem.

#### Scenario: Mudança de status de internet

- **WHEN** o status de conectividade de internet muda
- **THEN** os consumidores registrados são notificados com o novo status
- **AND** o status atual pode ser consultado a qualquer momento

### Requirement: Retomar ao conectar à internet

Quando o status de conectividade passar a conectado, o sistema SHALL solicitar um ciclo de processamento da fila.

#### Scenario: Internet reconectada

- **WHEN** o status de conectividade passa de desconectado para conectado
- **THEN** um ciclo de processamento da fila é solicitado

### Requirement: Retomar ao conectar em Wi-Fi

Quando a conexão passar a ser Wi-Fi e houver internet conectada, o sistema SHALL solicitar um ciclo de processamento da fila.

#### Scenario: Conexão passa a ser Wi-Fi com internet

- **WHEN** o tipo de conexão passa a Wi-Fi e a internet está conectada
- **THEN** um ciclo de processamento da fila é solicitado

### Requirement: Retomar por timer periódico

O sistema SHALL solicitar um ciclo de processamento da fila em intervalos periódicos configuráveis, como rede de segurança para retomadas que não disparem evento de conectividade.

#### Scenario: Timer de revival dispara

- **WHEN** o intervalo periódico configurado elapses
- **THEN** um ciclo de processamento da fila é solicitado

#### Scenario: Sem novo disparo após descarte

- **WHEN** o gerenciador é descartado
- **THEN** o timer periódico e os listeners de conectividade são cancelados
- **AND** nenhum novo ciclo é solicitado por esses gatilhos

### Requirement: Inicialização idempotente

Ao ser inicializado mais de uma vez, o sistema SHALL cancelar os listeners e o timer anteriores antes de registrar novos, evitando gatilhos duplicados.

#### Scenario: Reinicialização

- **WHEN** o gerenciador já inicializado é inicializado novamente
- **THEN** os registros anteriores são cancelados
- **AND** apenas um conjunto de gatilhos permanece ativo

### Requirement: Inicializar sem consumir imediatamente

A inicialização por si só SHALL NOT consumir a fila; o primeiro consumo SHALL ocorrer somente após um gatilho de conectividade ou do timer.

#### Scenario: Inicialização sem eventos

- **WHEN** o gerenciador é inicializado e nenhum evento de conectividade ou timer ocorre
- **THEN** nenhum item é enviado nem removido

### Requirement: Janela de modo offline por histerese

O sistema SHALL contabilizar falhas classificadas como offline dentro de uma janela configurável e SHALL ativar um modo offline por uma duração configurável ao atingir o limite de falhas; ao conectar em Wi-Fi com internet, SHALL encerrar o modo offline.

#### Scenario: Limite de falhas atingido

- **WHEN** o número de falhas offline dentro da janela atingir o limite configurado
- **THEN** o modo offline é ativado pela duração configurada

#### Scenario: Wi-Fi com internet encerra o modo offline

- **WHEN** a conexão passa a ser Wi-Fi com internet conectada
- **THEN** o modo offline é encerrado
- **AND** novas requisições normais deixam de ser tratadas como offline

### Requirement: Bloquear mutações normais durante modo offline

Enquanto o modo offline estiver ativo ou houver item pendente não exclusivo de Wi-Fi, o sistema SHALL tratar mutações normais como offline, encaminhando-as para enfileiramento, exceto mutações marcadas explicitamente para ignorar o modo offline.

#### Scenario: Mutação normal durante modo offline

- **WHEN** uma mutação normal é submetida enquanto o modo offline está ativo
- **THEN** a mutação é encaminhada para enfileiramento

#### Scenario: Mutação autorizada a ignorar o modo offline

- **WHEN** uma mutação marcada para ignorar o modo offline é submetida durante o modo offline
- **THEN** o bloqueio de modo offline não é aplicado a ela
