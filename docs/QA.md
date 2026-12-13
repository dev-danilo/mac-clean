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
| E3-01 | Numa árvore de teste com arquivos, pastas e links, a contagem de itens e os tamanhos alocados batem com o `lstat` de cada item | auto | ✅ `matchesLstat`: itens e bytes iguais à soma do `lstat`, com a pasta raiz |
| E3-02 | Um arquivo com vários hard links conta uma vez só | auto | ✅ `hardLinksCountOnce` e `hardLinksFoundOnce`, que inclui um arquivo vazio |
| E3-03 | Links simbólicos não são seguidos, nem para pastas, nem em laço | auto | ✅ `symlinksAreNotFollowed`: link para pasta e link em laço |
| E3-04 | Um pacote (`.app`) vira um item só, com o tamanho de todo o conteúdo, quando pedido | auto | ✅ na árvore (`packagesAsItems`) e na busca de arquivos (`searchTreatsPackagesAsItems`) |
| E3-05 | Uma pasta sem permissão de leitura é contada como inacessível e a varredura continua | auto | ✅ `inaccessibleFolder` e, na árvore, `inaccessible` |
| E3-06 | O cancelamento interrompe a varredura | auto | ✅ `cancellation`: cancela no primeiro aviso de progresso, com 300 pastas na fila; não sai o aviso final |
| E3-07 | O progresso sai no máximo 10 vezes por segundo, e uma última vez no fim | auto | ✅ `progressIsThrottled` e `throttle` |
| E3-08 | Nomes com acentos, emoji e espaços voltam intactos | auto | ✅ `unusualNames`, incluindo nome em forma decomposta |
| E3-09 | Uma pasta com milhares de itens, mais do que cabe num buffer, é listada inteira | auto | ✅ `largeFolder`: 3.000 itens de nome longo |
| E3-10 | Na árvore compacta, o tamanho de cada pasta é a soma dos filhos, e os filhos de uma pasta ficam juntos | auto | ✅ `foldersSumTheirChildren` confere por igualdade, pasta por pasta; `nodeChunks` e `nameChunks` atravessam a fronteira dos blocos |
| E3-11 | A busca de arquivos devolve só os que passam no filtro, com caminho, tamanho e datas | auto | ✅ `fileSearch` |
| E3-12 | Escanear só lê: o módulo abre tudo só para leitura e não usa nenhuma API de remoção | auto + revisão | ✅ `open` com `O_RDONLY`; a trava de `scripts/test.sh` acha zero chamadas de remoção fora do `CleanCore` |
| E3-13 | A pasta pessoal inteira é medida em ≤ 12 s | script (`walker-bench`) | ⏳ parcial: 96 mil itens em 0,8 s com cache quente e 6,1 s na primeira leitura. Faltam 457 pastas protegidas pela privacidade do macOS. Ver nota 1 |
| E3-14 | O pico de memória da árvore fica em ≤ 150 MB para ~2,3 milhões de itens, proporcionalmente ao número de itens da sua pasta | script (`walker-bench`) | ✅ 47 bytes por item: 222 MB de pico para 4,88 milhões de itens. Projeção: 108 MB para 2,3 milhões |
| E3-15 | Liberar a árvore devolve a memória | script (`walker-bench`) | ✅ com ressalva: a árvore volta inteira ao sistema (37 → 16 MB). Ver nota 2 |
| E3-16 | O total bate com o `du -skx` da mesma pasta, com a diferença explicada | script | ✅ igual ao `du -skx` em `/System/Library` e em `/Applications`. A pasta pessoal dá 4 KiB a menos. Ver nota 3 |
| E3-17 | Não entra em outro volume montado dentro da pasta varrida | script (`walker-bench` em `/`) | ✅ `walker-bench measure /` pula 12 volumes montados, `/System/Volumes/Data` incluído. Ver nota 4 |
| E3-18 | Build sem avisos e `scripts/test.sh` passando | script | ✅ `scripts/build.sh` sem avisos; `scripts/test.sh` com 93 testes passando |
| E3-19 | A busca de arquivos pode pular itens ocultos, pastas por nome (`node_modules`) e pastas por caminho | auto | ✅ `searchScope` |

Notas da Etapa 3 (2026-12-13, Mac M4 Pro, build Release do `walker-bench`):

1. **Tempo.** Volume de dados inteiro: 536 mil itens em 1,9 s, cerca de 280 mil itens por segundo com cache quente. Nesse ritmo, 2,3 milhões de itens levam de 8 a 9 s. Imagens de disco, como os runtimes do Simulador, rendem cerca de 143 mil itens por segundo. Falta medir com cache frio e com Acesso Total ao Disco: rodar `sudo purge` e depois `walker-bench measure ~`, já com o acesso concedido ao app. Esse passo é seu e entra na Fase QA-A.
2. **Memória depois de liberar.** O que continua alocado de fato são 303 KB. O resto, de 12 a 19 MB, é memória já liberada que o malloc guarda para reaproveitar: o `vmmap` mostra 98% de fragmentação. Em 4 varreduras seguidas, a sobra converge: 15,9, 19,0, 20,3 e 21,0 MB. `malloc_zone_pressure_relief` não reduz. Reservar a capacidade das listagens piorou, e a mudança foi desfeita.
3. **Diferença na pasta pessoal.** O `du -x` conta os 4 KiB da raiz do volume `devicefs` montado em `~/Library/Developer/CoreDevice/DeviceFS`. O motor não entra em outro volume e conta a pasta coberta, que tem 0 bloco.
4. **`du -skx /` dá 119,9 GB e o motor dá 66,5 GB.** No macOS 27, `/` e `/System/Volumes/Data` têm o mesmo `st_dev`. Por isso o `du -x` entra no volume de dados também por `/System/Volumes/Data` e o conta duas vezes: uma pelos firmlinks e outra pelo ponto de montagem. O motor reconhece o ponto de montagem pelo `DIR_MNTSTATUS_MNTPOINT` e conta o volume de dados uma vez só.
