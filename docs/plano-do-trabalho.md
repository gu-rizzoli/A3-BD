# Plano do trabalho - A3 Rastreabilidade de Orgânicos

## Checklist das entregas

- [x] Scripts SQL: criação, constraints, índices, views, triggers, procedures, relatórios e dados de teste
- [x] DER conceitual e lógico (docs/der). Se o professor exigir uma ferramenta específica (brModelo etc.), redesenhar a partir dele
- [ ] Repositório no GitHub com todos os membros como colaboradores
- [ ] Relatório final **em PDF** (outro formato não é aceito)
- [ ] Slides da apresentação
- [ ] Ensaio da apresentação, com todos conseguindo explicar **todas** as partes

> **Atenção:** a avaliação oral é **individual**. Cada um deve conseguir explicar o DER, pelo menos 2 triggers, a procedure com transação e a parte de segurança. Quem não souber explicar perde nota.

## Divisão sugerida (ajustem ao tamanho do grupo)

| Pessoa | Fica responsável por | Apresenta |
|---|---|---|
| 1 | Diagnóstico do problema: dados reais sobre orgânicos e confiança nos selos | Parte 1 |
| 2 | DER na ferramenta + explicação da normalização | Parte 3 |
| 3 | Triggers e procedures (regras RN01 a RN08) + roteiro de demonstração | Parte 3 |
| 4 | Segurança, backup, viabilidade técnica e financeira | Parte 4 |
| 5 | Relatórios (indicadores de impacto), conclusão e revisão final do PDF | Partes 2 e 5 |

## Roteiro do relatório (segue a estrutura da apresentação)

1. **Diagnóstico e problema.** Como funciona hoje: certificação por auditoria, OPAC e OCS, caderno de campo em papel, selo sem verificação pelo consumidor. Dores ligadas a dados: informação espalhada, impossível fazer recall, fraude de selo.
2. **Visão de transformação.** O QR Code liga o consumidor ao campo. Valor ambiental (menos agrotóxico, circuito curto medido em km), social (renda do pequeno produtor e confiança do consumidor) e econômico (preço-prêmio do orgânico justificado, recall rápido).
3. **Modelagem e requisitos.** Requisitos funcionais, DER, dicionário de dados (tabela por tabela) e justificativa da 3FN. Regras RN01 a RN08 e onde cada uma é garantida.
4. **Arquitetura, segurança e viabilidade.** Por que MySQL (gratuito, relacional, triggers e transações ACID, roda em nuvem barata). Papéis e permissões, LGPD, backup e recuperação, monitoramento. Custo estimado de servidor em nuvem.
5. **Considerações finais.** Aprendizados, dificuldades, indicadores de impacto (% certificado, km médio, consultas de QR) e próximos passos: app mobile, integração com o cadastro nacional de produtores orgânicos, sensores no campo.

## Roteiro de demonstração (2-3 min na apresentação)

1. `CALL sp_consultar_qr(...)` mostra a ficha que o consumidor vê.
2. Tentar certificar lote do talhão com herbicida (T3) mostra o banco bloqueando.
3. Suspender uma certificação (T7) faz os lotes virarem BLOQUEADO automaticamente.
4. Consultar o QR de novo: aparece "SELO SUSPENSO".
5. Relatório R6 (recall): para onde foi o lote.
6. Auditoria (R8): tudo ficou registrado.

## Próximos passos do grupo

1. Revisar os scripts juntos e mudar o que quiserem (nomes, dados de teste).
2. Criar o repositório e subir a pasta.
3. Desenhar o DER na ferramenta pedida pelo professor.
4. Escrever o relatório seguindo o roteiro acima.
