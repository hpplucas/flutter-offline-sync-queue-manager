# offline-queue/storage Specification

## Purpose

Define o contrato de armazenamento da fila: gravação com upsert, listagem leve em ordem FIFO, recuperação completa com anexos, atualização, remoção e consultas de pendência.

## Requirements

### Requirement: Gravar por identificador com upsert

O sistema SHALL gravar cada item usando seu identificador como chave, de modo que gravar um item com identificador já existente substitua o conteúdo anterior.

#### Scenario: Gravação de identificador existente

- **WHEN** um item é gravado com um identificador que já existe no armazenamento
- **THEN** o conteúdo anterior é substituído
- **AND** não há duplicação do identificador na listagem

### Requirement: Listar em ordem FIFO sem anexos

O sistema SHALL listar os itens persistidos em ordem crescente do instante de enfileiramento, retornando registros leves sem os anexos, e SHALL permitir recuperar os anexos sob demanda pelo identificador.

#### Scenario: Listagem ordenada

- **WHEN** a fila contém itens gravados em instantes diferentes
- **THEN** a listagem os retorna do mais antigo para o mais recente
- **AND** os registros retornados não incluem os anexos

#### Scenario: Recuperação completa de um item

- **WHEN** um item com anexos é recuperado pelo identificador
- **THEN** o item retornado inclui os anexos previamente gravados

### Requirement: Separar registro leve de anexos

O sistema SHALL manter os anexos separados do registro leve do item, de modo que a listagem não carregue os anexos e a remoção do item descarte ambos os registros.

#### Scenario: Remoção descarta anexos

- **WHEN** um item com anexos é removido
- **THEN** o registro leve e os anexos associados deixam de existir
- **AND** uma recuperação posterior desse identificador não retorna o item

### Requirement: Atualizar sem recriar dados obsoletos

O sistema SHALL atualizar um item substituindo integralmente seu conteúdo, de modo que um item atualizado sem anexos não reutilize anexos de uma versão anterior.

#### Scenario: Atualização sem anexos

- **WHEN** um item que possuía anexos é atualizado sem anexos
- **THEN** os anexos antigos são descartados
- **AND** a recuperação posterior retorna o item sem anexos

### Requirement: Consultar pendências

O sistema SHALL informar se existe ao menos um item pendente e SHALL informar se existe ao menos um item pendente que não seja exclusivo de Wi-Fi.

#### Scenario: Fila vazia

- **WHEN** o armazenamento não contém itens
- **THEN** a consulta de pendência indica ausência de itens
- **AND** a consulta de itens não exclusivos de Wi-Fi indica ausência

#### Scenario: Fila apenas com itens exclusivos de Wi-Fi

- **WHEN** o armazenamento contém apenas itens exclusivos de Wi-Fi
- **THEN** a consulta de pendência indica presença de itens
- **AND** a consulta de itens não exclusivos de Wi-Fi indica ausência

### Requirement: Serialização round-trip fiel

O sistema SHALL serializar e reconstruir itens preservando método, URL, corpo ou campos de formulário, anexos, instante de enfileiramento, restrição de Wi-Fi, textos de alerta e chave de idempotência.

#### Scenario: Reconstrução de item completo

- **WHEN** um item completo é serializado e depois reconstruído
- **THEN** todos os atributos observáveis são equivalentes aos originais
- **AND** os anexos mantêm nome, tipo e conteúdo
