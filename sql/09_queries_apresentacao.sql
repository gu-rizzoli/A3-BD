-- =====================================================================
-- Script 09: roteiro de queries para a apresentação
-- Antes de apresentar: rode 00_banco_completo.sql (base limpa).
-- No Workbench: coloque o cursor dentro da query e aperte Ctrl+Enter
-- (executa só a query atual). Siga a ordem dos blocos.
-- =====================================================================
USE rastreio_organicos;

-- ---------------------------------------------------------------------
-- PARTE A - CONSULTAS (SELECT)
-- ---------------------------------------------------------------------

-- A1. Conferir a carga: quantas linhas tem cada tabela
SELECT 'produtor' AS tabela, COUNT(*) AS linhas FROM produtor
UNION ALL SELECT 'propriedade', COUNT(*) FROM propriedade
UNION ALL SELECT 'talhao',      COUNT(*) FROM talhao
UNION ALL SELECT 'certificacao',COUNT(*) FROM certificacao
UNION ALL SELECT 'lote',        COUNT(*) FROM lote
UNION ALL SELECT 'remessa',     COUNT(*) FROM remessa
UNION ALL SELECT 'consulta_qr', COUNT(*) FROM consulta_qr;

-- A2. WHERE + ORDER BY: certificações ATIVAS, da que vence primeiro
SELECT numero_certificado, data_emissao, data_validade, status
  FROM certificacao
 WHERE status = 'ATIVA'
 ORDER BY data_validade;

-- A3. INNER JOIN em cadeia: de onde veio cada lote.
-- O lote não guarda o produtor (3FN): chegamos nele pelo talhão.
SELECT l.codigo_lote, p.nome AS produto, t.codigo AS talhao,
       prop.nome AS propriedade, pr.nome AS produtor, m.nome AS cidade
  FROM lote l
  JOIN produto p        ON p.id_produto        = l.id_produto
  JOIN talhao t         ON t.id_talhao         = l.id_talhao
  JOIN propriedade prop ON prop.id_propriedade = t.id_propriedade
  JOIN produtor pr      ON pr.id_produtor      = prop.id_produtor
  JOIN municipio m      ON m.id_municipio      = prop.id_municipio
 ORDER BY l.codigo_lote;

-- A4. LEFT JOIN: todos os lotes, com ou sem selo
-- (certificadora fica NULL nos lotes sem certificação)
SELECT l.codigo_lote, p.nome AS produto, ce.numero_certificado, c.nome AS certificadora
  FROM lote l
  JOIN produto p           ON p.id_produto       = l.id_produto
  LEFT JOIN certificacao ce ON ce.id_certificacao = l.id_certificacao
  LEFT JOIN certificadora c ON c.id_certificadora = ce.id_certificadora
 ORDER BY l.codigo_lote;

-- A5. LEFT JOIN + IS NULL: lotes que ainda não foram enviados a ninguém
SELECT l.codigo_lote, p.nome AS produto, l.quantidade_disponivel
  FROM lote l
  JOIN produto p     ON p.id_produto = l.id_produto
  LEFT JOIN remessa r ON r.id_lote   = l.id_lote
 WHERE r.id_remessa IS NULL;

-- A6. GROUP BY + agregações: colhido e disponível por produto
SELECT p.nome AS produto, p.unidade_medida,
       COUNT(*)                     AS lotes,
       SUM(l.quantidade)            AS total_colhido,
       SUM(l.quantidade_disponivel) AS total_disponivel
  FROM lote l
  JOIN produto p ON p.id_produto = l.id_produto
 GROUP BY p.nome, p.unidade_medida
 ORDER BY total_colhido DESC;

-- A7. GROUP BY + HAVING: produtores com 2 ou mais lotes certificados
SELECT pr.nome AS produtor, COUNT(*) AS lotes_certificados
  FROM lote l
  JOIN talhao t         ON t.id_talhao         = l.id_talhao
  JOIN propriedade prop ON prop.id_propriedade = t.id_propriedade
  JOIN produtor pr      ON pr.id_produtor      = prop.id_produtor
 WHERE l.id_certificacao IS NOT NULL
 GROUP BY pr.nome
HAVING COUNT(*) >= 2;

-- A8. Subconsulta: lotes com quantidade acima da média de todos os lotes
SELECT codigo_lote, quantidade
  FROM lote
 WHERE quantidade > (SELECT AVG(quantidade) FROM lote)
 ORDER BY quantidade DESC;

-- A9. Subconsulta com NOT EXISTS: produtores SEM certificação válida hoje
SELECT pr.nome, pr.email
  FROM produtor pr
 WHERE NOT EXISTS (
        SELECT 1
          FROM propriedade prop
          JOIN certificacao ce ON ce.id_propriedade = prop.id_propriedade
         WHERE prop.id_produtor = pr.id_produtor
           AND ce.status = 'ATIVA'
           AND CURRENT_DATE BETWEEN ce.data_emissao AND ce.data_validade);

-- A10. Impacto: distância média e % de circuito curto por ponto de venda
SELECT pv.nome AS ponto_venda,
       ROUND(AVG(r.distancia_km), 1)              AS km_medio,
       ROUND(100 * AVG(r.distancia_km <= 100), 1) AS pct_circuito_curto
  FROM remessa r
  JOIN ponto_venda pv ON pv.id_ponto_venda = r.id_ponto_venda
 GROUP BY pv.nome
 ORDER BY km_medio;

-- ---------------------------------------------------------------------
-- PARTE B - VIEW, PROCEDURE, TRIGGER E TRANSAÇÃO
-- ---------------------------------------------------------------------

-- B1. VIEW: a ficha que o consumidor vê (sem CPF/CNPJ do produtor)
SELECT codigo_lote, produto, produtor, propriedade, municipio,
       situacao_selo, certificadora, certificado_valido_ate, praticas_ultimos_12_meses
  FROM vw_rastreio_consumidor
 WHERE codigo_lote = 'LT-2026-0001';

-- B2. PROCEDURE: o app chama isto ao escanear o QR Code
-- (registra a consulta e devolve a ficha)
CALL sp_consultar_qr(SHA2('seed-LT-2026-0001', 256), 'APP');

-- B3. TRIGGER (RN02) - ESPERADO: ERRO
-- Lote colhido em 01/11/2026 com a certificação 6, que venceu em 31/08/2026
INSERT INTO lote (codigo_lote, id_talhao, id_produto, id_certificacao, data_colheita,
                  quantidade, quantidade_disponivel, qr_code_hash)
VALUES ('LT-DEMO-01', 7, 8, 6, '2026-11-01', 10, 10, SHA2('demo-01', 256));

-- B4. TRIGGER (RN03) - ESPERADO: ERRO
-- Talhão 9 recebeu herbicida em 15/03/2026. Para testar, criamos uma
-- certificação para a propriedade dele e tentamos certificar um lote.
INSERT INTO certificacao (id_propriedade, id_certificadora, numero_certificado, data_emissao, data_validade)
VALUES (6, 1, 'COB-DEMO-01', '2026-10-01', '2027-09-30');
INSERT INTO lote (codigo_lote, id_talhao, id_produto, id_certificacao, data_colheita,
                  quantidade, quantidade_disponivel, qr_code_hash)
VALUES ('LT-DEMO-02', 9, 3, LAST_INSERT_ID(), '2026-11-20', 10, 10, SHA2('demo-02', 256));

-- B5. TRANSAÇÃO (RN08) - ESPERADO: ERRO e ROLLBACK
-- Remessa de 9999 unidades de um lote que tem 200: nada é gravado
SELECT quantidade_disponivel AS saldo_antes FROM lote WHERE codigo_lote = 'LT-2026-0005';
CALL sp_registrar_remessa(5, 1, 9999, 'Coop. Vale Verde', 65);
SELECT quantidade_disponivel AS saldo_depois FROM lote WHERE codigo_lote = 'LT-2026-0005';

-- B6. TRANSAÇÃO OK: remessa válida de 50 kg, o saldo cai de 200 para 150
CALL sp_registrar_remessa(5, 4, 50, 'Coop. Vale Verde', 75);
SELECT quantidade_disponivel AS saldo_depois FROM lote WHERE codigo_lote = 'LT-2026-0005';

-- B7. TRIGGER (RN06): a certificadora suspende a certificação 1
-- e os lotes em estoque do Sítio Boa Esperança ficam BLOQUEADOS
SELECT codigo_lote, status FROM lote WHERE id_certificacao = 1;
UPDATE certificacao SET status = 'SUSPENSA' WHERE id_certificacao = 1;
SELECT codigo_lote, status FROM lote WHERE id_certificacao = 1;

-- B8. O consumidor escaneia de novo: agora aparece "SELO SUSPENSO"
SELECT codigo_lote, situacao_selo FROM vw_rastreio_consumidor WHERE codigo_lote = 'LT-2026-0001';

-- B9. AUDITORIA (RN05): tudo o que mudou nos lotes ficou registrado
SELECT l.codigo_lote, a.campo, a.valor_antigo, a.valor_novo, a.usuario_bd, a.data_hora
  FROM auditoria_lote a
  JOIN lote l ON l.id_lote = a.id_lote
 ORDER BY a.id_auditoria DESC
 LIMIT 10;

-- B10. RECALL: para quais pontos de venda o lote LT-2026-0004 foi enviado
SELECT pv.nome AS ponto_venda, m.nome AS cidade, r.quantidade, r.data_envio
  FROM remessa r
  JOIN lote l         ON l.id_lote         = r.id_lote
  JOIN ponto_venda pv ON pv.id_ponto_venda = r.id_ponto_venda
  JOIN municipio m    ON m.id_municipio    = pv.id_municipio
 WHERE l.codigo_lote = 'LT-2026-0004';

-- ---------------------------------------------------------------------
-- PARTE C - INTEGRIDADE, ÍNDICES E SEGURANÇA
-- ---------------------------------------------------------------------

-- C1. INTEGRIDADE REFERENCIAL - ESPERADO: ERRO 1451
-- Não dá para apagar um produtor que tem propriedades (FK com RESTRICT)
DELETE FROM produtor WHERE id_produtor = 1;

-- C2. CHECK - ESPERADO: ERRO 3819 (CPF com letras)
INSERT INTO produtor (nome, tipo_pessoa, documento) VALUES ('Teste', 'PF', '123ABC45678');

-- C3. ÍNDICE: o EXPLAIN mostra o uso de idx_certificacao_validade (coluna "key")
EXPLAIN SELECT numero_certificado, data_validade
          FROM certificacao
         WHERE status = 'ATIVA'
           AND data_validade BETWEEN CURRENT_DATE AND DATE_ADD(CURRENT_DATE, INTERVAL 90 DAY);

-- C4. SEGURANÇA: o que cada papel pode fazer
SHOW GRANTS FOR 'app_qrcode'@'%' USING 'r_consumidor_app';
SHOW GRANTS FOR 'analista'@'%'   USING 'r_analista';

-- =====================================================================
-- MODELOS PARA PERGUNTAS DO PROFESSOR (troque os valores entre < >)
-- =====================================================================

-- M1. Lotes de um produtor específico
-- SELECT l.codigo_lote, p.nome AS produto, l.data_colheita, l.status
--   FROM lote l
--   JOIN produto p        ON p.id_produto        = l.id_produto
--   JOIN talhao t         ON t.id_talhao         = l.id_talhao
--   JOIN propriedade prop ON prop.id_propriedade = t.id_propriedade
--  WHERE prop.id_produtor = <id do produtor>;

-- M2. Quantos lotes em cada status
-- SELECT status, COUNT(*) FROM lote GROUP BY status;

-- M3. Remessas de um ponto de venda num período
-- SELECT * FROM remessa
--  WHERE id_ponto_venda = <id>
--    AND data_envio BETWEEN '<2026-10-01>' AND '<2026-10-31 23:59:59>';

-- M4. Práticas aplicadas num talhão (caderno de campo)
-- SELECT rm.data_aplicacao, pc.nome, pc.permitida_organico, rm.responsavel
--   FROM registro_manejo rm
--   JOIN pratica_cultivo pc ON pc.id_pratica = rm.id_pratica
--  WHERE rm.id_talhao = <id do talhão>
--  ORDER BY rm.data_aplicacao;

-- M5. Cadastrar um produtor novo e uma propriedade (INSERT)
-- INSERT INTO produtor (nome, tipo_pessoa, documento, email)
-- VALUES ('<Nome>', 'PF', '<11 dígitos>', '<email>');
-- INSERT INTO propriedade (id_produtor, id_municipio, nome, area_hectares)
-- VALUES (LAST_INSERT_ID(), 1, '<Nome do sítio>', 5.0);

-- M6. Atualizar um dado (UPDATE pela chave primária)
-- UPDATE produtor SET telefone = '<novo telefone>' WHERE id_produtor = <id>;

-- M7. Consultas de QR Code por canal (APP x WEB)
-- SELECT canal, COUNT(*) FROM consulta_qr GROUP BY canal;

-- Para voltar a base ao estado inicial: rode 00_banco_completo.sql de novo.
