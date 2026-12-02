# Modelo relacional da manutenção veicular

A pergunta que orienta o modelo é qual atividade ocorreu, em que OS, por ação de quem e com quais procedimentos, peças e evidências. A chave **(os_id, sequencia)** identifica uma ocorrência do processo. Repetir o reparo acrescenta uma ocorrência. Uma reentrega de mensagem conserva o identificador da primeira publicação.

O [MER](mer.mmd) apresenta entidades e cardinalidades de negócio. O [esquema PostgreSQL](postgresql_schema.sql) define os tipos, as restrições locais, as referências e a visão de estado atual. As cardinalidades mínimas que dependem de várias inserções são verificadas pela operação transacional indicada abaixo.

## Cadastros e titularidade

| Relação | Atributos e interpretação | Cardinalidade e motivo |
|---|---|---|
| `cliente` | `id` identifica o titular e `nome` permite identificá-lo no atendimento. | Um cliente pode ter várias OS e, na proposta inicial, até uma conta de acesso ao portal. Pode ser cadastrado antes da ativação da conta. |
| `usuario` | `id`, `nome`, `login` normalizado e único, `senha_hash`, `perfil` e `cliente_id` opcional e único. | O perfil cliente exige o vínculo com um cliente. Recepção e técnico atuam por contas individuais. A lista fechada de três perfis dispensa uma tabela de permissões configuráveis neste protótipo. |
| `veiculo` | `id` é a chave interna. `placa` é a identificação normalizada e única proposta para o cadastro. | Um veículo pode constar em várias OS. A identificação por placa e os casos de veículo sem placa precisam de validação com a oficina. |
| `ordem_servico` | `id` identifica a OS e serve de correlação do processo. `cliente_id` e `veiculo_id` registram o atendimento. `solicitada_em` registra o instante da solicitação. | Cada OS tem um cliente atendido e um veículo. O vínculo fica na OS para preservar o titular daquele atendimento em visitas futuras. A recepção cria a OS e sua primeira ocorrência na mesma transação. |

## Histórico, estado e decisões

| Relação | Atributos e interpretação | Cardinalidade e motivo |
|---|---|---|
| `ocorrencia` | PK `(os_id, sequencia)`. `tipo` classifica a ação ou o resultado. `estado_apos` registra a situação resultante. `descricao` guarda relato, achado, procedimento, justificativa ou observação do teste. `ocorrida_em` situa o fato e `registrada_em` situa a gravação. `usuario_id` identifica o autor humano. Valor nulo identifica execução automática pelo sistema. | Uma OS aberta tem uma ou mais ocorrências. Um usuário pode atuar em várias. Os campos opcionais `valor_pago` (reais, duas casas decimais) e `forma_pagamento` são obrigatórios exclusivamente na confirmação do pagamento. Etapas repetidas mantêm a mesma OS e recebem números distintos. O tipo de teste já expressa aprovação ou reprovação. |
| `orcamento` | PK/FK `(os_id, sequencia)` aponta para a emissão técnica. `versao` é única dentro da OS. | Uma emissão tem um orçamento. A revisão cria nova emissão com outra sequência e versão. A ocorrência registra o motivo da revisão. |
| `item_orcamento` | PK `(os_id, seq_orcamento, item)`. `descricao` preserva o texto apresentado, `quantidade` e `valor_unitario` preservam a composição do preço. `peca_id` identifica o item de peça. Sem peça, o item é um serviço. | Uma versão emitida contém um ou mais itens. Uma peça pode aparecer em várias versões. O total apresentado é a soma dos subtotais, arredondando cada produto quantidade × valor unitário a centavos. |
| `resposta_orcamento` | PK/FK `(os_id, sequencia)` aponta para a ocorrência de decisão. FK `(os_id, seq_orcamento)` identifica a emissão respondida. | Cada versão recebe no máximo uma resposta. Aprovação ou reprovação, autoria e instante vêm da ocorrência da resposta. A FK composta impede responder a orçamento de outra OS. |

**Estado para consulta.** A visão `estado_atual_os(os_id, sequencia, estado_apos)` seleciona a maior sequência confirmada de cada OS. Assim, consultar o andamento é uma operação direta e consultar a trajetória continua possível. `sequencia` ordena o registro confirmado. Os dois instantes, armazenados com fuso, permitem reconhecer um lançamento tardio.

**Pagamento e entrega.** A conclusão técnica coloca a OS em `aguardando_pagamento`. A cobrança e o pagamento ocorrem fora do sistema. A recepção registra uma ocorrência `pagamento_pendente` se o recebimento estiver pendente. Na regularização, acrescenta uma ocorrência `pagamento_confirmado` com `os_id`, `valor_pago`, `forma_pagamento` (Pix, dinheiro ou cartão), `ocorrida_em` (data/hora da confirmação) e `usuario_id` (atendente autenticado). O novo estado é `aguardando_entrega`. A confirmação também pode ser registrada diretamente quando o cliente paga no primeiro atendimento. A pendência, quando existente, permanece no histórico.

O índice único parcial admite uma confirmação por OS. As restrições da ocorrência exigem os dados do recebimento. Um gatilho verifica o perfil da recepção e a conclusão anterior antes de aceitar o registro administrativo. Ao inserir a entrega, verifica a existência de confirmação anterior na mesma OS. O pagamento usa o histórico existente e a consulta é síncrona no PostgreSQL.

**Gravação concorrente.** A API bloqueia a linha da OS antes de obter a próxima sequência, conferir o estado anterior, a identidade, a versão vigente e a transição admitida pelo BPMN. Valida tipo, descrição e dados específicos, atribui a sequência e confirma ocorrência, detalhes e eventual evento em uma transação. Uma resposta à versão anterior é recusada inclusive se chegar após uma revisão. Operações técnicas assíncronas de notificação não avançam o estado da OS. Cancelamento e entrega encerram as transições.

**Preservação.** As credenciais de execução terão somente leitura e inserção sobre o histórico, versões, itens, respostas, usos de peça e associações de evidência. A API vincula os detalhes da intervenção durante seu registro. Anexos posteriores identificam remetente e instante próprios. A permissão de atualização do publicador incide apenas sobre o controle de entrega da Outbox. Provisionamento de papéis e credenciais pertence à implantação. O DDL inicial define a estrutura e depende dessas regras transacionais e permissões para garantir o histórico completo.

## Peças e evidências

| Relação | Atributos e interpretação | Cardinalidade e motivo |
|---|---|---|
| `peca` | `id`, `codigo` único e `nome` identificam o componente. | Uma peça pode ser orçada e participar de várias ocorrências. O catálogo permite reconhecer a mesma peça na previsão, reserva e aplicação. |
| `peca_ocorrencia` | PK `(os_id, sequencia, peca_id)` e `quantidade`. O tipo da ocorrência define se a quantidade representa necessidade, disponibilidade observada, reposição, chegada, reserva ou consumo no reparo. | Uma ocorrência pode mencionar várias peças e uma peça aparece em muitas ocorrências. A API aceita zero somente em verificação de disponibilidade e exige quantidade positiva nos demais usos. A consulta de consumo seleciona exclusivamente ocorrências de reparo. |
| `evidencia` | `id`, FK `(os_id, sequencia)`, `enviada_por`, `enviada_em`, `chave_objeto` única, `tipo_mime` e `tamanho_bytes`. A chave é uma referência estável a um objeto privado e imutável. | Cada anexo pertence a uma passagem da etapa e tem um remetente. Cada ocorrência admite zero ou mais anexos. A API valida o conteúdo, confirma a gravação externa e então persiste os metadados. Em falha intermediária, reconcilia objetos órfãos antes de expor o anexo. |

Para RF-008, a origem do saldo disponível precisa ser validada. A proposta inicial registra a quantidade observada para cada peça necessária. A API compara necessidade e disponibilidade por peça. Quando há falta, o técnico registra reposição e chegada antes da reserva. O protótipo documenta essas decisões por OS. O estoque global e a aquisição comercial exigiriam outro escopo.

## Eventos e notificações

| Relação | Atributos e interpretação | Cardinalidade e motivo |
|---|---|---|
| `evento_outbox` | `evento_id` é um UUID gerado uma única vez pela aplicação. `os_id` e `sequencia` formam a FK para a origem. `tipo`, `versao_contrato` e `criado_em` completam o envelope. `publicado_em`, `tentativas` e `ultimo_erro` controlam o envio. | Uma ocorrência pode originar eventos de tipos diferentes, cada tipo uma só vez. No protótipo, emissão de orçamento e conclusão técnica originam, respectivamente, `orcamento.disponibilizado` e `servico.concluido`. As demais ocorrências já integram o histórico persistente. |
| `evento_processado` | PK `(consumidor, evento_id)` e `processado_em`. `consumidor` identifica a função lógica, comum às réplicas de um worker. | Um evento admite uma marca por consumidor. A marca e o efeito são confirmados juntos. Reentrega após o commit encontra a marca existente. |
| `notificacao` | `evento_id` é PK e FK para o evento. `mensagem` guarda o texto do aviso e `criada_em` registra a disponibilização no portal. | Cada evento notificável pode gerar até um aviso para o titular da OS de origem. O destinatário é obtido pelo vínculo imutável do atendimento. Zero avisos corresponde a processamento ainda pendente ou falho. |

O publicador lê eventos com `publicado_em` nulo. A mensagem leva identificador, tipo, versão, OS, sequência e instante da criação. Seu conteúdo pode ser reconstruído dos campos imutáveis sem consultar o estado atual. O publicador marca o envio após confirmação de roteamento e publicação. Uma falha entre confirmação e gravação pode repetir a entrega. O worker insere a marca exclusiva e gera o aviso na mesma transação. Em conflito de chave de consumo, reconhece uma reentrega já confirmada. O reconhecimento ao RabbitMQ ocorre depois do commit.

**Correlação consultável.** Partindo da OS, a chave composta recupera os detalhes da ocorrência e seus eventos. O UUID leva aos consumidores e ao aviso. O histórico é consultado independentemente do estado da fila. A retenção da Outbox nesta proposta preserva os eventos referenciados por avisos e marcas de consumo. Uma futura política de expurgo deverá preservar essa correlação.

## Índices e limites de consistência

A PK de ocorrência atende à ordenação por OS e à leitura reversa da última sequência. O índice de OS por cliente apoia o portal. O índice de evidência por ocorrência evita examinar arquivos de outras etapas. O índice parcial da Outbox restringe a busca do publicador a eventos pendentes. As restrições únicas de versão, resposta, origem do evento e processamento também protegem contra duplicação.

A transação de abertura exige uma ocorrência inicial e a emissão exige ao menos um item. As chaves compostas verificam a OS de origem. O tipo compatível com cada detalhe, o perfil do responsável, a versão vigente, as transições do BPMN e os totais de peças são regras da API. Exemplo de verificação do núcleo da pesquisa: selecionar uma OS com revisão de orçamento e reteste, percorrer as ocorrências por sequência e recuperar os detalhes por suas chaves, mantendo inclusive as ocorrências sem peças, anexos ou eventos. As consultas aos detalhes devem preservar as ocorrências sem associação e evitar multiplicar peças por anexos em junções de um para muitos.
