# Rastreabilidade de Produtos Orgânicos e Agroecológicos

Projeto A3 de Banco de Dados (tema 16).

Banco de dados que acompanha um alimento orgânico **do talhão onde foi plantado até o ponto de venda**. Na embalagem vai um **QR Code** que o consumidor escaneia para ver de onde veio o produto, quem produziu, quais práticas foram usadas e se o selo orgânico é válido.

## Problema

- O produtor orgânico tem dificuldade de **provar a origem e as práticas** do que vende.
- O consumidor **desconfia dos selos**: não tem como conferir se o produto é mesmo orgânico.
- Quando aparece um problema (uso de agrotóxico, certificado suspenso), ninguém sabe **para onde foi aquele lote**.

## O que o banco garante (regras de negócio)

| Regra | O que faz | Onde |
|---|---|---|
| RN01 | Um lote só recebe selo de uma certificação **da mesma propriedade** | `trg_lote_bi` |
| RN02 | A certificação precisa estar **ativa e válida na data da colheita** | `trg_lote_bi` |
| RN03 | Não se certifica lote de talhão com **prática proibida nos 12 meses** anteriores | `trg_lote_bi` |
| RN04 | Lote com saldo zero vira **ESGOTADO** | `trg_lote_bu` |
| RN05 | Toda mudança de status/saldo/certificação de lote vai para a **auditoria** | `trg_lote_au` |
| RN06 | Certificação **suspensa/cancelada** bloqueia na hora os lotes em estoque | `trg_certificacao_au` |
| RN07 | Prática proibida lançada (mesmo com atraso) **bloqueia lotes afetados** | `trg_manejo_ai` |
| RN08 | Remessa só de lote **em estoque e com saldo** (dá baixa automática) | `trg_remessa_bi` / `trg_remessa_ai` |

## Estrutura do repositório

```
sql/
  00_banco_completo.sql  scripts 01 a 06 num arquivo só (cria a base limpa de uma vez)
  01_schema.sql          criação do banco, tabelas, PK/FK, CHECK, UNIQUE, índices
  02_triggers.sql        regras de negócio RN01 a RN08
  03_views.sql           ficha do consumidor, certificações a vencer, estoque
  04_procedures.sql      registrar lote, registrar remessa (transação), consultar QR
  05_seguranca.sql       papéis (roles), usuários e permissões (inclusive por coluna)
  06_dados_teste.sql     dados fictícios (5 produtores, 12 lotes, 13 remessas...)
  07_relatorios.sql      8 consultas de indicadores (R1 a R8)
  08_testes_regras.sql   12 testes que provam as regras (alguns DEVEM dar erro)
  09_queries_apresentacao.sql  as 5 queries da apresentação
  10_queries_extras.sql  consultas adicionais (JOINs, GROUP BY, subconsultas, índices, permissões)
docs/
  plano-do-trabalho.md   divisão de tarefas, roteiro do relatório e da apresentação
  der/                   DER conceitual e lógico (PNG/PDF/SVG) + esquema relacional
```

## Como rodar

**SGBD:** MySQL 8.0 ou superior.

No terminal:

```bash
cd sql
for f in 01 02 03 04 05 06; do mysql -u root -p < ${f}_*.sql; done
mysql -u root -p -t < 07_relatorios.sql
mysql -u root -p -t --force < 08_testes_regras.sql   # --force: continua após os erros esperados
```

No **MySQL Workbench**:

1. Abra `00_banco_completo.sql` e execute o arquivo inteiro (raio ⚡). Isso cria a base limpa.
2. Abra `09_queries_apresentacao.sql` (ou o `07`, `08` ou `10`), coloque o cursor dentro de uma query e aperte **Ctrl+Enter** para rodar só ela.

> Para gerar o DER visual no Workbench: *Database → Reverse Engineer* no banco `rastreio_organicos`.

## Modelo de dados (DER)

Os arquivos em PNG, PDF e SVG, o esquema relacional em texto e a explicação de como o modelo conceitual virou o lógico estão em [`docs/der/`](docs/der/README.md).

### Modelo conceitual (notação de Chen)
![Modelo conceitual](docs/der/der_conceitual.png)

### Modelo lógico
![Modelo lógico](docs/der/der_logico.png)

### Versão rápida (Mermaid, gerada pelo GitHub)

Normalizado até a **3FN**. Por exemplo, o `lote` não guarda produtor nem propriedade, porque isso vem pelo `talhao`. E `municipio` é uma tabela própria em vez de texto repetido.

```mermaid
erDiagram
    MUNICIPIO ||--o{ PROPRIEDADE : "localiza"
    MUNICIPIO ||--o{ PONTO_VENDA : "localiza"
    PRODUTOR ||--o{ PROPRIEDADE : "possui"
    PROPRIEDADE ||--|{ TALHAO : "dividida em"
    PROPRIEDADE ||--o{ CERTIFICACAO : "recebe"
    CERTIFICADORA ||--o{ CERTIFICACAO : "emite"
    TALHAO ||--o{ REGISTRO_MANEJO : "tem"
    PRATICA_CULTIVO ||--o{ REGISTRO_MANEJO : "aplicada em"
    TALHAO ||--o{ LOTE : "origina"
    PRODUTO ||--o{ LOTE : "é de"
    CATEGORIA_PRODUTO ||--o{ PRODUTO : "agrupa"
    CERTIFICACAO |o--o{ LOTE : "certifica"
    LOTE ||--o{ REMESSA : "enviado em"
    PONTO_VENDA ||--o{ REMESSA : "recebe"
    LOTE ||--o{ CONSULTA_QR : "consultado"
    LOTE ||--o{ AUDITORIA_LOTE : "auditado"

    PRODUTOR {
        int id_produtor PK
        varchar nome
        enum tipo_pessoa
        varchar documento UK
        varchar email
        varchar telefone
        date data_cadastro
    }
    MUNICIPIO {
        int id_municipio PK
        varchar nome
        char uf
    }
    PROPRIEDADE {
        int id_propriedade PK
        int id_produtor FK
        int id_municipio FK
        varchar nome
        decimal area_hectares
        decimal latitude
        decimal longitude
    }
    TALHAO {
        int id_talhao PK
        int id_propriedade FK
        varchar codigo
        decimal area_hectares
    }
    CERTIFICADORA {
        int id_certificadora PK
        varchar nome
        char cnpj UK
        enum tipo_garantia
        varchar registro_mapa
    }
    CERTIFICACAO {
        int id_certificacao PK
        int id_propriedade FK
        int id_certificadora FK
        varchar numero_certificado
        date data_emissao
        date data_validade
        enum status
    }
    PRATICA_CULTIVO {
        int id_pratica PK
        varchar nome UK
        varchar descricao
        boolean permitida_organico
    }
    REGISTRO_MANEJO {
        int id_registro PK
        int id_talhao FK
        int id_pratica FK
        date data_aplicacao
        varchar responsavel
        varchar observacao
    }
    CATEGORIA_PRODUTO {
        int id_categoria PK
        varchar nome UK
    }
    PRODUTO {
        int id_produto PK
        int id_categoria FK
        varchar nome UK
        enum unidade_medida
    }
    LOTE {
        int id_lote PK
        varchar codigo_lote UK
        int id_talhao FK
        int id_produto FK
        int id_certificacao FK "NULL = sem selo"
        date data_colheita
        decimal quantidade
        decimal quantidade_disponivel
        enum status
        char qr_code_hash UK
    }
    PONTO_VENDA {
        int id_ponto_venda PK
        int id_municipio FK
        varchar nome
        enum tipo
    }
    REMESSA {
        int id_remessa PK
        int id_lote FK
        int id_ponto_venda FK
        decimal quantidade
        datetime data_envio
        datetime data_recebimento
        varchar transportadora
        decimal distancia_km
    }
    CONSULTA_QR {
        bigint id_consulta PK
        int id_lote FK
        datetime data_hora
        enum canal
    }
    AUDITORIA_LOTE {
        bigint id_auditoria PK
        int id_lote FK
        varchar campo
        varchar valor_antigo
        varchar valor_novo
        varchar usuario_bd
        datetime data_hora
    }
```

## Segurança

| Papel | Pode | Não pode |
|---|---|---|
| `r_consumidor_app` | executar `sp_consultar_qr` | ler qualquer tabela diretamente |
| `r_produtor` | lançar manejo, registrar lotes e remessas | mexer em certificações |
| `r_certificadora` | ler caderno de campo, emitir certificação e mudar status/validade | apagar certificações |
| `r_analista` | ler tudo para relatórios | ver CPF/CNPJ, e-mail e telefone do produtor (LGPD) |
| `r_dba` | tudo | — |

Testado: o usuário do app recebe `SELECT command denied` ao tentar ler `lote`, e o analista recebe erro ao tentar ler `produtor.documento`.

**Backup e recuperação (proposta):**
- `mysqldump --single-transaction --routines --triggers` diário (backup completo).
- Binary log ligado, para recuperar até um ponto no tempo (*point-in-time recovery*).
- Cópia fora do servidor (nuvem) e teste de restauração mensal.
- Monitoramento: slow query log, e alertas de espaço em disco e de falha de backup.
