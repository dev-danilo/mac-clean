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

---

## Etapa 4 — Interface base

O canal de exemplo fica escondido. Para abrir, rode `defaults write local.macclean ExampleChannelEnabled -bool YES` e reabra o app. Ele cria itens falsos na pasta temporária do usuário e passa pelo fluxo real: guarda, Lixeira e relatório. "Adicionar caminho…" põe na lista um caminho real, do jeito que foi digitado, para a Fase QA-A testar a guarda. Esse item passa pelo fluxo real: com Apagar de vez, um item da Lixeira é apagado de verdade.

O script `scripts/accessibility.swift` lista a árvore de acessibilidade do app aberto, filtrada por papel: `swift scripts/accessibility.swift local.macclean AXCheckBox`. O Terminal precisa de permissão em Acessibilidade.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E4-01 | Marcar uma pasta marca tudo abaixo dela, e a pasta de cima mostra o estado misto quando só parte está marcada | auto | ✅ `checksSubtree`, `mixedState`, `toggleMixed` e `defaultMarks` |
| E4-02 | Um item travado nunca fica marcado, e a pasta que o contém nunca vai inteira para a remoção | auto | ✅ `lockedItem`, `folderWithLockedItem` e `allLocked` |
| E4-03 | O total e a contagem do Selecionado batem com a lista de remoção, sem contar duas vezes o que está dentro de uma pasta marcada | auto | ✅ `selectionTotals`, `groupsAreNotTargets` e `sizes` |
| E4-04 | Tirar itens da lista (proteger, limpar) mantém a marcação do resto | auto | ✅ `removingKeepsMarks`, `removingEmptiesFolder` e `removingItemsByLocation` |
| E4-05 | Botão de segurar: soltar antes de 1,5 s não confirma e pede a dica; segurar até o fim confirma com a duração; a repetição da tecla não reinicia; Esc cancela | auto | ✅ `releasingEarly`, `holdingToTheEnd`, `releasingLate`, `keyRepeat`, `cancel`, `progress` e `singleUse` |
| E4-06 | A confirmação do botão de segurar e a do diálogo acessível são aceitas pela exclusão permanente | auto | ✅ `tokenFromHold`, `permanentFromDialog` e `permanentWithShortHold` |
| E4-07 | Fluxo de limpeza: confirmar, progresso item a item, relatório final com os recusados e o motivo, e o espaço no registro | auto | ✅ `trashFlow`, `noChannel`, `milestones` e, no `TrashService`, o progresso item a item |
| E4-08 | Parar no meio deixa o resto no lugar e conta como cancelado | auto | ✅ `stopping` |
| E4-09 | Exclusão permanente sem confirmação válida falha sem apagar nada | auto | ✅ `permanentWithoutConfirmation` e `startsOnce` |
| E4-10 | Troca de idioma: um `Text` com o locale do ambiente em pt-BR desenha o mesmo que `String(localized:locale:)` em pt-BR, e em inglês desenha outra coisa | auto | ✅ `foundationLookup`, `resourceText`, `keyText` e `controls`: `Text`, `Label` e `Button` seguem o locale do ambiente; `en_BR` cai no inglês |
| E4-11 | Toda frase do `Localizable.xcstrings` tem tradução em pt-BR | auto | ✅ `everyPhraseIsTranslated` e `noStalePhrases`; as frases do build batem com o catálogo, sem sobra |
| E4-12 | Canal de exemplo: marcar, confirmar (resumo, destino, exceções), progresso e "Limpeza concluída"; os itens estão na Lixeira | manual | ✅ no Debug e no Release, por acessibilidade: 4 itens e 5,6 MB marcados por padrão; a folha mostra "Move 5 items to the Trash?" com itens, tamanho e destino; o relatório mostra 11,1 MB e 6 itens; na pasta ficam só o travado e os desmarcados. Com 6 itens, a tela de progresso passa rápido demais para ler; o progresso item a item está coberto em E4-07. Ver nota 1 |
| E4-13 | A folha de confirmação fecha com Esc e clicando fora | manual | ✅ Esc fecha; um clique na barra lateral fecha a folha e não muda a seleção. Com o diálogo acessível aberto, um clique na folha atrás dele não fecha o fluxo |
| E4-14 | Botão de segurar com o mouse, o Espaço e o Return; clique curto mostra a dica; Esc cancela | manual | ✅ com eventos de mouse e teclado sintéticos: clique de 0,3 s mostra a dica; 2 s com o mouse e com o Return (com repetição da tecla) confirmam; Esc com o Espaço segurado cancela o gesto e deixa a folha aberta. A ação de acessibilidade abre o diálogo comum, e confirmar nele chega à guarda. No exemplo, a guarda recusa a exclusão permanente e a folha mostra "Nothing Was Deleted" |
| E4-15 | Com o VoiceOver ou o Controle Total pelo Teclado, o botão de segurar vira um diálogo comum | você | ⏳ com você: ligar o VoiceOver (⌘F5) ou o Controle Total pelo Teclado e ver o botão virar um diálogo |
| E4-16 | O VoiceOver lê cada linha da lista com nome, estado da marcação e tamanho | script (atributos de acessibilidade) + você | ✅ `scripts/accessibility.swift`: cada linha é uma caixa de marcar com "nome, tamanho", "Locked" quando travada, e o valor 0, 1 ou 2 (misto). ⏳ com você: ouvir com o VoiceOver |
| E4-17 | Trocar o idioma em Ajustes vale na hora na janela, nos Ajustes e no painel da barra de menus | manual | ✅ janela, barra lateral, inspetor, barra de ferramentas, título da janela, Ajustes e os canais no menu Visualizar trocam na hora; os menus padrão do AppKit trocam ao abrir de novo. ⏳ com você: o painel da barra de menus. Ver nota 2 |
| E4-18 | Tema Claro, Escuro e Sistema; a cor de destaque tinge os controles e o ícone do Dock | manual | ✅ as preferências mudam e voltam. ⏳ com você: ver o tema, os controles e o ícone do Dock tingidos (a captura de tela estava indisponível) |
| E4-19 | Som de clique no botão principal e som ao concluir; a chave em Ajustes › Sistema desliga os dois | manual | ✅ a chave grava `soundsEnabled`. ⏳ com você: ouvir o clique e o som ao concluir |
| E4-20 | Selo de achados na barra lateral; medidor do disco no rodapé, que abre o canal Discos | manual | ✅ selo "11,1 MB" no Exemplo; o medidor lê "Macintosh HD, 393,51 GB available of 494,38 GB" e abre Discos |
| E4-21 | Inspetor Selecionado com total, itens, barra, destino e botão principal; ⌃⌘I mostra e esconde | manual | ✅ inspetor com total, itens, barra, destino e botão; ⌃⌘I esconde e mostra |
| E4-22 | Menu da linha: Mostrar no Finder, Pré-visualizar e Proteger (P); o item protegido some e fica em `protected-items.json` | manual | ✅ P protege a linha, que some da lista e entra em `protected-items.json`; Espaço marca e desmarca. O menu apareceu com "Show in Finder" uma vez. ⏳ com você: o menu inteiro e o Quick Look, que os eventos sintéticos não abriram |
| E4-23 | ⌘R escaneia de novo | manual | ✅ ⌘R recria um arquivo apagado da pasta de exemplo |
| E4-24 | Build sem avisos, `scripts/test.sh` passando e nenhuma API de remoção fora do `CleanCore` | script | ✅ Debug e Release sem avisos; `scripts/test.sh`: 25 + 6 + 98 testes passando e nenhuma API de remoção fora do `CleanCore` |
| E4-25 | Memória e CPU com a janela aberta, parado e depois do fluxo de exemplo, dentro das metas | script | ✅ Release, abrindo no Início: 44 MB no Início, 61 MB no Exemplo e 66 MB depois do fluxo; 0% de CPU; 0 vazamentos |

Notas:

1. A QA rodou com a tela desligada: a captura falhava e as janelas não apareciam na lista do `CGWindowList`. Por isso a verificação foi feita pelos atributos de acessibilidade, com uma ferramenta que lê a árvore e manda eventos de mouse e teclado. Os itens movidos durante a QA estão na Lixeira, com nomes como `com.example.browser` e `Installer.dmg`.
2. A troca ao vivo vale para o que o SwiftUI desenha e para os canais no menu Visualizar. Os menus padrão vêm do AppKit, que lê o idioma só ao abrir. Por isso o app grava `AppleLanguages` e avisa nos Ajustes que esses menus mudam na próxima abertura. A decisão está na seção 12 da especificação.
