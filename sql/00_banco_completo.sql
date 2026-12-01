-- =====================================================================
-- Script 00: banco completo (scripts 01 a 06 em sequência)
-- Rode este arquivo inteiro de uma vez para criar a base limpa.
-- No Workbench: abra o arquivo e clique no raio (Execute).
-- A parte de segurança (05) fica por último: se o usuário conectado
-- não puder criar usuários e papéis, só ela falha e a base fica pronta.
-- =====================================================================

-- >>>>> 01_*.sql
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

-- >>>>> 02_*.sql
-- =====================================================================
-- Script 02: triggers (regras de negócio garantidas pelo próprio banco)
-- =====================================================================
USE rastreio_organicos;

DROP TRIGGER IF EXISTS trg_lote_bi;
DROP TRIGGER IF EXISTS trg_lote_bu;
DROP TRIGGER IF EXISTS trg_lote_au;
DROP TRIGGER IF EXISTS trg_certificacao_au;
DROP TRIGGER IF EXISTS trg_manejo_ai;
DROP TRIGGER IF EXISTS trg_remessa_bi;
DROP TRIGGER IF EXISTS trg_remessa_ai;

DELIMITER $$

-- ---------------------------------------------------------------------
-- RN01 + RN02 + RN03: antes de cadastrar um lote com selo orgânico
--   RN01: a certificação precisa ser da MESMA propriedade do talhão;
--   RN02: precisa estar ATIVA e válida na data da colheita;
--   RN03: o talhão não pode ter prática proibida nos 12 meses
--         anteriores à colheita (período de conversão).
-- Também inicializa a quantidade disponível.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_lote_bi
BEFORE INSERT ON lote
FOR EACH ROW
BEGIN
    DECLARE v_prop_talhao INT;
    DECLARE v_prop_cert   INT;
    DECLARE v_status      VARCHAR(20);
    DECLARE v_emissao     DATE;
    DECLARE v_validade    DATE;
    DECLARE v_proibidas   INT;

    SET NEW.quantidade_disponivel = NEW.quantidade;
    SET NEW.status = 'EM_ESTOQUE';

    IF NEW.id_certificacao IS NOT NULL THEN
        SELECT id_propriedade INTO v_prop_talhao
          FROM talhao WHERE id_talhao = NEW.id_talhao;

        SELECT id_propriedade, status, data_emissao, data_validade
          INTO v_prop_cert, v_status, v_emissao, v_validade
          FROM certificacao WHERE id_certificacao = NEW.id_certificacao;

        IF v_prop_cert <> v_prop_talhao THEN
            SIGNAL SQLSTATE '45000'
               SET MESSAGE_TEXT = 'RN01: a certificacao nao pertence a propriedade deste talhao';
        END IF;

        IF v_status <> 'ATIVA'
           OR NEW.data_colheita NOT BETWEEN v_emissao AND v_validade THEN
            SIGNAL SQLSTATE '45000'
               SET MESSAGE_TEXT = 'RN02: certificacao inativa ou fora da validade na data da colheita';
        END IF;

        SELECT COUNT(*) INTO v_proibidas
          FROM registro_manejo rm
          JOIN pratica_cultivo pc ON pc.id_pratica = rm.id_pratica
         WHERE rm.id_talhao = NEW.id_talhao
           AND pc.permitida_organico = FALSE
           AND rm.data_aplicacao BETWEEN DATE_SUB(NEW.data_colheita, INTERVAL 12 MONTH)
                                     AND NEW.data_colheita;

        IF v_proibidas > 0 THEN
            SIGNAL SQLSTATE '45000'
               SET MESSAGE_TEXT = 'RN03: talhao com pratica proibida nos 12 meses antes da colheita';
        END IF;
    END IF;
END$$

-- ---------------------------------------------------------------------
-- RN04: lote com quantidade disponível zerada passa a ESGOTADO.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_lote_bu
BEFORE UPDATE ON lote
FOR EACH ROW
BEGIN
    IF NEW.quantidade_disponivel = 0 AND NEW.status = 'EM_ESTOQUE' THEN
        SET NEW.status = 'ESGOTADO';
    END IF;
END$$

-- ---------------------------------------------------------------------
-- RN05: toda alteração de status, saldo ou certificação de um lote
-- fica registrada na auditoria (quem, quando, antes e depois).
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_lote_au
AFTER UPDATE ON lote
FOR EACH ROW
BEGIN
    IF NOT (OLD.status <=> NEW.status) THEN
        INSERT INTO auditoria_lote (id_lote, campo, valor_antigo, valor_novo, usuario_bd)
        VALUES (NEW.id_lote, 'status', OLD.status, NEW.status, CURRENT_USER());
    END IF;

    IF NOT (OLD.quantidade_disponivel <=> NEW.quantidade_disponivel) THEN
        INSERT INTO auditoria_lote (id_lote, campo, valor_antigo, valor_novo, usuario_bd)
        VALUES (NEW.id_lote, 'quantidade_disponivel',
                OLD.quantidade_disponivel, NEW.quantidade_disponivel, CURRENT_USER());
    END IF;

    IF NOT (OLD.id_certificacao <=> NEW.id_certificacao) THEN
        INSERT INTO auditoria_lote (id_lote, campo, valor_antigo, valor_novo, usuario_bd)
        VALUES (NEW.id_lote, 'id_certificacao',
                OLD.id_certificacao, NEW.id_certificacao, CURRENT_USER());
    END IF;
END$$

-- ---------------------------------------------------------------------
-- RN06: se a certificadora SUSPENDER ou CANCELAR uma certificação,
-- todos os lotes em estoque ligados a ela são BLOQUEADOS na hora.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_certificacao_au
AFTER UPDATE ON certificacao
FOR EACH ROW
BEGIN
    IF NEW.status IN ('SUSPENSA','CANCELADA') AND OLD.status = 'ATIVA' THEN
        UPDATE lote
           SET status = 'BLOQUEADO'
         WHERE id_certificacao = NEW.id_certificacao
           AND status = 'EM_ESTOQUE';
    END IF;
END$$

-- ---------------------------------------------------------------------
-- RN07: se for lançada (mesmo com atraso) uma prática PROIBIDA num
-- talhão, os lotes certificados desse talhão colhidos até 12 meses
-- depois da aplicação e ainda em estoque são BLOQUEADOS.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_manejo_ai
AFTER INSERT ON registro_manejo
FOR EACH ROW
BEGIN
    DECLARE v_permitida BOOLEAN;

    SELECT permitida_organico INTO v_permitida
      FROM pratica_cultivo WHERE id_pratica = NEW.id_pratica;

    IF v_permitida = FALSE THEN
        UPDATE lote
           SET status = 'BLOQUEADO'
         WHERE id_talhao = NEW.id_talhao
           AND id_certificacao IS NOT NULL
           AND status = 'EM_ESTOQUE'
           AND data_colheita BETWEEN NEW.data_aplicacao
                                 AND DATE_ADD(NEW.data_aplicacao, INTERVAL 12 MONTH);
    END IF;
END$$

-- ---------------------------------------------------------------------
-- RN08: só sai remessa de lote EM_ESTOQUE e com saldo suficiente.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_remessa_bi
BEFORE INSERT ON remessa
FOR EACH ROW
BEGIN
    DECLARE v_status VARCHAR(20);
    DECLARE v_disp   DECIMAL(10,2);

    SELECT status, quantidade_disponivel INTO v_status, v_disp
      FROM lote WHERE id_lote = NEW.id_lote;

    IF v_status <> 'EM_ESTOQUE' THEN
        SIGNAL SQLSTATE '45000'
           SET MESSAGE_TEXT = 'RN08: lote bloqueado ou esgotado nao pode ser enviado';
    END IF;

    IF NEW.quantidade > v_disp THEN
        SIGNAL SQLSTATE '45000'
           SET MESSAGE_TEXT = 'RN08: quantidade da remessa maior que o saldo do lote';
    END IF;
END$$

-- RN08 (cont.): baixa o saldo do lote depois que a remessa é gravada.
CREATE TRIGGER trg_remessa_ai
AFTER INSERT ON remessa
FOR EACH ROW
BEGIN
    UPDATE lote
       SET quantidade_disponivel = quantidade_disponivel - NEW.quantidade
     WHERE id_lote = NEW.id_lote;
END$$

DELIMITER ;

-- >>>>> 03_*.sql
-- =====================================================================
-- Script 03: views
-- =====================================================================
USE rastreio_organicos;

-- ---------------------------------------------------------------------
-- O que o consumidor vê ao escanear o QR Code da embalagem.
-- Não expõe CPF/CNPJ do produtor (LGPD): só nome, propriedade e cidade.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_rastreio_consumidor AS
SELECT
    l.qr_code_hash,
    l.codigo_lote,
    p.nome                          AS produto,
    cp.nome                         AS categoria,
    l.data_colheita,
    pr.nome                         AS produtor,
    prop.nome                       AS propriedade,
    CONCAT(m.nome, '/', m.uf)       AS municipio,
    t.codigo                        AS talhao,
    CASE
        WHEN l.id_certificacao IS NULL THEN 'SEM SELO ORGANICO'
        WHEN l.status = 'BLOQUEADO'    THEN 'SELO SUSPENSO - NAO CONSUMIR COMO ORGANICO'
        ELSE 'ORGANICO CERTIFICADO'
    END                             AS situacao_selo,
    c.nome                          AS certificadora,
    c.tipo_garantia,
    ce.numero_certificado,
    ce.data_validade                AS certificado_valido_ate,
    (SELECT GROUP_CONCAT(DISTINCT pc.nome ORDER BY pc.nome SEPARATOR ', ')
       FROM registro_manejo rm
       JOIN pratica_cultivo pc ON pc.id_pratica = rm.id_pratica
      WHERE rm.id_talhao = l.id_talhao
        AND rm.data_aplicacao BETWEEN DATE_SUB(l.data_colheita, INTERVAL 12 MONTH)
                                  AND l.data_colheita
    )                               AS praticas_ultimos_12_meses
FROM lote l
JOIN produto p             ON p.id_produto       = l.id_produto
JOIN categoria_produto cp  ON cp.id_categoria    = p.id_categoria
JOIN talhao t              ON t.id_talhao        = l.id_talhao
JOIN propriedade prop      ON prop.id_propriedade = t.id_propriedade
JOIN produtor pr           ON pr.id_produtor     = prop.id_produtor
JOIN municipio m           ON m.id_municipio     = prop.id_municipio
LEFT JOIN certificacao ce  ON ce.id_certificacao  = l.id_certificacao
LEFT JOIN certificadora c  ON c.id_certificadora  = ce.id_certificadora;

-- ---------------------------------------------------------------------
-- Certificações ativas que vencem nos próximos 90 dias
-- (para avisar produtor e certificadora com antecedência).
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_certificacoes_a_vencer AS
SELECT
    ce.id_certificacao,
    ce.numero_certificado,
    prop.nome                               AS propriedade,
    pr.nome                                 AS produtor,
    pr.email                                AS email_produtor,
    c.nome                                  AS certificadora,
    ce.data_validade,
    DATEDIFF(ce.data_validade, CURRENT_DATE) AS dias_restantes
FROM certificacao ce
JOIN propriedade prop     ON prop.id_propriedade  = ce.id_propriedade
JOIN produtor pr          ON pr.id_produtor       = prop.id_produtor
JOIN certificadora c      ON c.id_certificadora   = ce.id_certificadora
WHERE ce.status = 'ATIVA'
  AND ce.data_validade BETWEEN CURRENT_DATE AND DATE_ADD(CURRENT_DATE, INTERVAL 90 DAY);

-- ---------------------------------------------------------------------
-- Estoque disponível por lote (o que pode ser enviado a pontos de venda).
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_estoque_disponivel AS
SELECT
    l.id_lote,
    l.codigo_lote,
    p.nome                    AS produto,
    p.unidade_medida,
    l.quantidade_disponivel,
    l.data_colheita,
    prop.nome                 AS propriedade,
    pr.nome                   AS produtor,
    (l.id_certificacao IS NOT NULL) AS certificado
FROM lote l
JOIN produto p        ON p.id_produto        = l.id_produto
JOIN talhao t         ON t.id_talhao         = l.id_talhao
JOIN propriedade prop ON prop.id_propriedade = t.id_propriedade
JOIN produtor pr      ON pr.id_produtor      = prop.id_produtor
WHERE l.status = 'EM_ESTOQUE';

-- >>>>> 04_*.sql
-- =====================================================================
-- Script 04: stored procedures (operações usadas pela aplicação)
-- =====================================================================
USE rastreio_organicos;

DROP PROCEDURE IF EXISTS sp_registrar_lote;
DROP PROCEDURE IF EXISTS sp_registrar_remessa;
DROP PROCEDURE IF EXISTS sp_consultar_qr;

DELIMITER $$

-- ---------------------------------------------------------------------
-- Registra um lote colhido, gerando código e hash do QR Code.
-- As validações de certificação ficam no trigger trg_lote_bi.
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_registrar_lote (
    IN  p_id_talhao        INT,
    IN  p_id_produto       INT,
    IN  p_id_certificacao  INT,          -- NULL se o lote não tiver selo
    IN  p_data_colheita    DATE,
    IN  p_quantidade       DECIMAL(10,2),
    OUT p_codigo_lote      VARCHAR(30),
    OUT p_qr_code_hash     CHAR(64)
)
BEGIN
    SET p_codigo_lote = CONCAT('LT', DATE_FORMAT(p_data_colheita, '%y%m%d'), '-',
                               UPPER(LEFT(REPLACE(UUID(), '-', ''), 8)));
    SET p_qr_code_hash = SHA2(CONCAT(p_codigo_lote, UUID()), 256);

    INSERT INTO lote (codigo_lote, id_talhao, id_produto, id_certificacao,
                      data_colheita, quantidade, quantidade_disponivel, qr_code_hash)
    VALUES (p_codigo_lote, p_id_talhao, p_id_produto, p_id_certificacao,
            p_data_colheita, p_quantidade, p_quantidade, p_qr_code_hash);
END$$

-- ---------------------------------------------------------------------
-- Envia (parte de) um lote para um ponto de venda, em TRANSAÇÃO:
-- a remessa e a baixa do saldo acontecem juntas ou nenhuma acontece.
-- SELECT ... FOR UPDATE trava a linha do lote para que duas remessas
-- simultâneas não vendam o mesmo saldo (controle de concorrência).
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_registrar_remessa (
    IN p_id_lote         INT,
    IN p_id_ponto_venda  INT,
    IN p_quantidade      DECIMAL(10,2),
    IN p_transportadora  VARCHAR(100),
    IN p_distancia_km    DECIMAL(7,1)
)
BEGIN
    DECLARE v_disp DECIMAL(10,2);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;   -- devolve o erro original para quem chamou
    END;

    START TRANSACTION;

        SELECT quantidade_disponivel INTO v_disp
          FROM lote
         WHERE id_lote = p_id_lote
           FOR UPDATE;

        IF v_disp IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lote inexistente';
        END IF;

        -- trg_remessa_bi valida status/saldo; trg_remessa_ai baixa o saldo
        INSERT INTO remessa (id_lote, id_ponto_venda, quantidade, transportadora, distancia_km)
        VALUES (p_id_lote, p_id_ponto_venda, p_quantidade, p_transportadora, p_distancia_km);

    COMMIT;
END$$

-- ---------------------------------------------------------------------
-- Chamada pelo app/site quando o consumidor escaneia o QR Code:
-- registra a consulta e devolve a "ficha" do lote.
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_consultar_qr (
    IN p_qr_code_hash CHAR(64),
    IN p_canal        VARCHAR(3)
)
BEGIN
    DECLARE v_id_lote INT;

    SELECT id_lote INTO v_id_lote
      FROM lote WHERE qr_code_hash = p_qr_code_hash;

    IF v_id_lote IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'QR Code nao encontrado';
    END IF;

    INSERT INTO consulta_qr (id_lote, canal) VALUES (v_id_lote, p_canal);

    SELECT * FROM vw_rastreio_consumidor WHERE qr_code_hash = p_qr_code_hash;
END$$

DELIMITER ;

-- >>>>> 06_*.sql
-- =====================================================================
-- Script 06: dados de teste (fictícios)
-- Nomes, documentos e empresas são inventados para o trabalho.
-- Os INSERTs de lote e remessa passam pelos triggers, então
-- os próprios dados de teste já validam as regras de negócio.
-- =====================================================================
USE rastreio_organicos;

INSERT INTO municipio (nome, uf) VALUES
 ('Ibiúna','SP'), ('Piedade','SP'), ('São Roque','SP'), ('Mogi das Cruzes','SP'),
 ('São Paulo','SP'), ('Cotia','SP'), ('Osasco','SP');

INSERT INTO categoria_produto (nome) VALUES
 ('Hortaliças'), ('Legumes'), ('Frutas'), ('Ovos'), ('Mel e derivados'), ('Café e grãos');

INSERT INTO pratica_cultivo (nome, descricao, permitida_organico) VALUES
 ('Compostagem',               'Adubação com composto orgânico produzido na propriedade', TRUE),
 ('Adubação verde',            'Plantio de leguminosas para fixar nitrogênio no solo',   TRUE),
 ('Controle biológico',        'Uso de inimigos naturais para controlar pragas',         TRUE),
 ('Rotação de culturas',       'Alternância de culturas no mesmo talhão',                TRUE),
 ('Calda bordalesa',           'Fungicida mineral permitido com restrições',             TRUE),
 ('Cobertura morta',           'Palhada sobre o solo para reter umidade',                TRUE),
 ('Herbicida sintético',       'Defensivo químico sintético - proibido em orgânicos',    FALSE),
 ('Fertilizante químico solúvel','Adubo NPK sintético - proibido em orgânicos',          FALSE),
 ('Inseticida sintético',      'Defensivo químico sintético - proibido em orgânicos',    FALSE);

INSERT INTO produtor (nome, tipo_pessoa, documento, email, telefone, data_cadastro) VALUES
 ('Maria Aparecida Souza',               'PF', '38475629104',    'maria.souza@email.com',   '11987650001', '2025-02-10'),
 ('João Batista Oliveira',               'PF', '27593846120',    'joao.oliveira@email.com', '15998760002', '2025-06-20'),
 ('Cooperativa Agroecológica Vale Verde','PJ', '45213987000162', 'contato@valeverde.coop',  '1147120003',  '2024-04-15'),
 ('Ana Lúcia Ferreira',                  'PF', '61928374055',    'ana.ferreira@email.com',  '11976540004', '2024-01-22'),
 ('Carlos Eduardo Tanaka',               'PF', '50381726493',    'carlos.tanaka@email.com', '11965430005', '2025-11-03');

INSERT INTO propriedade (id_produtor, id_municipio, nome, area_hectares, latitude, longitude) VALUES
 (1, 1, 'Sítio Boa Esperança',    8.50, -23.656100, -47.222300),
 (2, 2, 'Chácara Recanto do Sol', 4.20, -23.711400, -47.427800),
 (3, 3, 'Fazenda Vale Verde',    35.00, -23.528900, -47.135600),
 (3, 1, 'Sítio Vale Verde II',   12.00, -23.640200, -47.198700),
 (4, 4, 'Sítio Três Irmãs',       6.00, -23.522800, -46.188400),
 (5, 4, 'Sítio Tanaka',          10.00, -23.580300, -46.201900);

INSERT INTO talhao (id_propriedade, codigo, area_hectares) VALUES
 (1,'T01', 2.0), (1,'T02', 3.0),
 (2,'T01', 1.5),
 (3,'T01',10.0), (3,'T02', 8.0),
 (4,'T01', 5.0),
 (5,'T01', 2.5), (5,'T02', 2.0),
 (6,'T01', 4.0), (6,'T02', 3.0);

INSERT INTO certificadora (nome, cnpj, tipo_garantia, registro_mapa) VALUES
 ('Certifica Orgânicos Brasil Ltda',   '11222333000181', 'AUDITORIA', 'MAPA-AUD-0001'),
 ('Rede Agroecológica Serra do Mar',   '22333444000190', 'OPAC',      'MAPA-OPAC-0042'),
 ('OCS Feira Verde de Ibiúna',         '33444555000109', 'OCS',       'MAPA-OCS-0137');

INSERT INTO certificacao (id_propriedade, id_certificadora, numero_certificado,
                          data_emissao, data_validade, status) VALUES
 (1, 2, 'SPG-2025-0101', '2025-03-01', '2027-02-28', 'ATIVA'),   -- 1: vence em breve
 (2, 3, 'OCS-2025-0033', '2025-07-15', '2027-07-14', 'ATIVA'),   -- 2
 (3, 1, 'COB-2024-7781', '2024-05-10', '2026-05-09', 'ATIVA'),   -- 3: antiga (já venceu)
 (3, 1, 'COB-2026-8120', '2026-05-10', '2027-05-09', 'ATIVA'),   -- 4: renovação
 (4, 1, 'COB-2025-7902', '2025-09-01', '2026-12-31', 'ATIVA'),   -- 5: vence em breve
 (5, 2, 'SPG-2024-0088', '2024-02-01', '2026-08-31', 'ATIVA');   -- 6: venceu, sem renovação
-- Sítio Tanaka (propriedade 6) está em conversão: sem certificação.

INSERT INTO registro_manejo (id_talhao, id_pratica, data_aplicacao, responsavel, observacao) VALUES
 (1, 1, '2026-02-10', 'Maria Souza',    NULL),
 (1, 2, '2026-04-05', 'Maria Souza',    'Mucuna-preta'),
 (1, 3, '2026-08-20', 'Maria Souza',    'Joaninhas contra pulgão'),
 (2, 6, '2026-03-12', 'Maria Souza',    NULL),
 (2, 1, '2026-07-01', 'Maria Souza',    NULL),
 (3, 4, '2026-01-20', 'João Oliveira',  'Milho -> feijão -> tomate'),
 (3, 5, '2026-06-15', 'João Oliveira',  'Prevenção de requeima'),
 (4, 1, '2026-03-01', 'Equipe Vale Verde', NULL),
 (4, 3, '2026-09-10', 'Equipe Vale Verde', 'Trichogramma'),
 (5, 2, '2026-05-02', 'Equipe Vale Verde', NULL),
 (6, 1, '2026-06-10', 'Equipe Vale Verde', NULL),
 (7, 6, '2026-04-18', 'Ana Ferreira',   NULL),
 (8, 1, '2026-02-22', 'Ana Ferreira',   NULL),
 (9, 7, '2026-03-15', 'Carlos Tanaka',  'Último uso antes da conversão'),
 (9, 1, '2026-09-01', 'Carlos Tanaka',  NULL),
 (10,8, '2025-08-10', 'Carlos Tanaka',  NULL),
 (10,2, '2026-02-01', 'Carlos Tanaka',  NULL);

INSERT INTO produto (id_categoria, nome, unidade_medida) VALUES
 (1, 'Alface crespa',        'maco'),
 (1, 'Couve manteiga',       'maco'),
 (2, 'Tomate cereja',        'kg'),
 (2, 'Cenoura',              'kg'),
 (3, 'Morango',              'kg'),
 (4, 'Ovos caipira',         'duzia'),
 (5, 'Mel silvestre',        'kg'),
 (6, 'Café arábica torrado', 'kg');

-- Lotes. quantidade_disponivel e status são definidos pelo trigger.
INSERT INTO lote (codigo_lote, id_talhao, id_produto, id_certificacao, data_colheita,
                  quantidade, quantidade_disponivel, qr_code_hash) VALUES
 ('LT-2026-0001', 1, 1, 1,    '2026-10-05', 200, 200, SHA2('seed-LT-2026-0001', 256)),
 ('LT-2026-0002', 2, 2, 1,    '2026-10-20', 150, 150, SHA2('seed-LT-2026-0002', 256)),
 ('LT-2026-0003', 3, 3, 2,    '2026-09-28', 120, 120, SHA2('seed-LT-2026-0003', 256)),
 ('LT-2026-0004', 4, 4, 4,    '2026-10-12', 800, 800, SHA2('seed-LT-2026-0004', 256)),
 ('LT-2026-0005', 5, 5, 4,    '2026-11-03', 300, 300, SHA2('seed-LT-2026-0005', 256)),
 ('LT-2026-0006', 6, 7, 5,    '2026-10-25',  90,  90, SHA2('seed-LT-2026-0006', 256)),
 ('LT-2026-0007', 7, 8, 6,    '2026-07-20', 250, 250, SHA2('seed-LT-2026-0007', 256)),
 ('LT-2026-0008', 8, 2, NULL, '2026-11-15', 100, 100, SHA2('seed-LT-2026-0008', 256)),
 ('LT-2026-0009', 9, 3, NULL, '2026-10-30', 200, 200, SHA2('seed-LT-2026-0009', 256)),
 ('LT-2026-0010',10, 4, NULL, '2026-11-05', 400, 400, SHA2('seed-LT-2026-0010', 256)),
 ('LT-2026-0011', 1, 5, 1,    '2026-11-20',  80,  80, SHA2('seed-LT-2026-0011', 256)),
 ('LT-2026-0012', 5, 1, 4,    '2026-11-25', 250, 250, SHA2('seed-LT-2026-0012', 256));

INSERT INTO ponto_venda (id_municipio, nome, tipo) VALUES
 (5, 'Feira Agroecológica Central',  'FEIRA'),
 (7, 'Mercado Bom Campo',            'MERCADO'),
 (5, 'Restaurante Raiz da Terra',    'RESTAURANTE'),
 (6, 'Cesta Viva Delivery',          'CESTA'),
 (5, 'Empório Natural Online',       'LOJA_ONLINE');

-- Remessas (o trigger valida o saldo e dá baixa no lote).
INSERT INTO remessa (id_lote, id_ponto_venda, quantidade, data_envio, data_recebimento,
                     transportadora, distancia_km) VALUES
 (1, 1, 120, '2026-10-06 05:00', '2026-10-06 07:10', 'Própria',          70.0),
 (1, 4,  50, '2026-10-07 06:00', '2026-10-07 07:00', 'Própria',          40.0),
 (2, 3, 150, '2026-10-21 05:30', '2026-10-21 07:20', 'Própria',          72.0),
 (3, 2,  60, '2026-09-29 04:00', '2026-09-29 06:30', 'TransVerde Ltda', 95.0),
 (3, 1,  40, '2026-09-29 04:00', '2026-09-29 06:50', 'TransVerde Ltda',110.0),
 (4, 1, 300, '2026-10-13 05:00', '2026-10-13 06:30', 'Coop. Vale Verde', 65.0),
 (4, 5, 200, '2026-10-14 08:00', '2026-10-14 09:40', 'Coop. Vale Verde', 65.0),
 (4, 2, 150, '2026-10-14 08:00', '2026-10-14 09:10', 'Coop. Vale Verde', 55.0),
 (5, 3, 100, '2026-11-04 06:00', '2026-11-04 07:30', 'Coop. Vale Verde', 60.0),
 (6, 5,  30, '2026-10-27 09:00', '2026-10-27 10:30', 'Coop. Vale Verde', 72.0),
 (7, 1, 250, '2026-07-25 05:00', '2026-07-25 06:20', 'Própria',          60.0),
 (9, 2,  80, '2026-11-01 05:00', '2026-11-01 06:10', 'Própria',          58.0),
 (10,2, 150, '2026-11-06 05:00', '2026-11-06 06:10', 'Própria',          58.0);

-- Consultas de QR Code feitas por consumidores (geradas em série).
INSERT INTO consulta_qr (id_lote, data_hora, canal)
WITH RECURSIVE seq AS (
    SELECT 1 AS i
    UNION ALL
    SELECT i + 1 FROM seq WHERE i < 30
)
SELECT l.id_lote,
       DATE_ADD(TIMESTAMP(l.data_colheita), INTERVAL (48 + s.i * 7) HOUR),
       IF(s.i % 3 = 0, 'WEB', 'APP')
  FROM lote l
  JOIN seq s ON s.i <= (l.id_lote * 7) % 23 + 4
 WHERE EXISTS (SELECT 1 FROM remessa r WHERE r.id_lote = l.id_lote);

-- >>>>> 05_*.sql
-- =====================================================================
-- Script 05: segurança - papéis (roles), usuários e permissões
-- Princípio do menor privilégio: cada perfil só acessa o necessário.
-- Rodar como root/administrador.
-- =====================================================================
USE rastreio_organicos;

CREATE ROLE IF NOT EXISTS
    'r_consumidor_app',   -- app/site público do QR Code
    'r_produtor',         -- produtor lança manejo, lotes e remessas
    'r_certificadora',    -- certificadora fiscaliza e emite/suspende certificados
    'r_analista',         -- relatórios e indicadores, sem dados pessoais
    'r_dba';              -- administração do banco

-- Consumidor: NÃO lê nenhuma tabela diretamente. Só executa a procedure
-- de consulta (que roda com os privilégios de quem a criou - DEFINER).
GRANT EXECUTE ON PROCEDURE rastreio_organicos.sp_consultar_qr TO 'r_consumidor_app';

-- Produtor
GRANT SELECT ON rastreio_organicos.produto          TO 'r_produtor';
GRANT SELECT ON rastreio_organicos.categoria_produto TO 'r_produtor';
GRANT SELECT ON rastreio_organicos.pratica_cultivo  TO 'r_produtor';
GRANT SELECT ON rastreio_organicos.talhao           TO 'r_produtor';
GRANT SELECT ON rastreio_organicos.ponto_venda      TO 'r_produtor';
GRANT SELECT ON rastreio_organicos.vw_estoque_disponivel TO 'r_produtor';
GRANT SELECT, INSERT ON rastreio_organicos.registro_manejo TO 'r_produtor';
GRANT EXECUTE ON PROCEDURE rastreio_organicos.sp_registrar_lote    TO 'r_produtor';
GRANT EXECUTE ON PROCEDURE rastreio_organicos.sp_registrar_remessa TO 'r_produtor';

-- Certificadora: consulta o caderno de campo e os lotes, e gerencia
-- as certificações (pode mudar status/validade, mas não apagar).
GRANT SELECT ON rastreio_organicos.propriedade      TO 'r_certificadora';
GRANT SELECT ON rastreio_organicos.talhao           TO 'r_certificadora';
GRANT SELECT ON rastreio_organicos.registro_manejo  TO 'r_certificadora';
GRANT SELECT ON rastreio_organicos.pratica_cultivo  TO 'r_certificadora';
GRANT SELECT ON rastreio_organicos.lote             TO 'r_certificadora';
GRANT SELECT ON rastreio_organicos.auditoria_lote   TO 'r_certificadora';
GRANT SELECT, INSERT ON rastreio_organicos.certificacao TO 'r_certificadora';
GRANT UPDATE (status, data_validade) ON rastreio_organicos.certificacao TO 'r_certificadora';

-- Analista: lê tudo para relatórios, MENOS documento/e-mail/telefone
-- do produtor (permissão por coluna - LGPD).
GRANT SELECT (id_produtor, nome, tipo_pessoa, data_cadastro)
      ON rastreio_organicos.produtor TO 'r_analista';
GRANT SELECT ON rastreio_organicos.municipio         TO 'r_analista';
GRANT SELECT ON rastreio_organicos.propriedade       TO 'r_analista';
GRANT SELECT ON rastreio_organicos.talhao            TO 'r_analista';
GRANT SELECT ON rastreio_organicos.certificadora     TO 'r_analista';
GRANT SELECT ON rastreio_organicos.certificacao      TO 'r_analista';
GRANT SELECT ON rastreio_organicos.pratica_cultivo   TO 'r_analista';
GRANT SELECT ON rastreio_organicos.registro_manejo   TO 'r_analista';
GRANT SELECT ON rastreio_organicos.categoria_produto TO 'r_analista';
GRANT SELECT ON rastreio_organicos.produto           TO 'r_analista';
GRANT SELECT ON rastreio_organicos.lote              TO 'r_analista';
GRANT SELECT ON rastreio_organicos.ponto_venda       TO 'r_analista';
GRANT SELECT ON rastreio_organicos.remessa           TO 'r_analista';
GRANT SELECT ON rastreio_organicos.consulta_qr       TO 'r_analista';
GRANT SELECT ON rastreio_organicos.auditoria_lote    TO 'r_analista';

-- DBA
GRANT ALL PRIVILEGES ON rastreio_organicos.* TO 'r_dba';

-- ---------------------------------------------------------------------
-- Usuários de exemplo. TROQUE AS SENHAS antes de usar fora da aula!
-- ---------------------------------------------------------------------
CREATE USER IF NOT EXISTS 'app_qrcode'@'%'       IDENTIFIED BY 'Troque#Senha1';
CREATE USER IF NOT EXISTS 'produtor_app'@'%'     IDENTIFIED BY 'Troque#Senha2';
CREATE USER IF NOT EXISTS 'certificadora_app'@'%' IDENTIFIED BY 'Troque#Senha3';
CREATE USER IF NOT EXISTS 'analista'@'%'         IDENTIFIED BY 'Troque#Senha4';
CREATE USER IF NOT EXISTS 'dba'@'localhost'      IDENTIFIED BY 'Troque#Senha5';

GRANT 'r_consumidor_app' TO 'app_qrcode'@'%';
GRANT 'r_produtor'       TO 'produtor_app'@'%';
GRANT 'r_certificadora'  TO 'certificadora_app'@'%';
GRANT 'r_analista'       TO 'analista'@'%';
GRANT 'r_dba'            TO 'dba'@'localhost';

SET DEFAULT ROLE ALL TO
    'app_qrcode'@'%', 'produtor_app'@'%', 'certificadora_app'@'%',
    'analista'@'%', 'dba'@'localhost';
