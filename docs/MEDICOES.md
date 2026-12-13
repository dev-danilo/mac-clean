# Medições

Medido com `scripts/measure.sh` sobre o build Release.

- **Memória:** `footprint`, a memória física do processo.
- **CPU:** a média de 10 amostras de 1 s do `top`.
- **Vazamentos:** o `leaks`.

Metas da especificação (seção 2.1):

- < 30 MB e < 1% de CPU só na barra de menus;
- < 80 MB com a janela aberta e sem varredura.

| Data | Estado | Memória | CPU | Vazamentos |
|---|---|---|---|---|
| 2026-12-12 | Etapa 1 · janela aberta, canal Início, parado | 43 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-13 | Etapa 2 · janela aberta, canal Início, parado | 50 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-13 | Etapa 4 · janela aberta, canal Início, parado | 44 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-13 | Etapa 4 · janela aberta, canal Exemplo com 10 itens e o inspetor, parado | 61 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-13 | Etapa 4 · depois de um fluxo completo de limpeza no Exemplo | 66 MB | 0.0% | 0 leaks for 0 total leaked bytes. |

Notas:

- Etapa 2: o código novo ainda não roda no app. A diferença para a Etapa 1 vem do buffer de desenho da janela, cerca de 10 MB na categoria Malloc Large do `footprint` (1960 × 1280 pixels × 4 bytes).
- Etapa 4: medido depois das correções da revisão, abrindo o app no Início. O canal Exemplo soma 17 MB, com a lista, o inspetor e os ícones de arquivo. Depois do fluxo de limpeza ficam 5 MB a mais. Abrir o app direto no Exemplo e voltar ao Início dá 57 MB, porque a memória do canal não volta toda ao sistema. Tudo abaixo da meta de 80 MB com a janela aberta. Falta medir uma lista grande, o que fica para a Etapa 5, com o primeiro canal real.
- Ainda falta a medição só na barra de menus, com a janela fechada.

## Motor de varredura (`walker-bench`)

Build Release, 2026-12-13, Mac M4 Pro com 14 núcleos, sem Acesso Total ao Disco para o Terminal. Os números são da segunda leitura, com cache quente, exceto onde a tabela indica.

| Pasta | Itens | Tempo | Árvore na memória | Depois de liberar | Referência |
|---|---|---|---|---|---|
| `~` | 96 mil | 0,8 s (6,1 s na primeira leitura) | 11 MB | — | `du -skx`: 4 KiB a mais, de um volume montado |
| `/System/Library` | 462.562 | 1,4 a 2,0 s | 23,9 MB | 6,9 MB | `du -skx`: 4,4 s, mesmo total |
| `/System/Volumes/Data` | 536 mil | 1,9 s | 37,3 MB | 15,3 MB | — |
| Runtime do Simulador (imagem de disco) | 813 mil | 5,7 s | — | — | — |
| `/`, todos os volumes (carga) | 4,88 milhões | 28,6 s | 222,3 MB de pico | 25,0 MB | — |

Memória por item: cerca de 47 bytes, o que projeta 108 MB para 2,3 milhões de itens. A meta é ≤ 150 MB.

Threads, medindo `/System/Volumes/Data`:

| Threads | 1 | 2 | 4 | 6 | 8 | 14 | 20 |
|---|---|---|---|---|---|---|---|
| Tempo | 4,7 s | 2,6 s | 1,9 s | 1,9 s | 1,9 s | 2,2 s | 2,2 s |
| CPU de sistema | — | — | 4,6 s | 6,4 s | 8,4 s | — | — |

O gargalo é o kernel: o `sample` mostra os threads parados em `getattrlistbulk` e `open`. Por isso o padrão é `min(núcleos, 6)`. Com 6 threads, o tempo é o mesmo de 8, com 25% menos CPU.
