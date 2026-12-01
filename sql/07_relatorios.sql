-- =====================================================================
-- Script 07: consultas de relatório (indicadores do projeto)
-- =====================================================================
USE rastreio_organicos;

-- ---------------------------------------------------------------------
-- R1. Produção por produtor e produto, com % que saiu com selo orgânico
-- ---------------------------------------------------------------------
SELECT pr.nome                                             AS produtor,
       p.nome                                              AS produto,
       p.unidade_medida,
       SUM(l.quantidade)                                   AS total_colhido,
       SUM(CASE WHEN l.id_certificacao IS NOT NULL
                THEN l.quantidade ELSE 0 END)              AS total_certificado,
       ROUND(100 * SUM(CASE WHEN l.id_certificacao IS NOT NULL
                            THEN l.quantidade ELSE 0 END)
                 / SUM(l.quantidade), 1)                   AS pct_certificado
  FROM lote l
  JOIN produto p        ON p.id_produto        = l.id_produto
  JOIN talhao t         ON t.id_talhao         = l.id_talhao
  JOIN propriedade prop ON prop.id_propriedade = t.id_propriedade
  JOIN produtor pr      ON pr.id_produtor      = prop.id_produtor
 GROUP BY pr.nome, p.nome, p.unidade_medida
 ORDER BY pr.nome, total_colhido DESC;

-- ---------------------------------------------------------------------
-- R2. Certificações que vencem nos próximos 90 dias
-- ---------------------------------------------------------------------
SELECT * FROM vw_certificacoes_a_vencer ORDER BY dias_restantes;

-- ---------------------------------------------------------------------
-- R3. Produtores SEM nenhuma certificação válida hoje (subconsulta)
-- ---------------------------------------------------------------------
SELECT pr.id_produtor, pr.nome, pr.email
  FROM produtor pr
 WHERE NOT EXISTS (
        SELECT 1
          FROM propriedade prop
          JOIN certificacao ce ON ce.id_propriedade = prop.id_propriedade
         WHERE prop.id_produtor = pr.id_produtor
           AND ce.status = 'ATIVA'
           AND CURRENT_DATE BETWEEN ce.data_emissao AND ce.data_validade
       );

-- ---------------------------------------------------------------------
-- R4. Impacto ambiental: distância percorrida até cada ponto de venda
-- ("circuito curto" = até 100 km entre o campo e o ponto de venda)
-- ---------------------------------------------------------------------
SELECT pv.nome                                            AS ponto_venda,
       pv.tipo,
       COUNT(*)                                           AS remessas,
       ROUND(AVG(r.distancia_km), 1)                      AS distancia_media_km,
       SUM(r.distancia_km)                                AS km_totais,
       ROUND(100 * AVG(r.distancia_km <= 100), 1)         AS pct_circuito_curto
  FROM remessa r
  JOIN ponto_venda pv ON pv.id_ponto_venda = r.id_ponto_venda
 GROUP BY pv.nome, pv.tipo
 ORDER BY distancia_media_km;

-- ---------------------------------------------------------------------
-- R5. Engajamento do consumidor: consultas de QR Code por produto
-- ---------------------------------------------------------------------
SELECT p.nome                         AS produto,
       COUNT(c.id_consulta)           AS consultas,
       SUM(c.canal = 'APP')           AS via_app,
       SUM(c.canal = 'WEB')           AS via_web,
       COUNT(DISTINCT c.id_lote)      AS lotes_consultados
  FROM consulta_qr c
  JOIN lote l    ON l.id_lote    = c.id_lote
  JOIN produto p ON p.id_produto = l.id_produto
 GROUP BY p.nome
 ORDER BY consultas DESC;

-- ---------------------------------------------------------------------
-- R6. RECALL: dado um lote com problema, para onde ele foi?
-- (quais pontos de venda receberam, quanto e quando)
-- ---------------------------------------------------------------------
SET @codigo_lote = 'LT-2026-0004';

SELECT l.codigo_lote, p.nome AS produto, pr.nome AS produtor,
       pv.nome AS ponto_venda, m.nome AS cidade_ponto_venda,
       r.quantidade, r.data_envio, r.data_recebimento
  FROM lote l
  JOIN produto p        ON p.id_produto        = l.id_produto
  JOIN talhao t         ON t.id_talhao         = l.id_talhao
  JOIN propriedade prop ON prop.id_propriedade = t.id_propriedade
  JOIN produtor pr      ON pr.id_produtor      = prop.id_produtor
  JOIN remessa r        ON r.id_lote           = l.id_lote
  JOIN ponto_venda pv   ON pv.id_ponto_venda   = r.id_ponto_venda
  JOIN municipio m      ON m.id_municipio      = pv.id_municipio
 WHERE l.codigo_lote = @codigo_lote
 ORDER BY r.data_envio;

-- ---------------------------------------------------------------------
-- R7. Talhões com prática PROIBIDA nos últimos 12 meses (risco)
-- ---------------------------------------------------------------------
SELECT prop.nome AS propriedade, t.codigo AS talhao, pc.nome AS pratica,
       rm.data_aplicacao, rm.responsavel
  FROM registro_manejo rm
  JOIN pratica_cultivo pc ON pc.id_pratica       = rm.id_pratica
  JOIN talhao t           ON t.id_talhao         = rm.id_talhao
  JOIN propriedade prop   ON prop.id_propriedade = t.id_propriedade
 WHERE pc.permitida_organico = FALSE
   AND rm.data_aplicacao >= DATE_SUB(CURRENT_DATE, INTERVAL 12 MONTH)
 ORDER BY rm.data_aplicacao DESC;

-- ---------------------------------------------------------------------
-- R8. Histórico de auditoria (quem alterou o quê nos lotes)
-- ---------------------------------------------------------------------
SELECT a.data_hora, l.codigo_lote, a.campo, a.valor_antigo, a.valor_novo, a.usuario_bd
  FROM auditoria_lote a
  JOIN lote l ON l.id_lote = a.id_lote
 ORDER BY a.data_hora DESC, a.id_auditoria DESC
 LIMIT 50;
