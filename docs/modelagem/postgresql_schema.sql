-- Proposta inicial. Aplicar a um banco vazio de avaliação.
BEGIN;

CREATE TABLE cliente (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome text NOT NULL CHECK (btrim(nome) <> '')
);

CREATE TABLE usuario (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome text NOT NULL CHECK (btrim(nome) <> ''),
    login text NOT NULL UNIQUE CHECK (login = lower(btrim(login)) AND login <> ''),
    senha_hash text NOT NULL,
    perfil text NOT NULL CHECK (perfil IN ('cliente', 'recepcao', 'tecnico')),
    cliente_id bigint UNIQUE REFERENCES cliente(id),
    CHECK ((perfil = 'cliente') = (cliente_id IS NOT NULL))
);

CREATE TABLE veiculo (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    placa text NOT NULL UNIQUE CHECK (placa = upper(btrim(placa)) AND placa <> '')
);

CREATE TABLE ordem_servico (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cliente_id bigint NOT NULL REFERENCES cliente(id),
    veiculo_id bigint NOT NULL REFERENCES veiculo(id),
    solicitada_em timestamptz NOT NULL
);

CREATE TABLE ocorrencia (
    os_id bigint NOT NULL REFERENCES ordem_servico(id),
    sequencia integer NOT NULL CHECK (sequencia > 0),
    tipo text NOT NULL CHECK (tipo IN (
        'abertura', 'relato', 'diagnostico', 'orcamento_emitido',
        'orcamento_aprovado', 'orcamento_reprovado', 'cancelamento',
        'pecas_necessarias', 'pecas_dispensadas', 'disponibilidade',
        'reposicao_solicitada', 'chegada', 'reserva', 'reparo',
        'teste_aprovado', 'teste_reprovado', 'conclusao',
        'pagamento_pendente', 'pagamento_confirmado', 'entrega'
    )),
    estado_apos text NOT NULL CHECK (estado_apos IN (
        'aberta', 'em_diagnostico', 'aguardando_cliente', 'em_revisao',
        'em_planejamento', 'aguardando_pecas', 'em_reparo',
        'em_inspecao', 'aguardando_pagamento', 'aguardando_entrega', 'encerrada', 'cancelada'
    )),
    descricao text NOT NULL CHECK (btrim(descricao) <> ''),
    ocorrida_em timestamptz NOT NULL,
    registrada_em timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    -- NULL identifica execução automática pelo sistema de manutenção.
    usuario_id bigint REFERENCES usuario(id),
    valor_pago numeric(12,2),
    forma_pagamento text,
    CHECK (
        (tipo = 'pagamento_confirmado' AND estado_apos = 'aguardando_entrega'
            AND usuario_id IS NOT NULL AND valor_pago IS NOT NULL
            AND valor_pago > 0 AND valor_pago <> 'NaN'::numeric
            AND forma_pagamento IS NOT NULL AND forma_pagamento IN ('pix', 'dinheiro', 'cartao'))
        OR (tipo <> 'pagamento_confirmado' AND valor_pago IS NULL AND forma_pagamento IS NULL)
    ),
    CHECK (tipo NOT IN ('conclusao', 'pagamento_pendente') OR estado_apos = 'aguardando_pagamento'),
    CHECK (tipo <> 'entrega' OR estado_apos = 'encerrada'),
    PRIMARY KEY (os_id, sequencia)
);

-- A confirmação administrativa é única por OS, inclusive em um reenvio concorrente.
CREATE UNIQUE INDEX ocorrencia_pagamento_confirmado_idx ON ocorrencia (os_id)
WHERE tipo = 'pagamento_confirmado';

-- A recepção registra na própria OS. A entrega depende de confirmação anterior.
CREATE FUNCTION validar_pagamento_entrega() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    PERFORM 1 FROM ordem_servico WHERE id = NEW.os_id FOR UPDATE;
    IF NEW.tipo IN ('pagamento_pendente', 'pagamento_confirmado') THEN
        IF NOT EXISTS (SELECT 1 FROM usuario WHERE id = NEW.usuario_id AND perfil = 'recepcao')
           OR NOT EXISTS (SELECT 1 FROM ocorrencia WHERE os_id = NEW.os_id
                          AND sequencia < NEW.sequencia AND tipo = 'conclusao') THEN
            RAISE EXCEPTION 'O pagamento exige conclusão anterior da OS e registro pela recepção.';
        END IF;
        IF NEW.tipo = 'pagamento_pendente' AND EXISTS (
            SELECT 1 FROM ocorrencia WHERE os_id = NEW.os_id AND tipo = 'pagamento_confirmado'
        ) THEN
            RAISE EXCEPTION 'O pagamento desta OS já foi confirmado.';
        END IF;
    ELSIF NOT EXISTS (SELECT 1 FROM ocorrencia WHERE os_id = NEW.os_id
                      AND sequencia < NEW.sequencia AND tipo = 'pagamento_confirmado') THEN
        RAISE EXCEPTION 'Entrega pendente de confirmação do pagamento desta OS.';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER conferir_pagamento_antes_da_entrega BEFORE INSERT ON ocorrencia
FOR EACH ROW WHEN (NEW.tipo IN ('pagamento_pendente', 'pagamento_confirmado', 'entrega'))
EXECUTE FUNCTION validar_pagamento_entrega();

CREATE VIEW estado_atual_os AS
SELECT DISTINCT ON (os_id) os_id, sequencia, estado_apos
FROM ocorrencia
ORDER BY os_id, sequencia DESC;

CREATE TABLE orcamento (
    os_id bigint NOT NULL,
    sequencia integer NOT NULL,
    versao integer NOT NULL CHECK (versao > 0),
    PRIMARY KEY (os_id, sequencia),
    UNIQUE (os_id, versao),
    FOREIGN KEY (os_id, sequencia) REFERENCES ocorrencia(os_id, sequencia)
);

CREATE TABLE peca (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo text NOT NULL UNIQUE CHECK (btrim(codigo) <> ''),
    nome text NOT NULL CHECK (btrim(nome) <> '')
);

CREATE TABLE item_orcamento (
    os_id bigint NOT NULL,
    seq_orcamento integer NOT NULL,
    item integer NOT NULL CHECK (item > 0),
    descricao text NOT NULL CHECK (btrim(descricao) <> ''),
    peca_id bigint REFERENCES peca(id),
    quantidade numeric(12,3) NOT NULL CHECK (quantidade > 0),
    valor_unitario numeric(12,2) NOT NULL CHECK (valor_unitario >= 0),
    PRIMARY KEY (os_id, seq_orcamento, item),
    FOREIGN KEY (os_id, seq_orcamento) REFERENCES orcamento(os_id, sequencia)
);

CREATE TABLE resposta_orcamento (
    os_id bigint NOT NULL,
    sequencia integer NOT NULL,
    seq_orcamento integer NOT NULL CHECK (seq_orcamento < sequencia),
    PRIMARY KEY (os_id, sequencia),
    UNIQUE (os_id, seq_orcamento),
    FOREIGN KEY (os_id, sequencia) REFERENCES ocorrencia(os_id, sequencia),
    FOREIGN KEY (os_id, seq_orcamento) REFERENCES orcamento(os_id, sequencia)
);

CREATE TABLE peca_ocorrencia (
    os_id bigint NOT NULL,
    sequencia integer NOT NULL,
    peca_id bigint NOT NULL REFERENCES peca(id),
    quantidade numeric(12,3) NOT NULL CHECK (quantidade >= 0),
    PRIMARY KEY (os_id, sequencia, peca_id),
    FOREIGN KEY (os_id, sequencia) REFERENCES ocorrencia(os_id, sequencia)
);

CREATE TABLE evidencia (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    os_id bigint NOT NULL,
    sequencia integer NOT NULL,
    enviada_por bigint NOT NULL REFERENCES usuario(id),
    enviada_em timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    chave_objeto text NOT NULL UNIQUE CHECK (btrim(chave_objeto) <> ''),
    tipo_mime text NOT NULL CHECK (tipo_mime ~ '^(image|video)/[a-zA-Z0-9.+-]+$'),
    tamanho_bytes bigint NOT NULL CHECK (tamanho_bytes > 0),
    FOREIGN KEY (os_id, sequencia) REFERENCES ocorrencia(os_id, sequencia)
);

CREATE TABLE evento_outbox (
    evento_id uuid PRIMARY KEY,
    os_id bigint NOT NULL,
    sequencia integer NOT NULL,
    tipo text NOT NULL CHECK (tipo IN ('orcamento.disponibilizado', 'servico.concluido')),
    versao_contrato integer NOT NULL CHECK (versao_contrato > 0),
    criado_em timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    publicado_em timestamptz,
    tentativas integer NOT NULL DEFAULT 0 CHECK (tentativas >= 0),
    ultimo_erro text,
    UNIQUE (os_id, sequencia, tipo),
    FOREIGN KEY (os_id, sequencia) REFERENCES ocorrencia(os_id, sequencia)
);

CREATE TABLE evento_processado (
    consumidor text NOT NULL CHECK (btrim(consumidor) <> ''),
    evento_id uuid NOT NULL REFERENCES evento_outbox(evento_id),
    processado_em timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (consumidor, evento_id)
);

CREATE TABLE notificacao (
    evento_id uuid PRIMARY KEY REFERENCES evento_outbox(evento_id),
    mensagem text NOT NULL CHECK (btrim(mensagem) <> ''),
    criada_em timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- A PK de ocorrencia serve à consulta ordenada por OS, inclusive em ordem inversa.
-- O portal filtra as OS pelo titular antes de carregar detalhes.
CREATE INDEX ordem_servico_cliente_idx ON ordem_servico (cliente_id, id);
-- Recupera todos os anexos de uma passagem por uma atividade.
CREATE INDEX evidencia_ocorrencia_idx ON evidencia (os_id, sequencia);
-- Varre somente os eventos que ainda aguardam confirmação de publicação.
CREATE INDEX evento_outbox_pendente_idx ON evento_outbox (criado_em, evento_id)
WHERE publicado_em IS NULL;

COMMIT;
