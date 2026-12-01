# offline-queue/enqueueing Specification

## Purpose

Define quando uma nova mutação de domínio é enviada imediatamente e quando é persistida na fila, garantindo que a ordem de envio nunca seja furada.

## Requirements

### Requirement: Enfileirar antes de tentar quando houver pendência

Quando existir pelo menos um item pendente na fila, o sistema SHALL persistir a nova mutação no fim da fila sem tentar enviá-la e SHALL sinalizar ao chamador que a requisição foi enfileirada.

#### Scenario: Nova mutação com fila pendente

- **WHEN** uma mutação é submetida enquanto a fila contém um item pendente
- **THEN** a mutação é persistida na fila
- **AND** nenhuma tentativa de envio é realizada
- **AND** o chamador recebe a sinalização de enfileirado

### Requirement: Enviar imediatamente quando a fila estiver vazia

Quando a fila estiver vazia e a mutação não exigir Wi-Fi, o sistema SHALL tentar enviá-la imediatamente com a chave de idempotência e SHALL retornar o resultado real do envio ao chamador.

#### Scenario: Envio imediato com sucesso

- **WHEN** uma mutação é submetida com a fila vazia e sem restrição de Wi-Fi
- **THEN** a mutação é enviada uma única vez com o cabeçalho de idempotência
- **AND** o chamador recebe o resultado de sucesso

### Requirement: Restrição Wi-Fi-only no enfileiramento

Quando uma mutação exigir Wi-Fi e a conexão atual não for Wi-Fi, o sistema SHALL persistir o item marcado como exclusivo de Wi-Fi e SHALL reportar indisponibilidade de Wi-Fi, sem tentar enviar.

#### Scenario: Mutação Wi-Fi-only fora do Wi-Fi

- **WHEN** uma mutação marcada como exclusiva de Wi-Fi é submetida sem conexão Wi-Fi
- **THEN** o item é persistido com a marca de exclusividade de Wi-Fi
- **AND** o chamador recebe a sinalização de Wi-Fi indisponível
- **AND** nenhuma tentativa de envio é realizada

### Requirement: Persistir em falha de rede ou conflito

Quando a tentativa de envio imediato falhar por falha de rede, timeout ou conflito `409`, o sistema SHALL persistir a mutação no fim da fila e SHALL sinalizar ao chamador que a requisição foi enfileirada.

#### Scenario: Falha de rede no envio imediato

- **WHEN** a fila está vazia e o envio imediato falha por queda de rede
- **THEN** a mutação é persistida na fila
- **AND** o chamador recebe a sinalização de enfileirado

#### Scenario: Conflito no envio imediato

- **WHEN** a fila está vazia e o envio imediato retorna `409`
- **THEN** a mutação é persistida na fila
- **AND** o chamador recebe a sinalização de enfileirado

### Requirement: Propagar falhas permanentes sem enfileirar

Quando o envio imediato falhar com um status HTTP que não seja conflito nem falha de rede, o sistema SHALL propagar o erro ao chamador sem persistir a mutação na fila.

#### Scenario: Erro permanente no envio imediato

- **WHEN** a fila está vazia e o envio imediato retorna um status HTTP de erro permanente
- **THEN** o erro é propagado ao chamador
- **AND** nenhum item é adicionado à fila

### Requirement: Preservar o conteúdo da mutação enfileirada

O sistema SHALL persistir, para cada item enfileirado, o método HTTP, a URL completa com os parâmetros de consulta já mesclados, o corpo ou os campos de formulário com anexos, a restrição de Wi-Fi, os textos de alerta opcionais e a chave de idempotência.

#### Scenario: Enfileirar mutação com parâmetros, corpo e anexos

- **WHEN** uma mutação com parâmetros de consulta, corpo e anexos é enfileirada
- **THEN** o item persistido contém a URL com os parâmetros mesclados
- **AND** o corpo e os anexos são recuperáveis sem perda
- **AND** a chave de idempotência fica associada ao item
