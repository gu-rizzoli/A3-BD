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
