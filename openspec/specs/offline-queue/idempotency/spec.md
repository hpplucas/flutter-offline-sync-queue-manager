# offline-queue/idempotency Specification

## Purpose

Define como a chave de idempotência é gerada, enviada, regenerada após não autorização e persistida entre reinicializações, além do parsing tolerante de registros legados.

## Requirements

### Requirement: Gerar chave de idempotência no enfileiramento

O sistema SHALL associar a cada item uma chave de idempotência igual ao identificador informado pelo chamador ou, na ausência dele, a um identificador único recém-gerado.

#### Scenario: Mutação sem identificador informado

- **WHEN** uma mutação é enfileirada sem identificador informado pelo chamador
- **THEN** um identificador único é gerado
- **AND** a chave de idempotência inicial do item é igual a esse identificador

#### Scenario: Mutação com identificador informado

- **WHEN** uma mutação é enfileirada com identificador informado pelo chamador
- **THEN** a chave de idempotência inicial do item é igual a esse identificador

### Requirement: Enviar a chave em toda tentativa

O sistema SHALL enviar a chave de idempotência atual do item em um cabeçalho de nome configurável, tanto no envio imediato quanto em cada retentativa do processamento.

#### Scenario: Reenvio usa a chave atual

- **WHEN** um item persistido é reenviado em um ciclo de processamento
- **THEN** o envio inclui o cabeçalho de idempotência com a chave atual do item

### Requirement: Regenerar e persistir a chave após não autorização

Quando o envio de um item resultar em `401` e a camada de autenticação substituir a chave de idempotência, o sistema SHALL persistir a nova chave no item antes de encerrar o ciclo, de modo que retentativas e reinicializações usem a chave atualizada.

#### Scenario: Chave substituída após `401`

- **WHEN** o envio de um item retorna `401` e a camada de autenticação define uma nova chave de idempotência
- **THEN** a nova chave é persistida no item
- **AND** uma retentativa posterior usa a chave atualizada

### Requirement: Manter a chave em conflito

Quando o envio de um item resultar em `409`, o sistema SHALL manter a chave de idempotência atual do item, permitindo que a retentativa futura use a mesma chave.

#### Scenario: Conflito preserva a chave

- **WHEN** o envio de um item retorna `409`
- **THEN** a chave de idempotência do item não é alterada
- **AND** a retentativa futura reutiliza a mesma chave

### Requirement: Persistir a chave entre reinicializações

O sistema SHALL persistir a chave de idempotência como parte do item, de modo que um item remanescente após reinicialização seja reenviado com a mesma chave.

#### Scenario: Retomada após reinicialização

- **WHEN** um item permanece na fila após reinicialização do processo
- **THEN** o item é reconstruído com a chave de idempotência persistida
- **AND** o reenvio usa essa mesma chave

### Requirement: Parsing tolerante da chave de idempotência

Ao reconstruir um item a partir de dados persistidos, o sistema MUST produzir uma chave de idempotência do tipo texto ou nulo, MUST NOT produzir um valor booleano a partir de um campo ausente ou inválido e SHALL tratar o campo ausente como nulo.

#### Scenario: Registro legado sem a chave

- **WHEN** um item persistido não contém o campo de chave de idempotência
- **THEN** a chave reconstruída é nula
- **AND** nenhum valor booleano é produzido

#### Scenario: Campo de chave com tipo inválido

- **WHEN** o campo de chave de idempotência persistido não é um texto
- **THEN** a chave reconstruída é nula
- **AND** a desserialização do item não falha por causa desse campo
