-- =====================================================================
-- Script 09: queries da apresentação
-- Antes: rode 00_banco_completo.sql (base limpa).
-- No Workbench: cursor dentro da query e Ctrl+Enter.
-- =====================================================================
USE rastreio_organicos;

-- 1. Rastreio de cada lote até o produtor (JOIN)
SELECT l.codigo_lote, p.nome AS produto, t.codigo AS talhao,
       prop.nome AS propriedade, pr.nome AS produtor, m.nome AS cidade, l.status
  FROM lote l
  JOIN produto p        ON p.id_produto        = l.id_produto
  JOIN talhao t         ON t.id_talhao         = l.id_talhao
  JOIN propriedade prop ON prop.id_propriedade = t.id_propriedade
  JOIN produtor pr      ON pr.id_produtor      = prop.id_produtor
  JOIN municipio m      ON m.id_municipio      = prop.id_municipio
 ORDER BY l.codigo_lote;

-- 2. Consulta do QR Code pelo consumidor (procedure + view)
CALL sp_consultar_qr(SHA2('seed-LT-2026-0001', 256), 'APP');

-- 3. Lote com certificação vencida na data da colheita (trigger RN02)
INSERT INTO lote (codigo_lote, id_talhao, id_produto, id_certificacao, data_colheita,
                  quantidade, quantidade_disponivel, qr_code_hash)
VALUES ('LT-DEMO-01', 7, 8, 6, '2026-11-01', 10, 10, SHA2('demo-01', 256));

-- 4. Remessa maior que o saldo do lote (transação com ROLLBACK, RN08)
CALL sp_registrar_remessa(5, 1, 9999, 'Coop. Vale Verde', 65);

-- 5. Suspensão da certificação 1 (trigger RN06 bloqueia os lotes)
UPDATE certificacao SET status = 'SUSPENSA' WHERE id_certificacao = 1;
