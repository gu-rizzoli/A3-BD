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
