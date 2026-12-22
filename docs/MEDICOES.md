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
| 2026-12-14 | QA-A · janela aberta, canal Início, parado | 56 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-14 | QA-A · só na barra de menus, janela fechada, parado | 60 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-14 | QA-A · só na barra de menus, janela fechada, depois de limpar no Exemplo | 77 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-14 | Etapa 5 · janela aberta, canal Início, parado | 51 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-14 | Etapa 5 · janela aberta, canal Lixo do Sistema com a lista real (7 categorias, ~120 itens), parado | 73 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-15 | Etapa 7 · Release, canal Início, primeira abertura do build, varredura pronta | 86 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-15 | Etapa 7 · Release, canal Início, segunda varredura, monitor ligado, parado | 74 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | QA-B · Início, primeira abertura do build | 94 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | QA-B · Desinstalador | 97 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | QA-B · Restos | 93 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | QA-B · Grandes e Antigos | 92 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | QA-B · Lixeira | 92 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | QA-B · Início, segunda abertura | 79 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | QA-B · Space Lens, 1ª rodada | 101 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | QA-B · 75 s depois de sair do Space Lens, 1ª | 96 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | QA-B · Space Lens, 2ª rodada | 108 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | QA-B · 75 s depois de sair do Space Lens, 2ª | 98 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | Etapa 10 · Discos com um disco de teste | 72 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | Etapa 11 · Duplicados, pastas reais sem duplicados | 74 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | Etapa 12 · Itens de Início com dois agentes de teste | 75 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | Etapa 13 · Revisão do Mac, aba Privacidade | 65 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-16 | Etapa 14 · Atualizador com a lista real (pico de 184 MB) | 120 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-17 | Etapa 15 · só na barra de menus, janela fechada | 62 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-17 | Etapa 15 · painel aberto | 66 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-17 | QA-D · janela aberta depois de passar por todos os canais | 103 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-17 | QA-D · só na barra de menus por 1 hora (média de CPU do período, pico de 65 MB) | 60 MB | 0.64% | 0 leaks for 0 total leaked bytes. |
| 2026-12-17 | QA-D · painel aberto, média de CPU em 60 s | 59 MB | 1.7% | não medido |
| 2026-12-21 | QA-E · Release, só na barra de menus, janela fechada logo após a abertura | 53 MB | 0.0% | 0 leaks for 0 total leaked bytes. |
| 2026-12-21 | QA-E · Release, janela aberta no Início, parado | 57 MB | 0.0% | 0 leaks for 0 total leaked bytes. |

Notas:

- Etapa 2: o código novo ainda não roda no app. A diferença para a Etapa 1 vem do buffer de desenho da janela, cerca de 10 MB na categoria Malloc Large do `footprint` (1960 × 1280 pixels × 4 bytes).
- Etapa 4: medido depois das correções da revisão, abrindo o app no Início. O canal Exemplo soma 17 MB, com a lista, o inspetor e os ícones de arquivo. Depois do fluxo de limpeza ficam 5 MB a mais. Abrir o app direto no Exemplo e voltar ao Início dá 57 MB, porque a memória do canal não volta toda ao sistema. Tudo abaixo da meta de 80 MB com a janela aberta. Falta medir uma lista grande, o que fica para a Etapa 5, com o primeiro canal real.
- Fase QA-A, janela aberta: 56 MB contra os 44 MB da Etapa 4, ainda dentro da meta de 80 MB. A diferença não foi isolada; o `heap` mostra cerca de 1,5 MB de objetos do CoreSVG, que podem vir do ícone novo do app. Fica para a medição da Etapa 5.
- Fase QA-A, só na barra de menus: 60 MB parado e 77 MB depois de usar o Exemplo, contra a meta de 30 MB. Fechar a janela não devolve a memória dela: as views do SwiftUI e o buffer de desenho (cerca de 10 MB em Malloc Large) continuam vivos. Três apps mínimos mostram que o piso vem da cena `Window` do SwiftUI, e não do código do app:

  | App mínimo | Janela aberta | Janela fechada |
  |---|---|---|
  | `Window` + `MenuBarExtra` do SwiftUI | 41 MB | 41 MB |
  | Só `MenuBarExtra`, sem janela | — | 19 MB |
  | `MenuBarExtra` + janela do AppKit (`NSWindow` com `NSHostingController`), solta ao fechar | 32 MB | 31 MB |

  Com a cena `Window`, a meta de 30 MB não é atingível. É um risco para a Etapa 15, que monta o agente da barra de menus: ou a janela principal passa a ser do AppKit e é solta ao fechar, ou a meta muda. A decisão está na seção 12 da especificação.
- Etapa 6 (Release, 2026-12-15): Início 75 a 78 MB, Desinstalador 75 MB, Restos 82 MB. A suspeita de que o `AppIcon.icon` custava 30 MB não se confirmou: medido em 2026-12-15, o Início dá 72 MB com o `.icon`, com um ícone pré-renderizado no catálogo e sem ícone nenhum. A diferença antiga vinha da primeira abertura de cada build, que sobe uns 10 MB.
- Etapa 5: a primeira medição deu 72 MB no Início e 87 MB no Lixo do Sistema. Um build do `5dc14d3` com o mesmo ícone deu 50 MB no Início, nas mesmas condições. A diferença vinha da consulta ao LaunchServices pelo Xcode na abertura do app, que passou a rodar só na varredura e na limpeza (50 a 51 MB). No canal, a lista era refeita a cada categoria que chegava; com as atualizações agrupadas a cada 150 ms, ficou em 72 a 74 MB em 4 aberturas. O heap vivo fica em 35 MB; o resto é memória já liberada que o malloc guarda. A primeira abertura de cada build novo dá 87 MB, junto com a varredura lenta da nota 4 da Etapa 5 em `docs/QA.md`. O `walker-bench junk ~` faz a mesma varredura com 16 MB de pico.
- Fase QA-A, pico da varredura da pasta pessoal: pendente com você, junto com E3-13. Sem Acesso Total ao Disco, a varredura parou num pedido de permissão do macOS enquanto a tela estava bloqueada.
- Etapa 17 (Release, 2026-12-17), só na barra de menus, 0,0% de CPU e 0 vazamentos: base 74 MB (main 75 MB); depois dos Ajustes 85 a 89 MB (main 88 MB); depois dos Ajustes e das Boas-vindas 91 MB. A mesma main mediu 62 MB mais cedo no dia, então o `footprint` varia entre rodadas: o ajuste de memória precisa de várias rodadas ou dos bytes vivos do `heap`. A cena `Settings` do SwiftUI segura cerca de 14 MB depois de fechada, anterior à etapa.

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
- Etapa 7: o Início soma a lista do canal 01 e os restos do 05, e o monitor roda a cada 2 s só com o canal aberto, sem custo de CPU medível (0,0%). 74 MB com a janela aberta, dentro dos 80 MB; a primeira abertura de um build novo passa disso (86 MB) pelo mesmo motivo da Etapa 5. O ícone (`AppIcon.icon`, cerca de 30 MB) continua sendo o maior peso.
- Etapa 8 (Release, 2026-12-15): 94 MB com a Lixeira aberta (sem Acesso Total ao Disco) logo após a primeira abertura do build novo, três varreduras (Início, Grandes e Antigos 11,2 s com 1 resultado ≥ 100 MB), 0,0% de CPU. Acima dos 80 MB pelo mesmo motivo da primeira abertura de cada build novo (Etapas 5 e 7). Segunda abertura: pendente.
- Etapa 8, segunda medição (Release assinado com certificado local): 86 MB com a Lixeira aberta e 44 itens, 0,0% de CPU, 0 vazamentos. Ainda acima dos 80 MB; o `AppIcon.icon` (cerca de 30 MB) segue como principal peso.

- Retenção por canal (2026-12-15, Release, Início 72 MB antes de visitar canais): visitar Grandes e Desinstalador subia o app a 91 e 92 MB e a memória não voltava. Agora Grandes, Lixeira e Desinstalador soltam os resultados ao sair do canal (`release()`, chamado pelo `RootView`) e as varreduras chamam `malloc_zone_pressure_relief` ao terminar (`MemoryRelief`). Resultado: Grandes 86 MB, Desinstalador 77 MB, e de volta ao Início 76 MB depois de Grandes e Desinstalador. Lixo do Sistema e Restos não soltam, porque o Início usa os resultados deles: Restos 87 MB e Início 86 MB depois de passar por eles. O restante é o grafo de views do SwiftUI (o heap vivo fica em cerca de 43 MB), e só cai com a janela em AppKit (decisão da Etapa 15).

- Etapa 9 (Release, 2026-12-16): Início 70 MB antes de abrir o Space Lens; no canal, 97 a 104 MB com 210 mil itens (pico de 234 MB no processo); 98 MB 90 s depois de sair. CPU parada 0,0%, 0 vazamentos. A árvore é liberada; o que sobra é memória que o malloc guarda (heap vivo de 42 MB). Primeira varredura da pasta pessoal no app: 13,7 s; a segunda, 0,6 s. `walker-bench tree` com `--partial`: `/System/Volumes/Data` (571 mil itens) em 2,0 s e 39,6 MB; `/` em todos os volumes (4,95 milhões) em 29,8 s e 224,6 MB, ou cerca de 47 bytes por item, o mesmo de antes.
- Fase QA-E (2026-12-21): metas fechadas contra o Release. Só na barra de menus 53 MB, contra < 30 MB: não cumprida. Janela aberta no Início 57 MB, contra < 80 MB: cumprida; depois de passar por todos os canais continua 103 MB (QA-D): não cumprida. CPU 0,0% e 0 vazamentos nos dois estados. Instruments (Allocations, Leaks, Time Profiler) no Space Lens, em Cópias e na barra de menus fica com você. Varredura de ~7 s na pasta pessoal e Space Lens de ~12 s: não remedidos nesta rodada (medidas anteriores em `docs/QA.md`).
- Etapa 19 (Release, 2026-12-22): a etapa só acrescenta nomes de pastas à lista. `walker-bench junk ~` terminou em 145 ms, com `aiTools` em 52 ms e pico de 17,1 MB. Footprint, CPU parada e vazamentos do app não foram remedidos.
