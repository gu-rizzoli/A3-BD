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
