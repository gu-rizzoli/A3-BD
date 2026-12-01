"""Gera o modelo lógico (tabelas, PK/FK, pé de galinha) em Graphviz."""
import subprocess, sys

# (tabela, [(coluna, tipo, chave)])  chave: PK, FK, PK/FK, UK ou ''
T = {
 "produtor": [("id_produtor","INT","PK"),("nome","VARCHAR(150)",""),("tipo_pessoa","ENUM('PF','PJ')",""),
              ("documento","VARCHAR(14)","UK"),("email","VARCHAR(150)",""),("telefone","VARCHAR(20)",""),
              ("data_cadastro","DATE","")],
 "municipio": [("id_municipio","INT","PK"),("nome","VARCHAR(100)",""),("uf","CHAR(2)","")],
 "propriedade": [("id_propriedade","INT","PK"),("id_produtor","INT","FK"),("id_municipio","INT","FK"),
                 ("nome","VARCHAR(120)",""),("area_hectares","DECIMAL(10,2)",""),
                 ("latitude","DECIMAL(9,6)",""),("longitude","DECIMAL(9,6)","")],
 "talhao": [("id_talhao","INT","PK"),("id_propriedade","INT","FK"),("codigo","VARCHAR(20)",""),
            ("area_hectares","DECIMAL(10,2)","")],
 "certificadora": [("id_certificadora","INT","PK"),("nome","VARCHAR(150)",""),("cnpj","CHAR(14)","UK"),
                   ("tipo_garantia","ENUM(...)",""),("registro_mapa","VARCHAR(30)","")],
 "certificacao": [("id_certificacao","INT","PK"),("id_propriedade","INT","FK"),("id_certificadora","INT","FK"),
                  ("numero_certificado","VARCHAR(40)",""),("data_emissao","DATE",""),
                  ("data_validade","DATE",""),("status","ENUM(...)","")],
 "pratica_cultivo": [("id_pratica","INT","PK"),("nome","VARCHAR(100)","UK"),("descricao","VARCHAR(255)",""),
                     ("permitida_organico","BOOLEAN","")],
 "registro_manejo": [("id_registro","INT","PK"),("id_talhao","INT","FK"),("id_pratica","INT","FK"),
                     ("data_aplicacao","DATE",""),("responsavel","VARCHAR(100)",""),("observacao","VARCHAR(255)","")],
 "categoria_produto": [("id_categoria","INT","PK"),("nome","VARCHAR(60)","UK")],
 "produto": [("id_produto","INT","PK"),("id_categoria","INT","FK"),("nome","VARCHAR(100)","UK"),
             ("unidade_medida","ENUM(...)","")],
 "lote": [("id_lote","INT","PK"),("codigo_lote","VARCHAR(30)","UK"),("id_talhao","INT","FK"),
          ("id_produto","INT","FK"),("id_certificacao","INT NULL","FK"),("data_colheita","DATE",""),
          ("quantidade","DECIMAL(10,2)",""),("quantidade_disponivel","DECIMAL(10,2)",""),
          ("status","ENUM(...)",""),("qr_code_hash","CHAR(64)","UK")],
 "ponto_venda": [("id_ponto_venda","INT","PK"),("id_municipio","INT","FK"),("nome","VARCHAR(120)",""),
                 ("tipo","ENUM(...)","")],
 "remessa": [("id_remessa","INT","PK"),("id_lote","INT","FK"),("id_ponto_venda","INT","FK"),
             ("quantidade","DECIMAL(10,2)",""),("data_envio","DATETIME",""),("data_recebimento","DATETIME",""),
             ("transportadora","VARCHAR(100)",""),("distancia_km","DECIMAL(7,1)","")],
 "consulta_qr": [("id_consulta","BIGINT","PK"),("id_lote","INT","FK"),("data_hora","DATETIME",""),
                 ("canal","ENUM('APP','WEB')","")],
 "auditoria_lote": [("id_auditoria","BIGINT","PK"),("id_lote","INT","FK"),("campo","VARCHAR(40)",""),
                    ("valor_antigo","VARCHAR(100)",""),("valor_novo","VARCHAR(100)",""),
                    ("usuario_bd","VARCHAR(100)",""),("data_hora","DATETIME","")],
}

# (filha, coluna FK, mãe, cardinalidade lado filho, lado mãe)
# lado filho: '0n' = zero ou muitos, '1n' = um ou muitos ; lado mãe: '11' = exatamente um, '01' = zero ou um
R = [
 ("propriedade","id_produtor","produtor","0n","11"),
 ("propriedade","id_municipio","municipio","0n","11"),
 ("talhao","id_propriedade","propriedade","1n","11"),
 ("certificacao","id_propriedade","propriedade","0n","11"),
 ("certificacao","id_certificadora","certificadora","0n","11"),
 ("registro_manejo","id_talhao","talhao","0n","11"),
 ("registro_manejo","id_pratica","pratica_cultivo","0n","11"),
 ("produto","id_categoria","categoria_produto","0n","11"),
 ("lote","id_talhao","talhao","0n","11"),
 ("lote","id_produto","produto","0n","11"),
 ("lote","id_certificacao","certificacao","0n","01"),
 ("ponto_venda","id_municipio","municipio","0n","11"),
 ("remessa","id_lote","lote","0n","11"),
 ("remessa","id_ponto_venda","ponto_venda","0n","11"),
 ("consulta_qr","id_lote","lote","0n","11"),
 ("auditoria_lote","id_lote","lote","0n","11"),
]

COR_CAB = "#2E6B3F"   # verde
COR_PK  = "#FFF4CC"
COR_FK  = "#E3EEF9"

def label(nome, cols):
    rows = [f'<TR><TD COLSPAN="3" BGCOLOR="{COR_CAB}" ALIGN="CENTER"><FONT COLOR="white" POINT-SIZE="13"><B>{nome}</B></FONT></TD></TR>']
    for c, tipo, k in cols:
        bg = COR_PK if "PK" in k else (COR_FK if "FK" in k else "white")
        cname = f"<B><U>{c}</U></B>" if "PK" in k else (f"<I>{c}</I>" if "FK" in k else c)
        kk = f"<B>{k}</B>" if k else " "
        rows.append(f'<TR><TD BGCOLOR="{bg}" ALIGN="LEFT" WIDTH="38" PORT="k_{c}"><FONT POINT-SIZE="9">{kk}</FONT></TD>'
                    f'<TD BGCOLOR="{bg}" ALIGN="LEFT" PORT="{c}">{cname}</TD>'
                    f'<TD BGCOLOR="{bg}" ALIGN="LEFT" PORT="{c}_r"><FONT COLOR="#555555" POINT-SIZE="9">{tipo}</FONT></TD></TR>')
    return '<<TABLE BORDER="1" CELLBORDER="0" CELLSPACING="0" CELLPADDING="4" COLOR="#2E6B3F">' + "".join(rows) + "</TABLE>>"

ARR = {"0n": "crowodot", "1n": "crowtee", "11": "teetee", "01": "teeodot"}

out = ['digraph G {',
       'graph [rankdir=LR, splines=spline, nodesep=0.5, ranksep=1.1, pad=0.4, fontname="DejaVu Sans", '
       'label=<<B>Modelo Lógico — Rastreabilidade de Produtos Orgânicos (MySQL)</B><BR/>'
       '<FONT POINT-SIZE="11">PK = chave primária (sublinhada) · FK = chave estrangeira (itálico) · UK = valor único · '
       'Notação pé de galinha: ─┼┼ exatamente 1 · ─o┼ zero ou 1 · ─o&lt; zero ou muitos · ─┼&lt; um ou muitos</FONT>>, '
       'labelloc=t, fontsize=18];',
       'node [shape=plaintext, fontname="DejaVu Sans", fontsize=11];',
       'edge [dir=both, color="#444444", penwidth=1.2, arrowsize=1.1];']
for n, cols in T.items():
    out.append(f'{n} [label={label(n, cols)}];')
for f, col, m, cf, cm in R:
    out.append(f'{m}:{T[m][0][0]}_r:e -> {f}:k_{col}:w [arrowtail={ARR[cm]}, arrowhead={ARR[cf]}];')
out.append('}')
open(sys.argv[1], "w").write("\n".join(out))
