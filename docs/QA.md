# QA

Roteiros de validação de cada etapa e de cada fase de QA dos marcos, como manda o ciclo de `docs/PLANO-DE-IMPLEMENTACAO.md`.

Como cada caso é verificado:

- **auto:** teste automático em `scripts/test.sh`;
- **script:** comando ou ferramenta rodada sobre o build Release, com a saída anotada;
- **manual:** passo feito à mão na interface;
- **você:** passo que só você consegue fazer (interface, senha, permissões).

Resultado: ✅ passou · ❌ falhou · ⏳ pendente.

---

## Etapa 3 — Motor de varredura

| # | Caso | Como | Resultado |
|---|---|---|---|
| E3-01 | Numa árvore de teste com arquivos, pastas e links, a contagem de itens e os tamanhos alocados batem com o `lstat` de cada item | auto | ⏳ |
| E3-02 | Um arquivo com vários hard links conta uma vez só | auto | ⏳ |
| E3-03 | Links simbólicos não são seguidos, nem para pastas, nem em laço | auto | ⏳ |
| E3-04 | Um pacote (`.app`) vira um item só, com o tamanho de todo o conteúdo, quando pedido | auto | ⏳ |
| E3-05 | Uma pasta sem permissão de leitura é contada como inacessível e a varredura continua | auto | ⏳ |
| E3-06 | O cancelamento interrompe a varredura | auto | ⏳ |
| E3-07 | O progresso sai no máximo 10 vezes por segundo, e uma última vez no fim | auto | ⏳ |
| E3-08 | Nomes com acentos, emoji e espaços voltam intactos | auto | ⏳ |
| E3-09 | Uma pasta com milhares de itens, mais do que cabe num buffer, é listada inteira | auto | ⏳ |
| E3-10 | Na árvore compacta, o tamanho de cada pasta é a soma dos filhos, e os filhos de uma pasta ficam juntos | auto | ⏳ |
| E3-11 | A busca de arquivos devolve só os que passam no filtro, com caminho, tamanho e datas | auto | ⏳ |
| E3-12 | Escanear só lê: o módulo abre tudo só para leitura e não usa nenhuma API de remoção | auto + revisão | ⏳ |
| E3-13 | A pasta pessoal inteira é medida em ≤ 12 s | script (`walker-bench`) | ⏳ |
| E3-14 | O pico de memória da árvore fica em ≤ 150 MB para ~2,3 milhões de itens, proporcionalmente ao número de itens da sua pasta | script (`walker-bench`) | ⏳ |
| E3-15 | Liberar a árvore devolve a memória | script (`walker-bench`) | ⏳ |
| E3-16 | O total bate com o `du -skx` da mesma pasta, com a diferença explicada | script | ⏳ |
| E3-17 | Não entra em outro volume montado dentro da pasta varrida | script (`walker-bench` em `/`) | ⏳ |
| E3-18 | Build sem avisos e `scripts/test.sh` passando | script | ⏳ |
