"""Gera o modelo conceitual (notação de Chen / estilo brModelo) com posições fixas."""
import sys

# Entidades: posição (pol.), lado dos atributos e atributos ('*' = identificador)
E = {
 "PRODUTOR":         ((2.5,12.5), "L", ["*id_produtor","nome","tipo_pessoa","documento","email","telefone","data_cadastro"]),
 "MUNICIPIO":        ((2.5,2),    "L", ["*id_municipio","nome","uf"]),
 "PROPRIEDADE":      ((8.5,9),    "R", ["*id_propriedade","nome","area_hectares","latitude","longitude"]),
 "CERTIFICADORA":    ((8.5,4),    "L", ["*id_certificadora","nome","cnpj","tipo_garantia","registro_mapa"]),
 "TALHAO":           ((15,14),    "R", ["*id_talhao","codigo","area_hectares"]),
 "PRATICA_CULTIVO":  ((15,19.5),  "R", ["*id_pratica","nome","descricao","permitida_organico"]),
 "CERTIFICACAO":     ((15,5),     "R", ["*id_certificacao","numero_certificado","data_emissao","data_validade","status"]),
 "LOTE":             ((21.5,9),   "L", ["*id_lote","codigo_lote","data_colheita","quantidade","quantidade_disponivel","status","qr_code_hash"]),
 "PRODUTO":          ((21.5,15.5),"L", ["*id_produto","nome","unidade_medida"]),
 "CATEGORIA_PRODUTO":((27.5,18.5),"R", ["*id_categoria","nome"]),
 "CONSULTA_QR":      ((28,13),    "R", ["*id_consulta","data_hora","canal"]),
 "AUDITORIA_LOTE":   ((28,8.5),   "R", ["*id_auditoria","campo","valor_antigo","valor_novo","usuario_bd","data_hora"]),
 "PONTO_VENDA":      ((28,2),     "R", ["*id_ponto_venda","nome","tipo"]),
}

# Relacionamentos: (nome, A, card. junto a A, B, card. junto a B, pos. do losango ou None, lado dos atributos, atributos)
# Leitura (padrão brModelo): a cardinalidade junto a uma entidade diz quantas
# ocorrências DELA se ligam a UMA ocorrência da outra entidade.
R = [
 ("possui",        "PRODUTOR","(1,1)",         "PROPRIEDADE","(0,n)",   None, None, []),
 ("localiza",      "MUNICIPIO","(1,1)",        "PROPRIEDADE","(0,n)",   (5.5,5.5), None, []),
 ("sedia",         "MUNICIPIO","(1,1)",        "PONTO_VENDA","(0,n)",   (15,2), None, []),
 ("dividida_em",   "PROPRIEDADE","(1,1)",      "TALHAO","(1,n)",        None, None, []),
 ("recebe",        "PROPRIEDADE","(1,1)",      "CERTIFICACAO","(0,n)",  None, None, []),
 ("emite",         "CERTIFICADORA","(1,1)",    "CERTIFICACAO","(0,n)",  None, None, []),
 ("aplica",        "TALHAO","(0,n)",           "PRATICA_CULTIVO","(0,n)", (15,16.75), "L", ["data_aplicacao","responsavel","observacao"]),
 ("classifica",    "CATEGORIA_PRODUTO","(1,1)","PRODUTO","(0,n)",       None, None, []),
 ("origina",       "TALHAO","(1,1)",           "LOTE","(0,n)",          None, None, []),
 ("colhido_como",  "PRODUTO","(1,1)",          "LOTE","(0,n)",          (21.5,12.25), None, []),
 ("certifica",     "CERTIFICACAO","(0,1)",     "LOTE","(0,n)",          None, None, []),
 ("enviado_para",  "LOTE","(0,n)",             "PONTO_VENDA","(0,n)",   (24.75,5.5), "R", ["quantidade","data_envio","data_recebimento","transportadora","distancia_km"]),
 ("consultado_em", "LOTE","(1,1)",             "CONSULTA_QR","(0,n)",   None, None, []),
 ("auditado_em",   "LOTE","(1,1)",             "AUDITORIA_LOTE","(0,n)",None, None, []),
]

VERDE = "#2E6B3F"
DX, DY = 2.45, 0.36
OVR = {"LOTE": (2.75, 0.4), "PROPRIEDADE": (2.65, 0.35)}   # (deslocamento lateral, deslocamento vertical)
import math          # deslocamento lateral e espaçamento vertical dos atributos
P = lambda x, y: f'"{x*72:.1f},{y*72:.1f}!"'

out = ['graph G {',
       'graph [splines=line, pad=0.5, fontname="DejaVu Sans", outputorder=edgesfirst, '
       'label=<<B>Modelo Conceitual (DER) — Rastreabilidade de Produtos Orgânicos</B><BR/>'
       '<FONT POINT-SIZE="12">Notação de Chen: retângulo = entidade · losango = relacionamento · elipse = atributo · '
       'atributo <U>sublinhado</U> (amarelo) = identificador<BR/>(mín,máx) junto a uma entidade = quantas ocorrências dela '
       'se ligam a UMA ocorrência da outra entidade do relacionamento</FONT>>, labelloc=t, fontsize=20];',
       'node [fontname="DejaVu Sans"];',
       'edge [color="#555555", fontname="DejaVu Sans", fontsize=13];']

def stack(owner, x, y, side, attrs):
    n = len(attrs)
    dx, oy = OVR.get(owner, (DX, 0))
    y = y + oy
    ax = x - dx if side == "L" else x + dx
    for i, a in enumerate(attrs):
        ay = y + (n - 1) * DY / 2 - i * DY
        ident = a.startswith("*")
        nome = a.lstrip("*")
        nid = f"{owner}__{nome}"
        lab = f"<<U>{nome}</U>>" if ident else f"<{nome}>"
        out.append(f'"{nid}" [pos={P(ax, ay)}, shape=ellipse, label={lab}, fontsize=11, style=filled, '
                   f'fillcolor="{"#FFF4CC" if ident else "white"}", color="#7A7A7A", width=1.75, height=0.3, fixedsize=true];')
        out.append(f'"{owner}" -- "{nid}" [color="#A0A0A0"];')

for e, ((x, y), side, attrs) in E.items():
    out.append(f'"{e}" [pos={P(x, y)}, shape=box, style=filled, fillcolor="{VERDE}", fontcolor=white, fontsize=14, '
               f'label=<<B>{e}</B>>, width=2.6, height=0.5, fixedsize=true];')
    stack(e, x, y, side, attrs)

SIDE = {("colhido_como","LOTE"): -1, ("colhido_como","PRODUTO"): -1, ("aplica","TALHAO"): -1, ("aplica","PRATICA_CULTIVO"): -1}

def card_pos(ent_xy, rel_xy, flip=1):
    """Ponto a 0,45 pol. da borda da entidade, ao longo da linha, deslocado para o lado."""
    (x1, y1), (x2, y2) = ent_xy, rel_xy
    L = math.hypot(x2 - x1, y2 - y1); ux, uy = (x2 - x1) / L, (y2 - y1) / L
    borda = min(1.3 / abs(ux) if ux else 1e9, 0.25 / abs(uy) if uy else 1e9)
    d = borda + 0.8
    nx, ny = -uy, ux
    if ny < 0: nx, ny = -nx, -ny          # sempre do lado de cima da linha
    nx, ny = nx * flip, ny * flip
    return (x1 + ux * d + nx * 0.25, y1 + uy * d + ny * 0.25)

for nome, a, ca, b, cb, rpos, side, attrs in R:
    pa, pb = E[a][0], E[b][0]
    rx, ry = rpos or ((pa[0] + pb[0]) / 2, (pa[1] + pb[1]) / 2)
    rid = f"R_{nome}"
    out.append(f'"{rid}" [pos={P(rx, ry)}, shape=diamond, style=filled, fillcolor="#E3EEF9", color="#2B5C8A", '
               f'fontsize=12, label="{nome.replace("_", " ")}", width=1.75, height=0.6, fixedsize=true];')
    out.append(f'"{a}" -- "{rid}" [penwidth=1.6];')
    out.append(f'"{rid}" -- "{b}" [penwidth=1.6];')
    # rótulos de cardinalidade como nós de texto (posição controlada)
    for ent, c, pe in ((a, ca, pa), (b, cb, pb)):
        cx, cy = card_pos(pe, (rx, ry), SIDE.get((nome, ent), 1))
        out.append(f'"card_{nome}_{ent}" [pos={P(cx, cy)}, shape=plaintext, label=<<B>{c}</B>>, '
                   f'fontcolor="#B03A2E", fontsize=13, style=filled, fillcolor="white", width=0.55, height=0.25, fixedsize=true];')
    if attrs:
        stack(rid, rx, ry, side, attrs)

out.append('}')
open(sys.argv[1], "w").write("\n".join(out))
