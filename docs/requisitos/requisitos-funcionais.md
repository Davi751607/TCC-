# Requisitos funcionais

**Arquitetura orientada a eventos em nuvem para rastreabilidade de processos de manutenção veicular** · TCC de Ciências da Computação · UNIFEI

A unidade de acompanhamento é a ordem de serviço (OS). Uma ocorrência registra uma passagem concreta por uma atividade ou decisão. Os nomes das atividades abaixo correspondem ao modelo da oficina, organizado nas raias de recepção e entrega, mecânico/técnico e sistema. O cliente participa por mensagens. Os identificadores do modelo estão na [matriz de rastreabilidade](matriz-rastreabilidade.md).

## Acesso e atendimento

| ID e nome | Comportamento requerido | Responsável | Prioridade | Critério de aceitação | Atividade BPMN |
|---|---|---|---|---|---|
| RF-001 · Autenticar e autorizar | Identificar o usuário e verificar seu perfil e o vínculo com a OS a cada operação. | API | Essencial | Um cliente consulta sua OS. Outra conta de cliente recebe recusa para ler a mesma OS. A recepção consegue abrir uma OS e recebe recusa ao aprovar um orçamento em nome do cliente. | Transversal às três raias e ao participante Cliente |
| RF-002 · Identificar cliente e veículo | Localizar ou cadastrar o cliente e o veículo atendido. Usar os cadastros existentes em visitas posteriores. | Recepção | Essencial | Duas visitas do mesmo cliente com o mesmo veículo recuperam os mesmos identificadores e geram OS distintas. | Cadastrar veículo e abrir OS |
| RF-003 · Abrir OS por solicitação | Registrar a solicitação recebida, a identificação do cliente e do veículo, a abertura e a pessoa que a registrou. | Recepção e API | Essencial | A abertura confirma um número de OS consultável com instante da solicitação, ocorrência inicial e responsável. Uma falha ao persistir a abertura desfaz o conjunto. | Solicitação de atendimento → Persistir abertura da OS |
| RF-004 · Registrar relato e diagnóstico | Registrar separadamente a queixa comunicada pelo cliente e a constatação técnica. | Mecânico/técnico | Essencial | O histórico exibe duas ocorrências identificáveis, cada qual com conteúdo, autoria e horário próprios. | Registrar relato do cliente → Realizar e registrar diagnóstico |

## Orçamento, decisão e peças

| ID e nome | Comportamento requerido | Responsável | Prioridade | Critério de aceitação | Atividade BPMN |
|---|---|---|---|---|---|
| RF-005 · Emitir orçamento versionado | Vincular à OS uma proposta com itens de serviço ou peça, quantidade e valor unitário. Disponibilizar a versão ao titular. | Mecânico/técnico e sistema | Essencial | O cliente consulta a versão emitida, seus itens e o total calculado. A emissão de outra versão preserva os itens e valores anteriores. | Elaborar e registrar orçamento · Disponibilizar orçamento e notificar cliente |
| RF-006 · Registrar resposta do cliente | Receber a aprovação ou reprovação da versão apresentada e registrar autor e instante da decisão. | Cliente e API | Essencial | Uma resposta à versão vigente encaminha o fluxo ao ramo correspondente. Resposta duplicada, de terceiro ou a versão anterior não produz nova decisão. | Resposta do cliente · Aprovado? · Persistir reprovação |
| RF-007 · Revisar ou cancelar | Após reprovação, registrar a escolha de revisão ou cancelamento. Na revisão, submeter a nova versão ao cliente. | Sistema e mecânico/técnico | Essencial | Uma OS reprovada pode ter versão 2 aguardando resposta. Em outro ensaio, o cancelamento encerra a OS com a reprovação preservada e impede o início do reparo. | Revisar? · Revisar e registrar orçamento · Registrar cancelamento da OS |
| RF-008 · Identificar necessidade e disponibilidade | Registrar se o reparo requer peças e, em caso positivo, discriminar peças, quantidades e resultado da verificação de disponibilidade. | Mecânico/técnico e sistema | Essencial | Um reparo sem peças alcança a execução diretamente. Um reparo com peças registra as quantidades necessárias e disponíveis, inclusive zero disponível. | Necessidade de peças? · Verificar disponibilidade das peças · Peças disponíveis? |
| RF-009 · Acompanhar reposição e reserva | Registrar solicitação, chegada e reserva das peças aplicáveis à OS. | Mecânico/técnico solicita e confirma chegada. Sistema registra reserva. | Essencial | Para uma peça indisponível, o histórico recupera solicitação, chegada e reserva em ordem. Para uma disponível, recupera a reserva sem criar uma reposição fictícia. | Solicitar reposição de peças → Confirmar chegada das peças → Reservar peças necessárias |

## Execução, inspeção e entrega

| ID e nome | Comportamento requerido | Responsável | Prioridade | Critério de aceitação | Atividade BPMN |
|---|---|---|---|---|---|
| RF-010 · Registrar ocorrências e transições | Para cada atividade ou decisão executada, registrar a OS, a sequência, o tipo, os instantes de ocorrência e registro, o responsável humano ou sistema, a descrição e o estado resultante. | API | Essencial | Duas passagens pelo reparo têm sequências distintas. O estado atual coincide com o resultado do último registro confirmado, mesmo após reinício da aplicação. | Transversal ao fluxo da OS |
| RF-011 · Documentar intervenção e consumo | Descrever o procedimento executado e vincular as quantidades de peças efetivamente usadas naquela intervenção. | Mecânico/técnico | Essencial | Ao reservar duas unidades e aplicar uma, o histórico do reparo informa consumo de uma unidade. Um reparo sem peças continua registrando o procedimento. | Executar e registrar etapas do reparo |
| RF-012 · Anexar evidência opcional | Associar cada fotografia ou vídeo recebido a uma ocorrência específica e registrar quem enviou. | Mecânico/técnico e API | Essencial | Um reparo pode ser registrado sem anexo. Após envio bem-sucedido, a consulta da ocorrência recupera o arquivo correspondente. Uma falha no envio não apresenta o arquivo como disponível. | Extensão de registro da etapa, especialmente do reparo |
| RF-013 · Registrar teste e correção | Registrar procedimento, resultado e responsável de cada teste. Direcionar a reprovação ao reparo e exigir novo teste antes da conclusão. | Mecânico/técnico e API | Essencial | Um cenário com teste reprovado, intervenção corretiva e reteste aprovado exibe os três registros. Uma tentativa de conclusão entre os dois testes é recusada. | Realizar e registrar teste final · Teste aprovado? |
| RF-014 · Concluir serviço e entregar veículo | Distinguir a conclusão técnica da entrega física, encerrando o atendimento na entrega. | Mecânico/técnico, sistema e recepção | Essencial | Após teste aprovado, a conclusão fica registrada com responsável técnico. O sistema recusa a entrega enquanto o pagamento da OS estiver pendente. Após a confirmação pela recepção, a entrega identifica atendente e instante e encerra o atendimento. | Concluir serviço → Persistir conclusão e notificar cliente → Cobrar e conferir pagamento → Entregar veículo e registrar entrega |

### Pagamento na recepção

| ID e nome | Comportamento requerido | Responsável | Prioridade | Critério de aceitação | Atividade BPMN |
|---|---|---|---|---|---|
| RF-020 · Registrar pagamento e liberar entrega | Após a conclusão da manutenção, a recepção cobra fora do sistema. Registra na OS a pendência ou confirma o recebimento com valor em reais, forma (Pix, dinheiro ou cartão), data/hora e identificação do atendente. O sistema verifica essa confirmação antes de liberar a entrega. | Recepção e API | Essencial | Com pagamento pendente, uma tentativa de entrega é recusada. Após regularização, a recepção confirma na mesma OS e consegue registrar a entrega. O histórico conserva a pendência e os cinco dados da confirmação. Repetir o caso para as três formas de pagamento. | Cobrar o serviço fora do sistema → Registrar confirmação ou pendência → Pagamento confirmado na OS? → Entregar ou aguardar regularização |

## Consulta e comunicação

| ID e nome | Comportamento requerido | Responsável | Prioridade | Critério de aceitação | Atividade BPMN |
|---|---|---|---|---|---|
| RF-015 · Reconstruir histórico | Recuperar a linha do tempo completa da OS com responsáveis, procedimentos, decisões, versões, peças, evidências e confirmação administrativa do pagamento. | Recepção e mecânico/técnico pela API | Essencial | Para a mesma OS com revisão e reteste, a consulta devolve ambas as versões e todos os testes, em sequência, com seus vínculos, inclusive em etapas sem mídia. | Transversal às atividades registradas |
| RF-016 · Consultar pelo cliente | Apresentar ao titular o andamento, o orçamento disponibilizado, as comunicações e as evidências de sua OS. | Cliente e aplicação web | Essencial | O cliente consulta o estado, abre uma fotografia de sua OS e responde à proposta vigente. Uma tentativa equivalente de acessar arquivo de outra OS é recusada. | Participante Cliente · Orçamento · Aviso de conclusão |
| RF-017 · Gerar e consultar notificações | Gerar um aviso consultável pelo cliente a cada orçamento disponibilizado e à conclusão do serviço. | Worker, API e cliente | Essencial | Com duas versões e uma conclusão, o titular encontra três avisos vinculados às ocorrências corretas. Reentregar o mesmo evento mantém a contagem. | Disponibilizar orçamento e notificar cliente · Persistir conclusão e notificar cliente |
| RF-018 · Publicar e consumir eventos | Registrar a intenção de publicar junto à operação de negócio, entregar a mensagem ao broker e processá-la com identificação estável do evento e do consumidor. | API, publicador, RabbitMQ e worker | Essencial | Após interromper e retomar a publicação, o evento pendente chega ao consumidor e pode ser localizado a partir da OS. A repetição da entrega não repete o efeito. | Apoio técnico às tarefas de notificação |
| RF-019 · Filtrar histórico | Permitir à equipe selecionar um tipo de ocorrência dentro da linha do tempo. | Recepção ou mecânico/técnico | Complementar | Em uma OS com dois testes, o filtro de teste devolve as duas ocorrências e mantém suas posições originais. | Consulta derivada do histórico |

**Recorte do protótipo.** RF-001 a RF-018 e RF-020 compõem a entrega essencial proposta. RF-019 é uma melhoria de consulta para uma iteração posterior. O portal é o canal de notificação considerado para o protótipo. A solicitação inicial pode chegar à recepção fora do portal.
