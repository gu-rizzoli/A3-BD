-- =====================================================================
-- Projeto A3 - Banco de Dados
-- Tema 16: Rastreabilidade de Produtos Orgânicos e Agroecológicos
-- Script 01: criação do banco, tabelas, chaves, constraints e índices
-- SGBD: MySQL 8.0+
-- =====================================================================

DROP DATABASE IF EXISTS rastreio_organicos;
CREATE DATABASE rastreio_organicos
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;
USE rastreio_organicos;

-- ---------------------------------------------------------------------
-- Tabelas de apoio (domínio)
-- ---------------------------------------------------------------------

-- Município separado em tabela própria para evitar repetir nome/UF
-- em produtor, propriedade e ponto de venda (3FN).
CREATE TABLE municipio (
    id_municipio  INT          AUTO_INCREMENT PRIMARY KEY,
    nome          VARCHAR(100) NOT NULL,
    uf            CHAR(2)      NOT NULL,
    CONSTRAINT uq_municipio UNIQUE (nome, uf),
    CONSTRAINT ck_municipio_uf CHECK (uf REGEXP '^[A-Z]{2}$')
);

CREATE TABLE categoria_produto (
    id_categoria  INT         AUTO_INCREMENT PRIMARY KEY,
    nome          VARCHAR(60) NOT NULL,
    CONSTRAINT uq_categoria_nome UNIQUE (nome)
);

-- Catálogo de práticas de manejo. O campo permitida_organico diz se
-- a prática é aceita na produção orgânica (ex.: compostagem = sim,
-- agrotóxico sintético = não).
CREATE TABLE pratica_cultivo (
    id_pratica          INT          AUTO_INCREMENT PRIMARY KEY,
    nome                VARCHAR(100) NOT NULL,
    descricao           VARCHAR(255),
    permitida_organico  BOOLEAN      NOT NULL,
    CONSTRAINT uq_pratica_nome UNIQUE (nome)
);

-- ---------------------------------------------------------------------
-- Produtor, propriedade e talhão
-- ---------------------------------------------------------------------

CREATE TABLE produtor (
    id_produtor    INT          AUTO_INCREMENT PRIMARY KEY,
    nome           VARCHAR(150) NOT NULL,
    tipo_pessoa    ENUM('PF','PJ') NOT NULL,
    documento      VARCHAR(14)  NOT NULL,          -- CPF (11) ou CNPJ (14), só dígitos
    email          VARCHAR(150),
    telefone       VARCHAR(20),
    data_cadastro  DATE         NOT NULL DEFAULT (CURRENT_DATE),
    CONSTRAINT uq_produtor_documento UNIQUE (documento),
    CONSTRAINT ck_produtor_documento CHECK (
        (tipo_pessoa = 'PF' AND documento REGEXP '^[0-9]{11}$') OR
        (tipo_pessoa = 'PJ' AND documento REGEXP '^[0-9]{14}$')
    )
);

CREATE TABLE propriedade (
    id_propriedade  INT           AUTO_INCREMENT PRIMARY KEY,
    id_produtor     INT           NOT NULL,
    id_municipio    INT           NOT NULL,
    nome            VARCHAR(120)  NOT NULL,
    area_hectares   DECIMAL(10,2) NOT NULL,
    latitude        DECIMAL(9,6),
    longitude       DECIMAL(9,6),
    CONSTRAINT fk_propriedade_produtor  FOREIGN KEY (id_produtor)
        REFERENCES produtor (id_produtor) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_propriedade_municipio FOREIGN KEY (id_municipio)
        REFERENCES municipio (id_municipio) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_propriedade_area CHECK (area_hectares > 0),
    CONSTRAINT ck_propriedade_lat  CHECK (latitude  BETWEEN -90  AND 90),
    CONSTRAINT ck_propriedade_lon  CHECK (longitude BETWEEN -180 AND 180)
);

-- Talhão = parcela da propriedade onde se cultiva. É no talhão que se
-- registram as práticas de manejo e de onde sai cada lote colhido.
CREATE TABLE talhao (
    id_talhao       INT           AUTO_INCREMENT PRIMARY KEY,
    id_propriedade  INT           NOT NULL,
    codigo          VARCHAR(20)   NOT NULL,        -- ex.: T01, T02
    area_hectares   DECIMAL(10,2) NOT NULL,
    CONSTRAINT fk_talhao_propriedade FOREIGN KEY (id_propriedade)
        REFERENCES propriedade (id_propriedade) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_talhao_codigo UNIQUE (id_propriedade, codigo),
    CONSTRAINT ck_talhao_area CHECK (area_hectares > 0)
);

-- ---------------------------------------------------------------------
-- Certificação
-- ---------------------------------------------------------------------

-- Tipos de garantia orgânica no Brasil:
--   AUDITORIA = certificação por auditoria
--   OPAC      = Sistema Participativo de Garantia (organismo participativo)
--   OCS       = Organização de Controle Social (venda direta)
CREATE TABLE certificadora (
    id_certificadora  INT          AUTO_INCREMENT PRIMARY KEY,
    nome              VARCHAR(150) NOT NULL,
    cnpj              CHAR(14)     NOT NULL,
    tipo_garantia     ENUM('AUDITORIA','OPAC','OCS') NOT NULL,
    registro_mapa     VARCHAR(30)  NOT NULL,       -- credenciamento no órgão federal
    CONSTRAINT uq_certificadora_cnpj UNIQUE (cnpj),
    CONSTRAINT ck_certificadora_cnpj CHECK (cnpj REGEXP '^[0-9]{14}$')
);

-- A certificação é dada para a PROPRIEDADE (não para o produtor),
-- com prazo de validade e status.
CREATE TABLE certificacao (
    id_certificacao     INT         AUTO_INCREMENT PRIMARY KEY,
    id_propriedade      INT         NOT NULL,
    id_certificadora    INT         NOT NULL,
    numero_certificado  VARCHAR(40) NOT NULL,
    data_emissao        DATE        NOT NULL,
    data_validade       DATE        NOT NULL,
    status              ENUM('ATIVA','SUSPENSA','CANCELADA') NOT NULL DEFAULT 'ATIVA',
    CONSTRAINT fk_certificacao_propriedade FOREIGN KEY (id_propriedade)
        REFERENCES propriedade (id_propriedade) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_certificacao_certificadora FOREIGN KEY (id_certificadora)
        REFERENCES certificadora (id_certificadora) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_certificacao_numero UNIQUE (id_certificadora, numero_certificado),
    CONSTRAINT ck_certificacao_datas CHECK (data_validade > data_emissao)
);

-- ---------------------------------------------------------------------
-- Manejo (caderno de campo)
-- ---------------------------------------------------------------------

CREATE TABLE registro_manejo (
    id_registro     INT          AUTO_INCREMENT PRIMARY KEY,
    id_talhao       INT          NOT NULL,
    id_pratica      INT          NOT NULL,
    data_aplicacao  DATE         NOT NULL,
    responsavel     VARCHAR(100) NOT NULL,
    observacao      VARCHAR(255),
    CONSTRAINT fk_manejo_talhao  FOREIGN KEY (id_talhao)
        REFERENCES talhao (id_talhao) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_manejo_pratica FOREIGN KEY (id_pratica)
        REFERENCES pratica_cultivo (id_pratica) ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- Produto e lote
-- ---------------------------------------------------------------------

CREATE TABLE produto (
    id_produto      INT          AUTO_INCREMENT PRIMARY KEY,
    id_categoria    INT          NOT NULL,
    nome            VARCHAR(100) NOT NULL,
    unidade_medida  ENUM('kg','un','maco','duzia','L') NOT NULL,
    CONSTRAINT fk_produto_categoria FOREIGN KEY (id_categoria)
        REFERENCES categoria_produto (id_categoria) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_produto_nome UNIQUE (nome)
);

-- Lote = uma colheita de um produto, num talhão, numa data.
-- Não guardamos id_propriedade/id_produtor aqui: eles são obtidos
-- pelo talhão (evita dependência transitiva -> 3FN).
CREATE TABLE lote (
    id_lote                 INT           AUTO_INCREMENT PRIMARY KEY,
    codigo_lote             VARCHAR(30)   NOT NULL,
    id_talhao               INT           NOT NULL,
    id_produto              INT           NOT NULL,
    id_certificacao         INT           NULL,     -- NULL = lote sem selo orgânico
    data_colheita           DATE          NOT NULL,
    quantidade              DECIMAL(10,2) NOT NULL,
    quantidade_disponivel   DECIMAL(10,2) NOT NULL,
    status                  ENUM('EM_ESTOQUE','ESGOTADO','BLOQUEADO') NOT NULL DEFAULT 'EM_ESTOQUE',
    qr_code_hash            CHAR(64)      NOT NULL,  -- SHA-256 impresso no QR Code da embalagem
    CONSTRAINT fk_lote_talhao  FOREIGN KEY (id_talhao)
        REFERENCES talhao (id_talhao) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_lote_produto FOREIGN KEY (id_produto)
        REFERENCES produto (id_produto) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_lote_certificacao FOREIGN KEY (id_certificacao)
        REFERENCES certificacao (id_certificacao) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT uq_lote_codigo UNIQUE (codigo_lote),
    CONSTRAINT uq_lote_qr     UNIQUE (qr_code_hash),
    CONSTRAINT ck_lote_qtd    CHECK (quantidade > 0),
    CONSTRAINT ck_lote_disp   CHECK (quantidade_disponivel BETWEEN 0 AND quantidade)
);

-- ---------------------------------------------------------------------
-- Distribuição e consumidor
-- ---------------------------------------------------------------------

CREATE TABLE ponto_venda (
    id_ponto_venda  INT          AUTO_INCREMENT PRIMARY KEY,
    id_municipio    INT          NOT NULL,
    nome            VARCHAR(120) NOT NULL,
    tipo            ENUM('FEIRA','MERCADO','RESTAURANTE','LOJA_ONLINE','CESTA') NOT NULL,
    CONSTRAINT fk_pv_municipio FOREIGN KEY (id_municipio)
        REFERENCES municipio (id_municipio) ON UPDATE CASCADE ON DELETE RESTRICT
);

-- Remessa = envio (total ou parcial) de um lote para um ponto de venda.
-- distancia_km permite medir o "circuito curto" (impacto ambiental).
CREATE TABLE remessa (
    id_remessa       INT           AUTO_INCREMENT PRIMARY KEY,
    id_lote          INT           NOT NULL,
    id_ponto_venda   INT           NOT NULL,
    quantidade       DECIMAL(10,2) NOT NULL,
    data_envio       DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    data_recebimento DATETIME      NULL,
    transportadora   VARCHAR(100),
    distancia_km     DECIMAL(7,1)  NOT NULL,
    CONSTRAINT fk_remessa_lote FOREIGN KEY (id_lote)
        REFERENCES lote (id_lote) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_remessa_pv   FOREIGN KEY (id_ponto_venda)
        REFERENCES ponto_venda (id_ponto_venda) ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_remessa_qtd  CHECK (quantidade > 0),
    CONSTRAINT ck_remessa_dist CHECK (distancia_km >= 0),
    CONSTRAINT ck_remessa_datas CHECK (data_recebimento IS NULL OR data_recebimento >= data_envio)
);

-- Cada leitura do QR Code pelo consumidor é registrada.
-- Serve como indicador de engajamento/confiança do consumidor.
CREATE TABLE consulta_qr (
    id_consulta  BIGINT   AUTO_INCREMENT PRIMARY KEY,
    id_lote      INT      NOT NULL,
    data_hora    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    canal        ENUM('APP','WEB') NOT NULL,
    CONSTRAINT fk_consulta_lote FOREIGN KEY (id_lote)
        REFERENCES lote (id_lote) ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- Auditoria (preenchida por trigger)
-- ---------------------------------------------------------------------

CREATE TABLE auditoria_lote (
    id_auditoria  BIGINT       AUTO_INCREMENT PRIMARY KEY,
    id_lote       INT          NOT NULL,
    campo         VARCHAR(40)  NOT NULL,
    valor_antigo  VARCHAR(100),
    valor_novo    VARCHAR(100),
    usuario_bd    VARCHAR(100) NOT NULL,
    data_hora     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_auditoria_lote FOREIGN KEY (id_lote)
        REFERENCES lote (id_lote) ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- Índices (além dos criados automaticamente por PK, UNIQUE e FK)
-- ---------------------------------------------------------------------

-- Busca de certificações a vencer / ativas
CREATE INDEX idx_certificacao_validade ON certificacao (status, data_validade);
-- Verificação de práticas proibidas por talhão e período (usada no trigger)
CREATE INDEX idx_manejo_talhao_data    ON registro_manejo (id_talhao, data_aplicacao);
-- Relatórios por período de colheita
CREATE INDEX idx_lote_colheita         ON lote (data_colheita);
-- Relatórios de consultas por lote e período
CREATE INDEX idx_consulta_lote_data    ON consulta_qr (id_lote, data_hora);
