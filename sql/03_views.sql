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
