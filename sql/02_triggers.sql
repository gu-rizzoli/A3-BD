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
