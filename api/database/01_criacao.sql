-- MembroPass — Criação das tabelas
-- Cada papel tem um cadastro de acesso independente (DVP v2.6).

CREATE TYPE status_organizacao AS ENUM ('EM_HABILITACAO', 'HABILITADA', 'SUSPENSA');
CREATE TYPE status_cadastro AS ENUM ('ATIVO', 'INATIVO');
CREATE TYPE status_membro AS ENUM ('ATIVO', 'DESATIVADO', 'CANCELADO');
CREATE TYPE tipo_desconto AS ENUM ('PERCENTUAL', 'VALOR');
CREATE TYPE status_carteirinha AS ENUM ('ATIVA', 'BLOQUEADA', 'INVALIDADA');
CREATE TYPE tipo_unidade_evento AS ENUM ('UNIDADE', 'EVENTO');
CREATE TYPE motivo_recusa_checkin AS ENUM (
    'QR_INVALIDO', 'QR_DESATUALIZADO', 'MEMBRO_INATIVO',
    'CARTEIRINHA_BLOQUEADA', 'CARTEIRINHA_INVALIDADA', 'PLANO_NAO_ACEITO',
    'NUMERO_INVALIDO', 'QR_EXPIRADO',
    -- Recusas do operador ao conferir a pessoa com a foto.
    'PESSOA_DIFERENTE', 'FOTO_INVALIDA', 'CODIGO_INCORRETO', 'OUTRO'
);
-- Como o operador identificou a carteirinha: QR Code ou número digitado.
CREATE TYPE forma_checkin AS ENUM ('QR', 'NUMERO');
CREATE TYPE acao_auditoria AS ENUM (
    'LIBERACAO_CICLO', 'BLOQUEIO_MANUAL', 'DESBLOQUEIO',
    'DESATIVACAO_MEMBRO', 'REATIVACAO_MEMBRO', 'EDICAO_PLANO',
    'CADASTRO_OPERADOR', 'EDICAO_OPERADOR', 'DESATIVACAO_OPERADOR',
    'REATIVACAO_OPERADOR', 'NOVA_SENHA_OPERADOR',
    'EXCLUSAO_MEMBRO', 'EXCLUSAO_OPERADOR'
);

-- RF03 e RF17: a organização e a identidade visual aplicada a todas as carteirinhas.
CREATE TABLE organizacao (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    nome           VARCHAR(150) NOT NULL,
    cnpj           CHAR(14) NOT NULL UNIQUE,
    status         status_organizacao NOT NULL DEFAULT 'EM_HABILITACAO',
    cor_principal  CHAR(7) CHECK (cor_principal ~ '^#[0-9A-F]{6}$'),
    -- Segunda cor do degradê; NULL usa uma versão escura da principal.
    cor_secundaria CHAR(7) CHECK (cor_secundaria ~ '^#[0-9A-F]{6}$'),
    estilo_fundo   VARCHAR(10) NOT NULL DEFAULT 'DEGRADE'
                   CHECK (estilo_fundo IN ('DEGRADE', 'SOLIDO', 'PADRAO')),
    modelo_carteirinha VARCHAR(12) NOT NULL DEFAULT 'CLASSICO'
                   CHECK (modelo_carteirinha IN ('CLASSICO', 'MODERNO', 'MINIMALISTA')),
    logo           BYTEA CHECK (octet_length(logo) <= 524288),
    logo_tipo      VARCHAR(20) CHECK (logo_tipo IN ('image/png', 'image/jpeg')),
    CHECK ((logo IS NULL) = (logo_tipo IS NULL))
);

CREATE TABLE administrador (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organizacao_id  UUID NOT NULL REFERENCES organizacao (id),
    nome            VARCHAR(150) NOT NULL,
    email           VARCHAR(255) NOT NULL,
    senha_hash      VARCHAR(255) NOT NULL,
    status          status_cadastro NOT NULL DEFAULT 'ATIVO',
    -- Senha gerada pelo administrador: o app pede uma nova no primeiro login.
    senha_provisoria BOOLEAN NOT NULL DEFAULT false,
    -- Vai no token; trocar ou redefinir a senha soma 1 e derruba as sessões abertas.
    versao_sessao   INTEGER NOT NULL DEFAULT 1,
    -- Perfil: dados de contato e foto, editados pelo próprio administrador.
    telefone        VARCHAR(20),
    cargo           VARCHAR(80),
    foto            BYTEA CHECK (octet_length(foto) <= 524288),
    foto_tipo       VARCHAR(20) CHECK (foto_tipo IN ('image/png', 'image/jpeg')),
    CHECK ((foto IS NULL) = (foto_tipo IS NULL))
);

CREATE TABLE operador (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organizacao_id  UUID NOT NULL REFERENCES organizacao (id),
    nome            VARCHAR(150) NOT NULL,
    email           VARCHAR(255) NOT NULL,
    senha_hash      VARCHAR(255) NOT NULL,
    status          status_cadastro NOT NULL DEFAULT 'ATIVO',
    -- Senha gerada pelo administrador: o app pede uma nova no primeiro login.
    senha_provisoria BOOLEAN NOT NULL DEFAULT false,
    -- Vai no token; trocar ou redefinir a senha soma 1 e derruba as sessões abertas.
    versao_sessao   INTEGER NOT NULL DEFAULT 1,
    -- Perfil: dados de contato e foto, editados pelo próprio operador.
    telefone        VARCHAR(20),
    foto            BYTEA CHECK (octet_length(foto) <= 524288),
    foto_tipo       VARCHAR(20) CHECK (foto_tipo IN ('image/png', 'image/jpeg')),
    CHECK ((foto IS NULL) = (foto_tipo IS NULL))
);

-- RF04: planos de associação. Desativar um plano não afeta os membros já vinculados.
CREATE TABLE plano_associacao (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organizacao_id    UUID NOT NULL REFERENCES organizacao (id),
    nome              VARCHAR(100) NOT NULL,
    valor_referencia  NUMERIC(10, 2) NOT NULL CHECK (valor_referencia >= 0),
    duracao_dias      INTEGER NOT NULL CHECK (duracao_dias > 0),
    -- Cor de identificação do plano no app (#RRGGBB); NULL usa a cor padrão.
    cor               CHAR(7) CHECK (cor ~ '^#[0-9A-F]{6}$'),
    status            status_cadastro NOT NULL DEFAULT 'ATIVO'
);

-- Nome do plano único dentro da organização.
CREATE UNIQUE INDEX plano_associacao_nome_un ON plano_associacao (organizacao_id, lower(nome));

-- RF06: membros da organização. Todo membro pertence a um plano.
CREATE TABLE membro (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organizacao_id  UUID NOT NULL REFERENCES organizacao (id),
    nome            VARCHAR(150) NOT NULL,
    email           VARCHAR(255) NOT NULL,
    senha_hash      VARCHAR(255) NOT NULL,
    telefone        VARCHAR(20),
    plano_id        UUID NOT NULL REFERENCES plano_associacao (id),
    data_adesao     DATE NOT NULL DEFAULT CURRENT_DATE,
    status          status_membro NOT NULL DEFAULT 'ATIVO',
    -- Senha gerada pelo administrador: o app pede uma nova no primeiro login.
    senha_provisoria BOOLEAN NOT NULL DEFAULT false,
    -- Vai no token; trocar ou redefinir a senha soma 1 e derruba as sessões abertas.
    versao_sessao   INTEGER NOT NULL DEFAULT 1,
    -- Foto da carteirinha, enviada pelo próprio membro no app.
    foto            BYTEA CHECK (octet_length(foto) <= 524288),
    foto_tipo       VARCHAR(20) CHECK (foto_tipo IN ('image/png', 'image/jpeg')),
    -- Dados que o próprio membro preenche no primeiro acesso ao app.
    data_nascimento DATE CHECK (data_nascimento > DATE '1900-01-01'),
    cep             VARCHAR(9),
    logradouro      VARCHAR(150),
    numero          VARCHAR(10),
    complemento     VARCHAR(80),
    bairro          VARCHAR(80),
    cidade          VARCHAR(80),
    uf              CHAR(2),
    -- Quando o membro confirmou que os dados são verdadeiros. NULL: o app
    -- pede o cadastro antes de mostrar a carteirinha (e a API não gera o QR).
    cadastro_confirmado_em TIMESTAMPTZ,
    CHECK ((foto IS NULL) = (foto_tipo IS NULL))
);

-- RF05: carteirinha digital, uma por membro. A versão do QR muda a cada
-- liberação ou bloqueio, invalidando QR Codes antigos.
CREATE TABLE carteirinha (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    membro_id        UUID NOT NULL UNIQUE REFERENCES membro (id),
    qr_versao        INTEGER NOT NULL DEFAULT 1,
    data_emissao     DATE NOT NULL DEFAULT CURRENT_DATE,
    data_vencimento  DATE NOT NULL,
    status           status_carteirinha NOT NULL DEFAULT 'ATIVA'
);

-- RF07: cada pagamento confirmado manualmente pelo administrador libera um novo ciclo.
CREATE TABLE liberacao_ciclo (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    membro_id            UUID NOT NULL REFERENCES membro (id),
    confirmado_por       UUID NOT NULL REFERENCES administrador (id),
    data_pagamento       DATE NOT NULL,
    data_confirmacao     TIMESTAMPTZ NOT NULL DEFAULT now(),
    vencimento_anterior  DATE NOT NULL,
    novo_vencimento      DATE NOT NULL,
    valor_referencia     NUMERIC(10, 2) NOT NULL
);

CREATE INDEX liberacao_ciclo_membro_idx ON liberacao_ciclo (membro_id);

-- RF16: registro imutável das ações sensíveis do administrador.
CREATE TABLE auditoria (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organizacao_id    UUID NOT NULL REFERENCES organizacao (id),
    administrador_id  UUID NOT NULL REFERENCES administrador (id),
    acao              acao_auditoria NOT NULL,
    entidade          VARCHAR(50) NOT NULL,
    entidade_id       UUID NOT NULL,
    descricao         TEXT NOT NULL,
    justificativa     TEXT,
    data_hora         TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX auditoria_organizacao_data_idx ON auditoria (organizacao_id, data_hora DESC);
CREATE INDEX auditoria_entidade_idx ON auditoria (entidade_id);

-- RF08: benefícios oferecidos pela organização, com vigência opcional.
CREATE TABLE beneficio (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organizacao_id  UUID NOT NULL REFERENCES organizacao (id),
    nome            VARCHAR(100) NOT NULL,
    descricao       TEXT,
    parceiro        VARCHAR(150),
    tipo_desconto   tipo_desconto NOT NULL,
    valor_desconto  NUMERIC(10, 2) NOT NULL CHECK (valor_desconto > 0),
    vig_inicio      DATE,
    vig_fim         DATE,
    -- Logo do parceiro, exibido no cartão do benefício.
    logo            BYTEA CHECK (octet_length(logo) <= 262144),
    logo_tipo       VARCHAR(20) CHECK (logo_tipo IN ('image/png', 'image/jpeg')),
    CHECK ((logo IS NULL) = (logo_tipo IS NULL)),
    CHECK (tipo_desconto <> 'PERCENTUAL' OR valor_desconto <= 100),
    CHECK (vig_inicio IS NULL OR vig_fim IS NULL OR vig_fim >= vig_inicio)
);

-- Quais planos dão direito a cada benefício (N:M).
CREATE TABLE plano_beneficio (
    plano_id      UUID NOT NULL REFERENCES plano_associacao (id) ON DELETE CASCADE,
    beneficio_id  UUID NOT NULL REFERENCES beneficio (id) ON DELETE CASCADE,
    PRIMARY KEY (plano_id, beneficio_id)
);

-- RF11: locais fixos (unidades) e eventos com período, onde a carteirinha é aceita.
CREATE TABLE unidade_evento (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organizacao_id  UUID NOT NULL REFERENCES organizacao (id),
    nome            VARCHAR(150) NOT NULL,
    tipo            tipo_unidade_evento NOT NULL,
    localizacao     VARCHAR(255),
    data_inicio     DATE,
    data_fim        DATE,
    -- Foto do local ou banner do evento, exibida como capa do cartão.
    imagem          BYTEA CHECK (octet_length(imagem) <= 524288),
    imagem_tipo     VARCHAR(20) CHECK (imagem_tipo IN ('image/png', 'image/jpeg')),
    CHECK ((imagem IS NULL) = (imagem_tipo IS NULL)),
    -- Evento tem período; unidade não.
    CHECK (
        (tipo = 'EVENTO' AND data_inicio IS NOT NULL AND data_fim IS NOT NULL AND data_fim >= data_inicio)
        OR (tipo = 'UNIDADE' AND data_inicio IS NULL AND data_fim IS NULL)
    )
);

-- Quais planos são aceitos em cada unidade ou evento (N:M).
CREATE TABLE unidade_evento_plano (
    unidade_evento_id  UUID NOT NULL REFERENCES unidade_evento (id) ON DELETE CASCADE,
    plano_id           UUID NOT NULL REFERENCES plano_associacao (id) ON DELETE CASCADE,
    PRIMARY KEY (unidade_evento_id, plano_id)
);

-- RF10: cada leitura de QR Code feita por um operador, aprovada ou recusada.
-- O nome do local é guardado junto: excluir o local não apaga o histórico.
CREATE TABLE checkin (
    id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organizacao_id     UUID NOT NULL REFERENCES organizacao (id),
    -- NULL quando o operador foi excluído: a leitura continua no histórico.
    operador_id        UUID REFERENCES operador (id) ON DELETE SET NULL,
    unidade_evento_id  UUID REFERENCES unidade_evento (id) ON DELETE SET NULL,
    local_nome         VARCHAR(150) NOT NULL,
    -- NULL quando o QR Code ou o número não é de nenhuma carteirinha da organização.
    membro_id          UUID REFERENCES membro (id),
    forma              forma_checkin NOT NULL DEFAULT 'QR',
    aprovado           BOOLEAN NOT NULL,
    motivo_recusa      motivo_recusa_checkin,
    -- Detalhe escrito pelo operador quando recusa por "Outro motivo".
    observacao         VARCHAR(200),
    -- Vencida, mas ativa: entra, com alerta ao operador (só o admin bloqueia).
    vencida            BOOLEAN NOT NULL DEFAULT false,
    data_hora          TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (aprovado = (motivo_recusa IS NULL)),
    CHECK (membro_id IS NOT NULL OR motivo_recusa IN ('QR_INVALIDO', 'NUMERO_INVALIDO'))
);

CREATE INDEX checkin_local_data_idx ON checkin (unidade_evento_id, data_hora DESC);
CREATE INDEX checkin_membro_idx ON checkin (membro_id);

-- HU03: código de 6 dígitos enviado por e-mail para redefinir a senha.
-- Só o hash é guardado; vale 15 minutos, uma vez, com até 5 tentativas.
CREATE TABLE recuperacao_senha (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email        VARCHAR(255) NOT NULL,
    codigo_hash  VARCHAR(255) NOT NULL,
    expira_em    TIMESTAMPTZ NOT NULL,
    tentativas   INTEGER NOT NULL DEFAULT 0,
    usado_em     TIMESTAMPTZ,
    criado_em    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX recuperacao_senha_email_idx ON recuperacao_senha (lower(email), criado_em DESC);

-- E-mail único dentro de cada cadastro, sem diferenciar maiúsculas.
CREATE UNIQUE INDEX administrador_email_un ON administrador (lower(email));
CREATE UNIQUE INDEX operador_email_un ON operador (lower(email));
CREATE UNIQUE INDEX membro_email_un ON membro (lower(email));
