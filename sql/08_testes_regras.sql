-- =====================================================================
-- Script 08: testes das regras de negócio
-- Rode um bloco de cada vez (no Workbench: selecione o bloco e Ctrl+Enter).
-- Os blocos marcados "ESPERADO: ERRO" DEVEM falhar - isso prova que o
-- banco protege a integridade dos dados.
-- Para rodar tudo de uma vez pelo terminal:
--   mysql -u root -p --force < sql/08_testes_regras.sql
-- =====================================================================
USE rastreio_organicos;

-- T1 (RN01) ESPERADO: ERRO - certificação da propriedade 1 usada em
-- talhão da propriedade 2.
INSERT INTO lote (codigo_lote, id_talhao, id_produto, id_certificacao, data_colheita,
                  quantidade, quantidade_disponivel, qr_code_hash)
VALUES ('LT-TESTE-T1', 3, 1, 1, '2026-11-01', 10, 10, SHA2('t1', 256));

-- T2 (RN02) ESPERADO: ERRO - colheita depois do vencimento da certificação 6.
INSERT INTO lote (codigo_lote, id_talhao, id_produto, id_certificacao, data_colheita,
                  quantidade, quantidade_disponivel, qr_code_hash)
VALUES ('LT-TESTE-T2', 7, 8, 6, '2026-11-01', 10, 10, SHA2('t2', 256));

-- T3 (RN03) ESPERADO: ERRO - tentar certificar lote do talhão 9, que
-- recebeu herbicida em 15/03/2026. (Mesmo que existisse certificação
-- para a propriedade 6, o trigger barraria. Aqui simulamos criando uma.)
INSERT INTO certificacao (id_propriedade, id_certificadora, numero_certificado,
                          data_emissao, data_validade)
VALUES (6, 1, 'COB-TESTE-T3', '2026-10-01', '2027-09-30');
INSERT INTO lote (codigo_lote, id_talhao, id_produto, id_certificacao, data_colheita,
                  quantidade, quantidade_disponivel, qr_code_hash)
VALUES ('LT-TESTE-T3', 9, 3, LAST_INSERT_ID(), '2026-11-20', 10, 10, SHA2('t3', 256));

-- T4 (procedure) OK - registrar um lote novo pela procedure.
CALL sp_registrar_lote(1, 2, 1, '2026-11-28', 60, @codigo, @qr);
SELECT @codigo AS codigo_gerado, @qr AS qr_gerado;

-- T5 (RN08 + transação) ESPERADO: ERRO - remessa maior que o saldo.
-- O ROLLBACK garante que nada foi gravado.
CALL sp_registrar_remessa(12, 1, 9999, 'Coop. Vale Verde', 65);
SELECT quantidade_disponivel AS saldo_continua_250 FROM lote WHERE id_lote = 12;

-- T6 (RN08 + RN04) OK - remessa de todo o saldo: lote vira ESGOTADO.
CALL sp_registrar_remessa(12, 1, 250, 'Coop. Vale Verde', 65);
SELECT codigo_lote, quantidade_disponivel, status FROM lote WHERE id_lote = 12;

-- T7 (RN06) OK - certificadora suspende a certificação 1:
-- os lotes em estoque do Sítio Boa Esperança são BLOQUEADOS.
UPDATE certificacao SET status = 'SUSPENSA' WHERE id_certificacao = 1;
SELECT codigo_lote, status FROM lote WHERE id_certificacao = 1;

-- T8 (RN08) ESPERADO: ERRO - remessa de lote bloqueado.
CALL sp_registrar_remessa(11, 4, 10, 'Própria', 40);

-- T9 (RN07) OK - lançamento atrasado de inseticida no talhão 4
-- bloqueia lotes certificados colhidos depois da aplicação.
INSERT INTO registro_manejo (id_talhao, id_pratica, data_aplicacao, responsavel, observacao)
VALUES (4, 9, '2026-10-01', 'Equipe Vale Verde', 'Lançamento retroativo');
SELECT codigo_lote, status FROM lote WHERE id_talhao = 4;

-- T10 (consumidor) OK - leitura do QR Code: registra a consulta
-- e mostra a ficha do lote (repare na situação do selo).
CALL sp_consultar_qr(SHA2('seed-LT-2026-0011', 256), 'APP');

-- T11 (RN05) OK - tudo o que aconteceu acima ficou na auditoria.
SELECT l.codigo_lote, a.campo, a.valor_antigo, a.valor_novo, a.usuario_bd, a.data_hora
  FROM auditoria_lote a JOIN lote l ON l.id_lote = a.id_lote
 ORDER BY a.id_auditoria;

-- T12 (constraint) ESPERADO: ERRO - CPF com letras viola o CHECK.
INSERT INTO produtor (nome, tipo_pessoa, documento) VALUES ('Teste', 'PF', '123ABC45678');

-- Para voltar ao estado inicial, rode de novo os scripts 01 a 06.
