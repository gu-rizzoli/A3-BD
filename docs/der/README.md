# DER: modelos conceitual e lógico

| Arquivo | O que é | Use para |
|---|---|---|
| `der_conceitual.png` / `.pdf` / `.svg` | **Modelo conceitual** em notação de Chen (entidade, relacionamento, atributo, cardinalidade mín/máx) | Relatório (seção 3) e slide de modelagem |
| `der_logico.png` / `.pdf` / `.svg` | **Modelo lógico**: tabelas com tipos, PK, FK, UK e pé de galinha | Relatório (seção 3) e slide de modelagem |
| `fonte/` | Scripts Python + Graphviz que geram os diagramas | Regenerar depois de mudar algo |

> Para o relatório em PDF, use o **`.pdf`** ou o **`.svg`** dos diagramas: eles são vetoriais e não perdem qualidade no zoom.

## Do conceitual para o lógico (o que explicar na apresentação)

1. **Cada entidade virou uma tabela**, e o identificador virou a **PK**.
2. **Relacionamento 1:N:** a PK do lado "1" vai como **FK** para a tabela do lado "N". Exemplo: `possui` (PRODUTOR 1:N PROPRIEDADE) virou `propriedade.id_produtor`.
3. **Relacionamento (0,1):N:** a FK aceita NULL. Exemplo: `certifica` virou `lote.id_certificacao NULL`, porque um lote pode não ter selo.
4. **Relacionamento N:N com atributos virou tabela própria:**
   - `aplica` (TALHAO N:N PRATICA_CULTIVO) virou **`registro_manejo`**;
   - `enviado para` (LOTE N:N PONTO_VENDA) virou **`remessa`**.

   Elas ganharam PK própria (`id_registro`, `id_remessa`) porque o mesmo par pode se repetir em datas diferentes.
5. **3FN:** `lote` não guarda produtor nem propriedade, que são descobertos pelo `talhao`. Isso evita dependência transitiva. E `municipio` é uma tabela, em vez de texto repetido em propriedade e ponto de venda.

## Esquema relacional (notação textual)

PK **sublinhada**; FK com `#` e a tabela de origem entre colchetes.

- **municipio** (<u>id_municipio</u>, nome, uf)
- **produtor** (<u>id_produtor</u>, nome, tipo_pessoa, documento, email, telefone, data_cadastro)
- **propriedade** (<u>id_propriedade</u>, #id_produtor [produtor], #id_municipio [municipio], nome, area_hectares, latitude, longitude)
- **talhao** (<u>id_talhao</u>, #id_propriedade [propriedade], codigo, area_hectares)
- **certificadora** (<u>id_certificadora</u>, nome, cnpj, tipo_garantia, registro_mapa)
- **certificacao** (<u>id_certificacao</u>, #id_propriedade [propriedade], #id_certificadora [certificadora], numero_certificado, data_emissao, data_validade, status)
- **pratica_cultivo** (<u>id_pratica</u>, nome, descricao, permitida_organico)
- **registro_manejo** (<u>id_registro</u>, #id_talhao [talhao], #id_pratica [pratica_cultivo], data_aplicacao, responsavel, observacao)
- **categoria_produto** (<u>id_categoria</u>, nome)
- **produto** (<u>id_produto</u>, #id_categoria [categoria_produto], nome, unidade_medida)
- **lote** (<u>id_lote</u>, codigo_lote, #id_talhao [talhao], #id_produto [produto], #id_certificacao [certificacao] *(nulo)*, data_colheita, quantidade, quantidade_disponivel, status, qr_code_hash)
- **ponto_venda** (<u>id_ponto_venda</u>, #id_municipio [municipio], nome, tipo)
- **remessa** (<u>id_remessa</u>, #id_lote [lote], #id_ponto_venda [ponto_venda], quantidade, data_envio, data_recebimento, transportadora, distancia_km)
- **consulta_qr** (<u>id_consulta</u>, #id_lote [lote], data_hora, canal)
- **auditoria_lote** (<u>id_auditoria</u>, #id_lote [lote], campo, valor_antigo, valor_novo, usuario_bd, data_hora)

## Regenerar os diagramas

```bash
sudo apt install graphviz
cd fonte
python3 gerar_conceitual.py conceitual.dot && neato -n2 -Tpdf conceitual.dot -o ../der_conceitual.pdf
python3 gerar_logico.py logico.dot && dot -Tpdf logico.dot -o ../der_logico.pdf
```
