# QA

Roteiros de validação de cada etapa e de cada fase de QA dos marcos, como manda o ciclo de `docs/PLANO-DE-IMPLEMENTACAO.md`.

Como cada caso é verificado:

- **auto:** teste automático em `scripts/test.sh`;
- **script:** comando ou ferramenta rodada sobre o build Release, com a saída anotada;
- **manual:** passo feito à mão na interface;
- **você:** passo que só você consegue fazer (interface, senha, permissões).

Resultado: ✅ passou · ❌ falhou · ⏳ pendente.

---

## Etapa 1 — Esqueleto do projeto

Roteiro escrito e rodado na Fase QA-A, porque a etapa veio antes do ciclo.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E1-01 | `scripts/build.sh` compila Debug e Release sem avisos | script | ✅ sem avisos, com Swift 6 e avisos tratados como erro |
| E1-02 | Alvo macOS 27, Swift 6, sem sandbox, runtime endurecido desligado, assinatura ad hoc, e `Config/Local.xcconfig` fora do git | script | ✅ `xcodebuild -showBuildSettings`: `MACOSX_DEPLOYMENT_TARGET = 27.0`, `SWIFT_VERSION = 6.0`, `ENABLE_APP_SANDBOX = NO`, `ENABLE_HARDENED_RUNTIME = NO`; `codesign`: `Signature=adhoc`; `Config/Local.xcconfig` está no `.gitignore` |
| E1-03 | ⌘0 a ⌘9, ⌥⌘0 e ⌥⌘1 trocam de canal | manual | ✅ por eventos de teclado: cada atalho abre o canal certo, e o título da janela acompanha |
| E1-04 | ⌃⌘S mostra e esconde a barra lateral | manual | ✅ |
| E1-05 | Fechar a janela deixa o app só na barra de menus | manual | ✅ sem janelas e com a política de ativação `.accessory` |
| E1-06 | Voltar pela barra de menus abre a janela de novo | manual + você | ✅ abrir o app de novo pelo Finder ou pelo Dock reabre a janela. ⏳ com você: "Open MacClean" no painel da barra de menus, que só abre com o app ativo |
| E1-07 | Abrir o app depois de sair com a janela fechada mostra a janela | você | ⏳ com você. Na QA o app abriu sem janela e com o ícone no Dock, mas a primeira abertura estava travada por outro motivo (ver QA-A-09) e depois a tela estava bloqueada. Ver nota 1 da Fase QA-A |
| E1-08 | A linha de base de memória está em `docs/MEDICOES.md` | script | ✅ |

## Etapa 2 — Núcleo de segurança

Roteiro escrito e rodado na Fase QA-A, porque a etapa veio antes do ciclo.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E2-01 | Cada caminho protegido da seção 3.2 da especificação é recusado, com o motivo certo | auto | ✅ `PathGuardTests` |
| E2-02 | Links simbólicos que escapam para uma pasta protegida, `..`, maiúsculas, Unicode que o APFS iguala (ſ, K de Kelvin, formas decompostas), marca combinante logo depois da `/` e firmlinks não passam | auto + script | ✅ `PathGuardTests` (`foldsLikeAPFS`, `storedName`, `combiningMarkAfterSlash` e os casos de link) e a sonda de caminhos montados à mão (QA-A-03) |
| E2-03 | A raiz de um disco, outros usuários, volumes do Time Machine, somente leitura, de rede e os que o Finder esconde são recusados | auto | ✅ inclusive o volume Recovery (`refusesHiddenVolumes`) |
| E2-04 | Uma pasta que contém um item protegido não vai inteira: biblioteca de Fotos, app da Apple, o próprio app em qualquer cópia, item protegido pelo usuário; uma pasta com conteúdo que não pode ser lido também não | auto | ✅ `folderWithPhotoLibrary`, `folderWithProtectedApps`, `refusesUnreadableContents` e `policyRefusesProtectedItems` |
| E2-05 | Itens protegidos com P persistem, e um link para um item protegido também é recusado | auto | ✅ `ProtectedItemsStoreTests`, com `policyRefusesLinkToProtectedItem` e `matchesFoldedNames` |
| E2-06 | `TrashService` sobre uma pasta temporária, com relatório item a item | auto | ✅ `TrashServiceTests` |
| E2-07 | Exclusão permanente: sem confirmação falha; só o conteúdo direto da Lixeira e o lixo próprio de um disco externo (`.Trashes`, `.DS_Store`, `._*`); cada item é conferido de novo logo antes de apagar | auto | ✅ `PermanentDeleteServiceTests`; uma pasta `._x`, um `.Trashes` fora da raiz e um arquivo qualquer do disco externo são recusados; um item trocado por link no meio da lista é recusado (`checksAgainBeforeDeleting`) |
| E2-08 | O token de confirmação só sai do botão de segurar ou do diálogo acessível | auto | ✅ o gesto é um tipo opaco, e só o `HoldToConfirm` o cria (`HoldToConfirmTests`) |
| E2-09 | `PrivilegedRunner`: um pedido de senha por rodada, só comandos de um enum fechado, caminhos entre aspas simples, e a pasta de origem e a Lixeira fixadas | auto | ✅ `PrivilegedRunnerTests` (`pinsFolder`, `pinsTrash`); `swappedParentIsRefused` e `swappedTrashIsRefused` rodam o shell gerado de verdade e conferem que uma pasta ou a Lixeira trocada por link no meio não desvia o item |
| E2-10 | `FinderTrash` nunca recebe um link, e a mensagem de erro do Finder volta numa linha só | auto | ✅ `refusesLinks` e `flattensMessages`, este com o `osascript` de verdade |
| E2-11 | O `osascript` roda fora da thread principal e para quando a tarefa é cancelada | auto | ✅ `cancellingStops` |
| E2-12 | Nenhuma API de remoção é pública fora do `CleanCore`, e o `scripts/test.sh` falha se uma aparecer fora dele | script | ✅ os removedores e o executor de AppleScript ficaram internos; o padrão do `scripts/test.sh` ganhou `unlinkat(`, `removefileat(` e `.recycle(` |
| E2-13 | O registro de espaço soma por canal e avisa os marcos | auto | ✅ `SpaceLedgerTests` |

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

## Fase QA-A — Validação da fundação

Rodada em 2026-12-14 sobre o build Release.

| # | Caso | Como | Resultado |
|---|---|---|---|
| QA-A-01 | Regressão automática das Etapas 1 a 4 | auto | ✅ `scripts/test.sh`: 6 + 25 + 122 testes passando e nenhuma API de remoção fora do `CleanCore` |
| QA-A-02 | Build Debug e Release sem avisos | script | ✅ |
| QA-A-03 | A guarda, com cerca de 180 caminhos montados à mão: links, laços de links, `..`, maiúsculas, Unicode, firmlinks, volumes, caminhos relativos, pastas de serviços da Apple | script | ✅ depois das correções. A primeira rodada achou caminhos que passavam (ver Fase QA-A em `docs/REVISOES.md`); todos agora são recusados, e só passam os itens de teste e as pastas comuns. Depois da revisão de segurança, `~/Library/Application Support/com.apple.sharedfilelist` e `/Library/Application Support/com.apple.TCC` também são recusados, porque o conteúdo não pode ser lido inteiro. Ver nota 2 |
| QA-A-04 | A guarda pelo canal de exemplo: "Adicionar caminho…" com links para o Keychains, firmlink, `..`, maiúsculas, Unicode, o volume Recovery, `/` e `DeviceFS`, mais um arquivo de teste, para a Lixeira | manual | ✅ o relatório mostra "9 items were not removed", cada um com o motivo (Keychains ou System folder); o arquivo de teste foi para a Lixeira; o Keychains e os links ficaram intactos |
| QA-A-05 | Os mesmos 9 caminhos com Apagar de vez, confirmando pela ação de acessibilidade e pelo Return segurado | manual | ✅ a ação de acessibilidade abre o diálogo e só ele confirma; nas duas vezes, "Zero kB deleted, 0 items" e os 9 recusados |
| QA-A-06 | Botão de segurar pelo teclado | manual | ✅ Espaço por 0,5 s mostra a dica e não confirma; Esc com o Espaço segurado cancela e deixa a folha aberta; Return por 2,2 s confirma |
| QA-A-07 | Botão de segurar com o mouse e com o VoiceOver | você | ⏳ com você (o mouse ficou parado porque você usava o Mac; E4-14 já passou com eventos sintéticos) |
| QA-A-08 | ⌃⌘S e ⌃⌘I mostram e escondem a barra lateral e o inspetor | manual | ✅ |
| QA-A-09 | O app abre sem travar e sem pedir permissões de privacidade | manual | ✅ depois da correção. A primeira abertura travou: a guarda abria cada pasta protegida ao montar as regras, e o macOS pediu acesso às Fotos. Ver nota 3 |
| QA-A-10 | Memória só na barra de menus, com a janela fechada | script | ❌ 60 MB parado e 77 MB depois de usar o Exemplo, contra a meta de 30 MB. Vai para a Etapa 15 como risco, com a decisão na seção 12 da especificação. Ver `docs/MEDICOES.md` |
| QA-A-11 | Memória com a janela aberta | script | ✅ 56 MB no Início, dentro da meta de 80 MB |
| QA-A-12 | Pico da varredura da pasta pessoal | você | ⏳ com você, junto com E3-13. Na QA, a varredura ficou parada num pedido de permissão do macOS, porque a tela estava bloqueada. Com Acesso Total ao Disco o pedido não aparece: rode `walker-bench measure ~` e anote o pico |
| QA-A-13 | Tempo da pasta pessoal com cache frio e Acesso Total ao Disco (E3-13) | você | ⏳ com você: `sudo purge` e depois `walker-bench measure ~` |

Notas:

1. Abrir o app depois de sair com a janela fechada pode não mostrar janela, porque o macOS restaura o estado "fechada". Se você confirmar, a correção é `.defaultLaunchBehavior(.presented)` na cena `Window`. Ela não pôde ser conferida com a tela bloqueada e ficou de fora.
2. A sonda é um executável de linha de comando que usa a mesma `PathGuard` do app e só lê: recebe caminhos e responde "liberado" ou "recusado" com o motivo.
3. Se você vir o aviso "Allow “MacClean” to access your photo library?", responda **Don’t Allow**. Ele veio da versão com o erro, e o app não precisa desse acesso. Os itens movidos na QA estão na Lixeira, com nomes como `com.example.browser`, `Installer.dmg` e `file.txt`.

---

## Etapa 5 — Canal 01 · Lixo do Sistema

Roteiro escrito em 2026-12-14, antes do código, e rodado na mesma data sobre o build Release. Decisões do usuário na mesma data: os itens marcados por padrão seguem a proposta da seção 5; o worktree está "no branch padrão" quando todo commit dele já está no branch padrão (`git merge-base --is-ancestor`); sem Acesso Total ao Disco, a varredura abre os contêineres e o macOS pede a permissão.

O `walker-bench junk ~` roda a mesma varredura do app pela linha de comando e mostra quando cada categoria termina.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E5-01 | Caches de apps: cada pasta de `~/Library/Caches` vira um item marcado, com o tamanho; os protegidos pela guarda e pelo usuário não aparecem | auto | ✅ `appCaches` |
| E5-02 | O cache de um app aberto, ou do fabricante dele, aparece desmarcado, com o motivo | auto + manual | ✅ `openAppCache`. Nos dados reais, `BraveSoftware` (2,2 GB) vinha marcado com o Brave aberto; a regra passou a casar também o fabricante do bundle ID (ver nota 1) |
| E5-03 | Logs, Xcode (`DerivedData`, `DeviceSupport`, `CoreSimulator/Caches`) e Dev (npm, pnpm, bun, Gradle, Cargo) aparecem marcados; com o Xcode aberto, o `DerivedData` vem desmarcado | auto | ✅ `developerFolders` |
| E5-04 | `~/.cache` vem desmarcado e sem a pasta do Hugging Face | auto | ✅ `userCache` |
| E5-05 | Ferramentas de IA: `Cache` e `Code Cache` do Claude, `CachedData` do Cursor, `CachedData`, `CachedExtensionVSIXs` e `Cache` do VS Code, marcados; com o app dono aberto, desmarcados | auto + manual | ✅ `aiCaches`; nos dados reais, os caches do VS Code vêm desmarcados com o "Code" aberto |
| E5-06 | Versões antigas de CLIs de IA: as versões guardadas aparecem marcadas, menos a atual (destino do link do executável); uma versão em execução vem desmarcada | auto + manual | ✅ `oldVersions`. Nos dados reais, o Claude Code se atualizou para 2.1.347 durante a QA: a 2.1.347 sumiu da lista, e a 2.1.346, ainda em uso por uma sessão aberta, veio desmarcada como "Running now" |
| E5-07 | Downloads incompletos só no primeiro nível de `~/Downloads`; um arquivo mexido há menos de 10 minutos vem desmarcado | auto | ✅ `incompleteDownloads` |
| E5-08 | Anexos do Mail e backups de dispositivos desmarcados; o backup mostra o nome do aparelho; `.ipsw` em `~/Library/iTunes/*Software Updates` marcado | auto | ✅ `deviceFiles` |
| E5-09 | Instaladores: `Slack-4.36.1.dmg` casa com `Slack.app` e vem desmarcado; `Slack notes.zip` e o instalador de um app que não está instalado não aparecem | auto | ✅ `installers` |
| E5-10 | Artefatos de build: `node_modules` de um projeto parado há mais de 30 dias aparece desmarcado; o de um projeto ativo não aparece; uma pasta `build` sem arquivo de projeto não aparece | auto | ✅ `buildArtifacts` |
| E5-11 | Worktrees: um worktree limpo, destravado, com HEAD no branch padrão, sem processo e parado há mais de 24 h é oferecido desmarcado | auto (repositórios git temporários) | ✅ `eligibleWorktree` |
| E5-12 | Worktrees retidos mostram o motivo: mudanças não commitadas, fora do branch padrão, travado, em uso, usado recentemente, tem submódulos, não deu para verificar | auto (um repositório por motivo) | ✅ `retained`, com 7 casos; "em uso" com um processo de verdade cuja pasta de trabalho está dentro do worktree |
| E5-13 | Remover um worktree usa `git worktree remove` sem `--force`, não passa pela Lixeira e mantém o branch; o git recusa um worktree que ficou sujo depois da varredura | auto | ✅ `removesCleanWorktree` e `refusesDirtyWorktree`. Também: um repositório cuja config roda comandos fica de fora e o comando nunca roda (`riskyConfiguration`, na varredura e na remoção); um worktree trocado por link ou ligado a outro repositório fica onde está (`changedLink`) |
| E5-14 | Sem as Command Line Tools, nenhum worktree é oferecido, o app avisa e não roda o `git` (o atalho `/usr/bin/git` pediria a instalação) | auto | ✅ `missingTools`; o `git` só é usado se for assinado pela Apple |
| E5-15 | Simuladores indisponíveis: um item por simulador, com nome e sistema; limpar roda o `simctl delete` só para os que continuam indisponíveis, cada pasta pela guarda; sem o `simctl`, a categoria não aparece | auto (lista falsa) | ✅ `unavailableSimulators`, `simulatorsAreChecked` e `simulatorsWithoutXcode`. Ver nota 2 |
| E5-16 | Itens que não podem ser lidos inteiros não aparecem, porque a guarda recusaria a remoção | auto | ✅ `unreadableItems` |
| E5-17 | A varredura só lê: nenhum arquivo muda durante a varredura de uma árvore falsa, e o módulo `Scanners` não usa API de remoção | auto + script | ✅ `scanningOnlyReads`; o `Scanners` não depende mais do `CleanCore`, e a trava do `scripts/test.sh` passou a pegar `worktree remove`, `simctl delete` e `Process(` fora do `CleanCore` e do executor de ferramentas |
| E5-18 | Limpar: o plano manda os itens comuns para a Lixeira, os worktrees para o `git` e os simuladores para o `simctl`; a confirmação avisa as exceções e, quando algo sai de vez, pede o botão de segurar; o relatório traz um resultado por item; o espaço entra no registro do canal 01 | auto + manual | ✅ `mixedRoutes`, `holdIsRequired` e `prerequisite`. Na interface, 2 caches de teste foram para a Lixeira e o registro ficou com 6.291.456 bytes no canal 1 |
| E5-19 | A tela final separa "nada removido" e "parcial" do sucesso, e só o sucesso toca o som (achado S6 da QA-A) | manual | ✅ "Cleanup Complete" com 2 caches de teste; "Nothing Was Removed" com um cache apagado por fora depois da varredura. ⏳ com você: ouvir que só o primeiro toca o som |
| E5-20 | A interface mostra cada categoria assim que ela termina, com "Varrendo…" nas que faltam; marcar durante a varredura não se perde quando outra categoria chega | auto + manual | ✅ `entriesKeepMarks`. A varredura real termina em 0,1 a 0,3 s, rápido demais para marcar no meio; as categorias chegam em lotes de 150 ms (ver nota 3) |
| E5-21 | A varredura completa do canal 01 roda em ≤ 5 s na sua pasta pessoal | script | ✅ 0,1 a 0,3 s no app e 168 ms no `walker-bench junk ~`. A primeira varredura depois de cada build novo levou 4,8 e 5,3 s (ver nota 4). ⏳ com você: cache frio (`sudo purge`) |
| E5-22 | Janela estreita: o inspetor recolhe sozinho (achado S1 da QA-A) | manual | ✅ abaixo de 900 pt o inspetor some, e volta ao alargar; ⌃⌘I continua alternando. A primeira versão gravava "escondido" na preferência ao estreitar, e o inspetor não voltava; corrigido. A barra lateral não vira só ícones (ver nota 5) |
| E5-23 | Memória com a lista real do canal 01 aberta, dentro da meta de 80 MB com a janela aberta | script | ✅ 72 a 74 MB, depois de duas correções (ver `docs/MEDICOES.md`) |
| E5-24 | Build sem avisos, `scripts/test.sh` passando, frases novas traduzidas | script | ✅ Debug e Release sem avisos; 20 + 6 + 25 + 136 testes; `scripts/sync-strings.sh` sincroniza o catálogo com o build, sem frase faltando nem sobrando |
| E5-25 | Limpeza real só de itens de teste: caches falsos em `~/Library/Caches/local.macclean.qa.*` vão para a Lixeira | manual | ✅ `local.macclean.qa.one` e `.two` (3 MB cada) foram para a Lixeira; os outros 120 itens foram desmarcados antes. Vieram desmarcados por padrão, porque o nome começa com o bundle ID do próprio MacClean, que estava aberto |

Notas da Etapa 5:

1. O dono de uma pasta de cache é o app aberto cujo bundle ID ou nome bate com ela, ou cujo fabricante (o segundo componente do bundle ID, com 4 letras ou mais e sem ser `apple`) começa o nome dela: `com.brave.Browser` casa com `BraveSoftware`.
2. A especificação diz `xcrun simctl delete unavailable`, que apaga todos os simuladores indisponíveis na hora da limpeza, inclusive os que surgiram depois da varredura. Pela revisão de segurança, o app apaga um por um com `simctl delete <udid>`, só os que estavam na varredura e continuam indisponíveis, e cada pasta passa pela guarda. O `simctl` roda direto da pasta do Xcode, depois de conferir que é assinado pela Apple.
3. Com uma reconstrução da lista por categoria, a memória ficava em 87 MB. As categorias que chegam juntas entram na lista de uma vez, no máximo uma atualização a cada 150 ms.
4. A primeira abertura de um build novo é mais lenta: com a assinatura ad hoc, cada build é um app novo para o macOS, que reavalia as permissões no primeiro acesso a cada pasta. Na segunda abertura do mesmo build, a primeira varredura levou 0,3 s. Com o certificado Apple Development da Etapa 0, a identidade não muda entre builds.
5. O macOS não tem barra lateral só com ícones: o `NavigationSplitView` recolhe a barra lateral inteira quando falta espaço. Fica a decisão de seguir o comportamento nativo.

---

## Etapa 6 — Inventário de apps, canal 05 · Restos e canal 04 · Desinstalador

Roteiro escrito em 2026-12-14, antes do código.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E6-01 | Inventário: apps em `/Applications` e `~/Applications` (até uma subpasta), com bundle ID, versão, origem (App Store, instalador ou arrastado), equipe da assinatura e se é da Apple; apps de outros discos pelo Spotlight | auto + script | ✅ `AppInventoryTests`. ⏳ com você: apps de outros discos pelo Spotlight |
| E6-02 | Restos por bundle ID em `Application Support`, `Caches`, `Preferences` (e `ByHost`), `Containers`, `Saved Application State`, `Logs`, `HTTPStorages`, `WebKit`, `Cookies`, `LaunchAgents` e `Application Scripts` | auto | ✅ `LeftoverTests`, pasta por pasta |
| E6-03 | Restos pelo nome só nas pastas que usam nome (`Application Support`, `Caches`, `Logs`); `Foo` e `Foo Pro` não se confundem, nem pelo nome, nem pelo bundle ID (`com.foo.Foo` e `com.foo.Foo.Pro`) | auto | ✅ `Foo` e `Foo Pro` não se confundem |
| E6-04 | `Group Containers` do mesmo fabricante (`group.<id>` ou `<equipe>.…`) aparecem com o aviso de compartilhado e desmarcados | auto | ✅ grupos do mesmo fabricante vêm compartilhados e desmarcados |
| E6-05 | `LaunchDaemons` e `PrivilegedHelperTools` de `/Library` casam pelo `SMPrivilegedExecutables` do app e pelo programa dentro do `.app`, marcados como "precisa da senha" | auto | ✅ só com a equipe do app dos dois lados |
| E6-06 | Plugins e métodos de entrada com o bundle ID do app vão junto com ele | auto | ✅ `LeftoverTests` |
| E6-07 | Restos (canal 05): arquivos com bundle ID de apps que não estão instalados, agrupados por app com nome, bundle ID e tamanho; nada marcado; apps da Apple, o próprio MacClean, apps instalados e apps que o LaunchServices conhece ficam de fora | auto | ✅ nada marcado; Apple, MacClean, instalados e conhecidos ficam de fora |
| E6-08 | Restos: o cabeçalho diz "Achados pelo nome, então nada vem marcado. Revise e escolha."; Remover manda para a Lixeira | manual | ⏳ |
| E6-09 | Desinstalador (canal 04): lista os apps com o tamanho do app somado ao dos restos, do maior para o menor; apps da Apple não aparecem; ⌘R escaneia de novo | manual | ⏳ |
| E6-10 | O inspetor mostra o `.app` com a versão e "Tudo o que ele espalhou", pasta por pasta | manual | ⏳ |
| E6-11 | Desinstalar um app aberto pede para fechá-lo antes; se ele não fechar, nada é removido | manual | ⏳ |
| E6-12 | Plano: o `.app` arrastado vai para a Lixeira, o de instalador ou da App Store pelo Finder; os itens de `/Library` pedem a senha uma vez só; se o `.app` não sair, os restos ficam | auto | ✅ `DockTilesTests`: app primeiro e sozinho, depois itens do usuário, depois `/Library` com uma senha; App Store e instalador pelo Finder |
| E6-13 | O ícone do app sai do Dock depois de um backup de `com.apple.dock.plist` | auto + manual | ✅ `DockTilesTests`: backup, reinício do Dock e só os 10 últimos backups. ⏳ com você: ver o ícone sair do Dock |
| E6-14 | Apps de segurança apontam o desinstalador do fabricante em vez de remover | auto + manual | ✅ `AppInventoryTests`: segurança por fabricante ou extensão. ⏳ com você: ver o aviso na interface |
| E6-15 | Escanear só lê: inventário, restos e órfãos não mudam nada na árvore falsa | auto | ✅ `scanningOnlyReads` |
| E6-16 | Desinstalar um app de teste remove o `.app` e todos os restos esperados | manual | ⏳ |
| E6-17 | Build sem avisos, `scripts/test.sh` passando, frases novas traduzidas | script | ✅ Debug e Release sem avisos; 141 testes no `CleanCore` e `Scanners` mais os demais; catálogo sincronizado com `scripts/sync-strings.sh` |
| E6-18 | Memória com a lista de apps aberta, dentro da meta de 80 MB com a janela aberta | script | ⚠️ 75 MB no Desinstalador e 82 MB em Restos, acima dos 80 MB. O ícone não é a causa (72 MB com e sem ele). Grandes, Lixeira e Desinstalador agora soltam a memória ao sair do canal. Ver `docs/MEDICOES.md` |

---

## Etapa 7 — Canal 00 · Início e núcleo do monitor

Roteiro escrito em 2026-12-15, junto com o código.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E7-01 | CPU: o uso é a parte ocupada dos ticks entre duas leituras; sem ticks novos ou com contador reiniciado não há valor | auto | ✅ `CPUTicksTests` |
| E7-02 | Memória usada (app + fixa + comprimida) nunca passa do total; fração limitada a 0...1 | auto | ✅ `KernelReaderTests`, `MemoryUsageTests` |
| E7-03 | Um só temporizador compartilhado, ativo só enquanto alguém observa; dois observadores usam o mesmo; sem observador, nenhuma leitura | auto | ✅ `SystemMonitorTests` |
| E7-04 | O temporizador para quando o canal sai da tela | auto + manual | ✅ auto: o fluxo termina quando a tarefa da tela é cancelada e o temporizador para (`timerRunsOnlyWhileSomeoneObserves`). CPU 0,0% com o Início aberto |
| E7-05 | Início varre os canais 01 e 05 em paralelo, mostra "Varrendo…" por categoria, a hora e a duração da última varredura | manual | ✅ "Scanned at 13:36 in 0,6 s"; categorias e Restos aparecem |
| E7-06 | Número grande soma o achado do 01 e do 05; Limpar age só nos itens marcados do 01 (os restos do 05 nunca vêm marcados) e abre o canal 05 por Revisar | manual | ✅ 5,86 GB, 1,79 GB marcados em 92 itens. ⏳ com você: clicar em Revisar e em Limpar com itens de teste |
| E7-07 | Barra do Macintosh HD e seletor Antes / Depois: Depois tira do uso o que está marcado | manual | ✅ Antes mostra Usado, Lixo e Disponível. ⏳ com você: alternar para Depois. Ver nota 1 |
| E7-08 | Medidores de CPU, memória e disco | manual | ✅ CPU 10%, memória 17,39 de 25,77 GB, disco 102,92 de 494,38 GB; o rótulo repetido dos medidores foi corrigido |
| E7-09 | A varredura inteligente roda em ≤ 7 s na sua pasta pessoal | manual | ✅ 0,5 a 0,6 s. A primeira varredura do build novo levou 44,8 s, parada no pedido de permissão de Downloads (nota 2) |
| E7-10 | Build sem avisos, `scripts/test.sh` passando, frases novas traduzidas | script | ✅ Debug e Release sem avisos; 8 + 30 + 6 + 25 + 141 testes; catálogo sincronizado |
| E7-11 | Memória com o Início aberto, dentro da meta de 80 MB | script | ⚠️ 74 MB na segunda varredura; 86 MB na primeira abertura de um build novo (mesmo efeito da nota 4 da Etapa 5). Ver `docs/MEDICOES.md` |

Notas da Etapa 7:

1. A barra mostra Usado, Lixo e Disponível. A divisão Pessoal, Apps e Sistema pede medir a pasta pessoal e os apps, o que estoura os 7 s; fica para quando o Space Lens (Etapa 9) tiver a árvore do disco. Decisão sua: aceitar três faixas até lá?
2. O build novo pediu de novo a permissão da pasta Downloads (assinatura ad hoc, nota 4 da Etapa 5). Só você pode clicar em Permitir.

---

## Etapa 8 — Canal 06 · Lixeira e canal 03 · Grandes e Antigos

Roteiro escrito em 2026-12-15, antes do código.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E8-01 | Grandes: o escopo é a pasta pessoal sem `Library`, Lixeira, itens ocultos e apps (`.app`, mesmo em `~/Applications`) | auto (árvore falsa) | ✅ auto |
| E8-02 | Pacotes (`.photoslibrary`, máquinas virtuais) contam como um item só, com o tamanho somado; arquivos dentro deles não aparecem | auto | ✅ auto |
| E8-03 | Links simbólicos e pastas não aparecem; só arquivos e pacotes | auto | ✅ auto |
| E8-04 | Tipo por UTType da extensão: vídeo, áudio, imagem, arquivo compactado, imagem de disco (`.dmg`, `.iso`), documento, outros | auto | ✅ auto |
| E8-05 | Idade = data mais recente entre a última abertura e a última modificação | auto | ✅ auto |
| E8-06 | Filtros de tamanho mínimo (padrão 100 MB), tipo, idade (3 meses, 6 meses, 1 ano) e ordem (maiores, mais esquecidos, nome) rodam em memória, sem nova varredura | auto + manual | ✅ auto; manual: filtros respondem no app (pendente com você) |
| E8-07 | A varredura junta tudo a partir do menor mínimo selecionável, para o mínimo poder baixar sem varrer de novo | auto | ✅ piso de 10 MB; baixar o mínimo sem rescan sem teste dedicado |
| E8-08 | Nada vem marcado; Remover manda para a Lixeira | auto + manual | ✅ nada marcado no app; Remover → Lixeira pendente com você |
| E8-09 | Cada linha mostra nome, pasta, idade ("há 2 anos") e tamanho; Mostrar no Finder e Proteger funcionam | manual | ⏳ pendente com você (Mostrar no Finder, Proteger) |
| E8-10 | Seletor de disco: a pasta pessoal e os discos externos montados; um disco externo varre o volume todo, sem ocultos, apps nem a Lixeira do volume | auto + manual | ⏳ pendente com você (disco externo); sem teste auto |
| E8-11 | A data de "última abertura" confere com o Finder em arquivos reais (o `atime` pode ser mexido por Spotlight, backup ou Quick Look) | manual | ⚠️ 2 arquivos reais: atime = modificação, Spotlight sem data de uso; amostra pequena |
| E8-12 | Lixeira: lista os itens do primeiro nível da pasta da Lixeira, com tamanho e data em que foram para lá, do maior para o menor; mostra o total de itens e o espaço | auto (pasta falsa) | ✅ auto + app com Acesso Total: 44 itens, 96,3 MB, do maior para o menor, com data relativa |
| E8-13 | Sem Acesso Total ao Disco a Lixeira não parece vazia: aparece o aviso de permissão | auto + manual | ✅ auto + app: aviso de permissão em vez de "vazia" |
| E8-14 | Esvaziar usa `.permanent(.trashContents)`, pede o botão de segurar e apaga só o que estava na lista; item novo na Lixeira depois da varredura não é apagado | auto + manual | ⏳ esvaziar com itens de teste pendente com você; escopo revisado na `security-review` |
| E8-15 | Esvaziar não toca nada fora da Lixeira; itens protegidos pela guarda ou pelo usuário não são apagados | auto | ✅ revisado na `security-review` (guarda + `isEligible`); sem teste do modelo |
| E8-16 | Lixeira de discos externos (`/Volumes/X/.Trashes/<uid>`) fica fora desta etapa | decisão | ✅ decidido: Lixeira de discos externos fica fora desta etapa |
| E8-17 | Escanear só lê: as duas varreduras não mudam a árvore falsa | auto | ✅ auto |
| E8-18 | Memória com a lista de Grandes (centenas de itens) aberta, dentro de 80 MB | script | ⚠️ 94 MB no primeiro build novo após 3 varreduras (ver `docs/MEDICOES.md`); repetir na 2ª abertura |
| E8-19 | Build sem avisos, `scripts/test.sh` passando, frases novas traduzidas | script | ✅ Release sem avisos, 141 testes do pacote passam, frases traduzidas |

## Etapa 9 — Canal 02 · Space Lens

Roteiro escrito em 2026-12-16, antes do código.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E9-01 | Um anel por nível, arcos proporcionais ao tamanho, filhos dentro do arco do pai | auto | ✅ auto |
| E9-02 | Arcos pequenos se agrupam em "outros", e o número de arcos desenhados é limitado | auto | ✅ auto (agrupamento); o limite de filhos por nível sem teste dedicado |
| E9-03 | Acertar o arco sob o ponteiro (raio e ângulo), inclusive no centro e fora do mapa | auto | ✅ auto |
| E9-04 | Visão parcial durante a varredura, com os tamanhos já somados; a última bate com a árvore final | auto (árvore falsa) | ✅ auto: a primeira visão parcial já vem na pasta pedida e a árvore final bate |
| E9-05 | Mudar de pasta durante a varredura muda o nível da visão parcial | auto | ⚠️ sem teste que troque de pasta no meio; manual pendente com você |
| E9-06 | Começa na pasta pessoal; o seletor troca de disco ou de pasta | manual | ✅ app abre na pasta pessoal; seletor de disco e de pasta pendentes com você |
| E9-07 | Passar o mouse mostra nome e tamanho; clicar entra na pasta; a trilha volta a qualquer nível | manual | ⏳ pendente com você |
| E9-08 | Lista do nível com pasta, tamanho, % e cor, navegável pelas setas e lida pelo VoiceOver | manual | ⏳ pendente com você (setas e VoiceOver) |
| E9-09 | Mostra o total mapeado, os itens e o tempo | manual | ✅ app: total, 210 mil itens e tempo visíveis |
| E9-10 | Pastas protegidas não podem ser marcadas | auto + manual | ✅ cadeados no app (Library, Pictures, Downloads, www do próprio app; `.local` livre); guarda testada no pacote. Pasta que só contém item protegido pode ser marcada e é recusada no Remover |
| E9-11 | Marcar uma pasta e um item dentro dela conta o espaço uma vez só | auto | ✅ auto |
| E9-12 | Remover manda para a Lixeira pela guarda; os tamanhos da árvore descontam o removido sem varrer de novo | auto + manual | ✅ auto (desconto na árvore e identidade do item); Remover de verdade pendente com você |
| E9-13 | Remover fica desligado durante a varredura | manual | ⏳ pendente com você |
| E9-14 | Sair do canal libera a árvore depois de um tempo; voltar antes cancela a liberação; sair no meio não cancela a varredura | manual | ⚠️ árvore liberada (sem blocos vivos no heap); cancelar ao voltar pendente com você |
| E9-15 | Pasta sem permissão ou que sumiu mostra um erro, e não um mapa vazio | manual | ⏳ pendente com você |
| E9-16 | ~2,3 milhões de itens mapeados em ≤ 12 s, com a visão parcial ligada | script (`walker-bench`) | ⚠️ visão parcial sem regressão contra a Etapa 3 (`walker-bench`: 571 mil itens em 2,0 s; 4,95 milhões em 29,8 s e 224,6 MB). Nenhuma rodada com ~2,3 milhões; a meta de 12 s segue ligada ao E3-13 |
| E9-17 | 60 fps ao passar o mouse sobre os arcos | manual (Instruments) | ⏳ pendente com você (Instruments) |
| E9-18 | Memória volta à linha de base depois de liberar a árvore | script (`footprint`) | ⚠️ árvore liberada: nenhum `MappedChunk`/`MappedStore` no heap depois de sair. A comparação com a linha de base está pendente: varrer, sair, esperar mais de 60 s, medir M1; repetir, medir M2; passa se M2 ≈ M1 |
| E9-19 | Build sem avisos, `scripts/test.sh` passando, frases novas traduzidas | script | ✅ Release sem avisos, testes do pacote passam, frases traduzidas |
| E9-20 | Atribuir o pico de 234 MB do processo: Início sozinho contra depois do ⌘2 | script (`footprint`) | ⏳ pendente |

Nota: em disco que não é o de inicialização, o que está direto em `Users/<nome>/` passa a ser recusado como pasta de outro usuário, também no Grandes e Antigos (ex.: `/Volumes/Ext/Users/bob/filme.mov`).

## Fase QA-B — Validação da limpeza

Roteiro escrito e rodado em 2026-12-16 sobre o build Release.

| # | Caso | Como | Resultado |
|---|---|---|---|
| QA-B-01 | Regressão automática das Etapas 1 a 9 | auto | ✅ `scripts/test.sh`: 8 + 53 + 6 + 30 + 144 testes e nenhuma API de remoção fora do `CleanCore` |
| QA-B-02 | Build Debug e Release sem avisos | script | ✅ |
| QA-B-03 | Lixo do Sistema na pasta pessoal real, só leitura | script (`walker-bench junk ~`) | ✅ 258 ms; 72 de 81 caches, 8 pastas do Xcode, 9 logs e 2 caches de desenvolvimento marcados; `~/.cache` e ferramentas de IA em uso desmarcados |
| QA-B-04 | Total da pasta pessoal contra o `du` | script | ✅ 14.222.984 KiB nos dois; 129.827 itens em 1,2 s; 458 pastas sem permissão no Terminal |
| QA-B-05 | Arquivos grandes e árvore do Space Lens na pasta pessoal | script (`walker-bench files`, `tree`) | ✅ 13 arquivos ≥ 100 MB em 0,9 s; árvore em 1,0 s, 12,8 MB de pico |
| QA-B-06 | Canais 00 a 06 abertos no app: CPU parada e vazamentos | script | ✅ 0,0% e 0 vazamentos em todos |
| QA-B-07 | Memória com a janela aberta, meta de 80 MB | script | ⚠️ 79 MB no Início na 2ª abertura; 92 a 108 MB depois de passar pelos canais. Ver `docs/MEDICOES.md` |
| QA-B-08 | Memória depois de fechar o Space Lens (fecha E9-18) | script | ✅ M1 96 MB e M2 98 MB, sem crescimento entre as rodadas |
| QA-B-09 | Pico do processo (fecha E9-20) | script (`footprint`) | ✅ 89 MB só com o Início; 245 MB depois de duas varreduras do Space Lens, então o pico vem do Space Lens |
| QA-B-10 | `map(at:)` na thread principal (achado L10) | script (`walker-bench tree`) | ✅ 3,6 ms numa pasta com 100 mil arquivos |
| QA-B-11 | Lixeira e Grandes mostram erro em vez de "vazio" (achado L12) | auto + manual | ✅ `unreadable`. ⏳ com você: ejetar um disco no meio da varredura de Grandes |
| QA-B-12 | Remoções reais só em itens de teste: desinstalar um app de teste (E6-16), esvaziar a Lixeira (E8-14), Remover no Space Lens (E9-12) | você | ⏳ com você |
| QA-B-13 | VoiceOver, teclado, pt-BR e en nas telas do marco | você | ⏳ com você |
| QA-B-14 | Exploratório: cancelar no meio, disco cheio, sem permissão, itens que somem durante a varredura | você | ⏳ com você |

Os demais casos ⏳ das Etapas 5 a 9 continuam pendentes com você. O Marco C começa com eles em aberto.

## Etapa 10 — Canal 11 · Discos

Rodado em 2026-12-16 sobre o build Release, com uma imagem de disco ExFAT (`hdiutil`) no lugar do pendrive.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E10-01 | Um cartão por disco montado, com nome, sistema de arquivos, capacidade e espaço livre | manual | ✅ disco de inicialização e imagem ExFAT |
| E10-02 | Lixo do disco: itens da Lixeira do disco do usuário, `._*` e `.DS_Store`; outras pastas do sistema de arquivos ficam de fora | auto | ✅ `DiskJunkTests` |
| E10-03 | Só disco local, gravável e que não é o de inicialização nem do Time Machine pode ser limpo ou ejetado | auto | ✅ `DiskJunkTests`. ⏳ com você: disco do Time Machine e de rede de verdade |
| E10-04 | Limpar apaga de vez, pede o botão de segurar e avisa; arquivos comuns ficam | auto + manual | ✅ `MACCLEAN_TEST_VOLUME` e, no app, 3 itens apagados com o Return segurado |
| E10-05 | Um `._` que o macOS já removeu não interrompe a limpeza | auto | ✅ `vanishedMetadata` |
| E10-06 | Um app segurando um arquivo no disco é nomeado; nada é forçado | auto + manual | ✅ o `tail` é nomeado na tela e o disco continua montado. Sem botão de encerrar, porque não é um app |
| E10-07 | "Encerrar e ejetar" pede a um app aberto para fechar, e avisa se ele não fechar | você | ⏳ com você: abrir um arquivo do disco no Pré-visualização ou no Editor de Texto |
| E10-08 | Ejetar um disco livre desmonta e tira o cartão | auto + manual | ✅ |
| E10-09 | Um pendrive de verdade é limpo e ejetado | você | ⏳ com você |
| E10-10 | A lista de discos alimenta o seletor das Etapas 8 e 9 | código + você | ✅ `ScanVolume` usa `DiskVolume.mounted()`. ⏳ com você: ver o seletor com o pendrive |
| E10-11 | Memória com o canal aberto | script | ✅ 72 MB, 0,0% de CPU, 0 vazamentos |
| E10-12 | Build sem avisos, `scripts/test.sh` passando, frases traduzidas | script | ✅ |

Para rodar o caso real de disco: criar e montar uma imagem ExFAT e executar os testes com `MACCLEAN_TEST_VOLUME=/Volumes/<nome>`.

## Etapa 11 — Canal 08 · Arquivos Duplicados e Fotos parecidas

Rodado em 2026-12-16 sobre o build Release.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E11-01 | Mesmo conteúdo forma um grupo, sem olhar nome e data; fica a cópia mais antiga, que não pode ser marcada | auto + manual | ✅ `identical`; no app, com 3 cópias de teste, 2 vieram marcadas |
| E11-02 | Arquivos com o mesmo começo e final diferente não são duplicados | auto | ✅ `differentTail` |
| E11-03 | Ficam de fora: menores que 1 MB, ocultos, apps e pacotes; dependências só com a chave | auto | ✅ `exclusions` |
| E11-04 | Hard links e pastas sobrepostas contam o arquivo uma vez | auto | ✅ `countedOnce` |
| E11-05 | Clones APFS aparecem com aviso | auto | ✅ `clones` |
| E11-06 | Arquivo alterado depois da varredura não é removido | auto + código | ✅ `changed`; o canal confere a cópia que fica e as marcadas antes de abrir a confirmação |
| E11-07 | Remover manda as cópias marcadas para a Lixeira | manual | ✅ 2 cópias de teste foram para a Lixeira e a que fica continuou |
| E11-08 | Fotos parecidas: versões da mesma foto em um grupo, a maior fica, foto diferente fora | auto | ✅ `similarPhotos`. ⏳ com você: conferir grupos com fotos reais |
| E11-09 | 10 mil arquivos sem passar de 200 MB de pico | script (`walker-bench duplicates`) | ✅ 17,3 MB, 0,6 s, 1.000 grupos (arquivos esparsos de 1,2 MB) |
| E11-10 | Fotos parecidas com 1.000 imagens grandes | script (`walker-bench photos`) | ⚠️ 45 s e 143 MB de pico; a maior parte do tempo é a decodificação das imagens |
| E11-11 | Filtro por tipo, pastas adicionais, modo Fotos parecidas, VoiceOver e teclado na interface | você | ⏳ com você |
| E11-12 | Memória com o canal aberto | script | ✅ 74 MB, 0,0% de CPU, 0 vazamentos |
| E11-13 | Build sem avisos, `scripts/test.sh` passando, frases traduzidas | script | ✅ |

Decisões:

1. As fotos parecidas vêm desmarcadas, porque não são arquivos idênticos.
2. O limiar de distância do Vision é 0,3, calibrado com poucas imagens.
3. Fotos parecidas olham arquivos a partir de 100 KB, e não 1 MB.
4. A "pasta de origem" da especificação não tem critério: fica a cópia mais antiga.

## Etapa 12 — Canal 09 · Itens de Início

| # | Caso | Como | Resultado |
|---|---|---|---|
| E12-01 | Lista os agentes do usuário, os de `/Library` e os daemons, sem os da Apple e sem os protegidos | auto | ✅ `StartupScanner` |
| E12-02 | Cada item mostra nome, app dono, tipo e o selo Órfão só quando o programa não existe | auto | ✅ `StartupScanner` |
| E12-03 | Desligar descarrega o item e guarda o `.plist`; religar devolve o mesmo arquivo, com os mesmos bytes e permissões | auto + script | ✅ testes; no app, mesmo SHA-1 e `-rw-r--r--` depois de desligar e religar um agente de teste |
| E12-04 | Um item que não estava carregado não é carregado ao religar | auto | ✅ `idleStaysIdle` |
| E12-05 | Itens de `/Library` usam um só pedido de senha e uma pasta que só o root escreve | auto | ✅ script rodado sem root nos testes. ⏳ com você: com root de verdade |
| E12-06 | Religar é recusado se já houver um arquivo no lugar | auto | ✅ `occupied` |
| E12-07 | Agente órfão vai para a Lixeira | auto + manual | ✅ no app, com um agente de teste |
| E12-08 | Itens do `SMAppService` abrem o painel Itens de Início dos Ajustes | manual | ⏳ com você: conferir o painel que abre |
| E12-09 | Desligar e religar um daemon de `/Library` com senha, e cancelar a senha | você | ⏳ com você |
| E12-10 | VoiceOver e teclado na lista | você | ⏳ com você |
| E12-11 | Memória com o canal aberto, sem vazamentos | script | ✅ 75 MB, 0,0% de CPU, 0 vazamentos |
| E12-12 | Build sem avisos, `scripts/test.sh` passando, frases traduzidas | script | ✅ |

## Etapa 13 — Canal 10 · Revisão do Mac e Privacidade

| # | Caso | Como | Resultado |
|---|---|---|---|
| E13-01 | Oito tarefas, com duração, aviso de senha e DNS e Verificar o disco marcados | auto + manual | ✅ no app |
| E13-02 | As tarefas com senha vão num só pedido; cancelar a senha marca todas como canceladas | auto | ✅ `TuneUpRunnerTests` |
| E13-03 | Cada tarefa mostra o resultado, e a que falha pode rodar sozinha de novo | auto + manual | ✅ no app e nos testes. ⏳ com você: rodar de novo uma que falhe |
| E13-04 | Fontes é recusada com navegador aberto | auto | ✅ `fontsWithBrowser` |
| E13-05 | Apagar snapshots exige o botão de segurar | auto | ✅ `snapshots` |
| E13-06 | "Abrir com", Quick Look e Verificar o disco rodam neste Mac | manual | ✅ as três rodaram no app com "Feito" |
| E13-07 | DNS, Spotlight, memória e snapshots com a senha de verdade | você | ⏳ com você |
| E13-08 | Privacidade lista navegador, perfil e item; nada marcado; navegador aberto é pulado | auto + manual | ✅ no app: Safari e Brave, nada marcado; `openBrowser` |
| E13-09 | Favoritos e senhas nunca são tocados; os favoritos do Firefox sobrevivem | auto | ✅ `PrivacyCleanerTests` |
| E13-10 | Limpeza de um navegador de verdade, e o Safari com Acesso Total ao Disco | você | ⏳ com você. Nenhum dado de navegador real foi apagado |
| E13-11 | VoiceOver e teclado nas duas abas | você | ⏳ com você |
| E13-12 | Memória com o canal aberto, sem vazamentos; build sem avisos, testes e traduções | script | ✅ 65 MB, 0,0% de CPU, 0 vazamentos |

## Etapa 14 — Canal 07 · Atualizador de apps

| # | Caso | Como | Resultado |
|---|---|---|---|
| E14-01 | Cada fonte (Sparkle, App Store, Homebrew, Electron) é lida de respostas de exemplo | auto | ✅ `UpdateCheckerTests` |
| E14-02 | Só versão mais nova aparece; versão ignorada some para sempre | auto | ✅ versão: `sources` e `versions`. ⏳ com você: ignorar uma versão no app |
| E14-03 | Um app de teste com appcast local é atualizado e a versão antiga vai para a Lixeira | auto | ✅ `appcastToInstall`, com Gatekeeper e assinatura substituídos |
| E14-04 | Pacote com outra assinatura, outro bundle ID, soma errada ou recusado pelo Gatekeeper não é instalado | auto | ✅ `UpdateInstallerTests`, com um pacote de outra assinatura no verificador real |
| E14-05 | App aberto não é trocado; só HTTPS; app da Apple e o próprio app ficam de fora | auto | ✅ `openAndPlainHTTP` e `excluded` |
| E14-06 | Lista real deste Mac, com pico de memória do JSON do Homebrew | manual + script | ⚠️ 5 atualizações achadas; 120 MB depois da consulta e 184 MB de pico, pelo catálogo de 20 MB do Homebrew |
| E14-07 | Atualizar um app de verdade | você | ⏳ com você. Nenhum app real foi atualizado |
| E14-08 | App da App Store abre a página certa | você | ⏳ com você |
| E14-09 | VoiceOver e teclado | você | ⏳ com você |
| E14-10 | Memória com o canal aberto, sem vazamentos; build sem avisos, testes e traduções | script | ⚠️ 0,0% de CPU e 0 vazamentos; memória acima da meta de 80 MB |

## Fase QA-C — Validação do sistema

Rodada em 2026-12-16 sobre o build Release, só a parte que não depende de você.

| # | Caso | Como | Resultado |
|---|---|---|---|
| QAC-01 | Regressão: `scripts/test.sh` e build sem avisos | script | ✅ |
| QAC-02 | Os 12 canais abertos em sequência: CPU parada e vazamentos | script | ✅ 0,0% e 0 vazamentos em todos |
| QAC-03 | Memória com a janela aberta, meta de 80 MB | script | ⚠️ 90 a 149 MB ao passar por todos os canais; 255 MB de pico. Atualizador depois do índice de casks: 67 MB com cache, 171 MB na primeira consulta do dia |
| QAC-04 | Disco de teste: limpar, ejetar e app segurando arquivo | Etapa 10 | ✅ sem mudança desde a Etapa 10. ⏳ com você: pendrive de verdade |
| QAC-05 | Duplicados e Fotos parecidas com cópias conhecidas | Etapa 11 | ✅ testes. ⏳ com você: fotos reais |
| QAC-06 | Itens de Início: desligar e religar um agente de teste | Etapa 12 | ✅ |
| QAC-07 | Revisão do Mac em lote com um só pedido de senha, e cancelar a senha | auto + você | ✅ testes. ⏳ com você: com a senha de verdade |
| QAC-08 | Atualizador com appcast local e pacote de outra assinatura | auto | ✅ |
| QAC-09 | Fotos parecidas com 10 mil fotos (C10) e leitura fora do pool cooperativo (C11) | `walker-bench photos` | ✅ 10 mil fotos sintéticas: 23 s quando quase todas se agrupam, 32 s no pior caso (limiar 0, um grupo por foto), pico de 158 MB. C11 aceito: no máximo 3 leituras por vez |
| QAC-10 | Revisão de código com simplificação do marco inteiro, e `security-review` | subagentes | ✅ ver REVISOES.md; Q8 a Q12 em aberto |
| QAC-11 | Acessibilidade e idiomas nas telas do marco | você | ⏳ com você |

A memória acima da meta precisa de uma etapa de ajuste antes da auditoria final.

## Etapa 15 — Agente na barra de menus

Parte 1: janela principal do AppKit, solta ao fechar.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E15-01 | A janela abre com o app, com barra de ferramentas, título, subtítulo e busca em todos os canais | manual | ✅ título, subtítulo, barra e busca conferidos pela interface |
| E15-02 | Fechar a janela deixa só o ícone na barra de menus; reabrir pelo painel e pelo Dock volta ao mesmo canal e tamanho | manual | ✅ reabrir pelo painel e por `open` volta ao mesmo canal e tamanho (1100 × 700) |
| E15-03 | ⌘0 a ⌘9, ⌥⌘0, ⌥⌘1, ⌃⌘S, o menu do inspetor e ⌘W funcionam | manual | ✅ ⌘0 a ⌘9, ⌥⌘0, ⌥⌘1, ⌃⌘S, ⌃⌘I e ⌘W. ⚠️ o nome do item do inspetor no menu não acompanha o estado (D2) |
| E15-04 | Fechar a janela no meio de uma limpeza não perde a operação: reabrir mostra a folha | manual | ⏳ com você: exige uma limpeza real |
| E15-05 | Memória só na barra de menus, ao abrir e depois de passar por canais; CPU parada e vazamentos | script | ❌ 62 MB só na barra de menus (meta < 30 MB), 0 vazamentos. Ver nota |
| E15-06 | Build sem avisos, testes e traduções | script |✅ 14, 75, 6, 30 e 183 testes; Release sem avisos; traduções completas |

Parte 2: painel da barra de menus.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E15-07 | Rede, bateria, GPU, estado térmico, núcleos e os 6 apps que mais usam memória são lidos; taxa de rede sobrevive à volta do contador; processos auxiliares contam para o app | auto + manual | ✅ testes e no app |
| E15-08 | O painel atualiza a cada 2 s só enquanto está aberto | manual + script | ✅ valores mudam com o painel aberto; 0.0% de CPU fechado |
| E15-09 | Encerrar pede ao app para fechar, como no Dock, e os botões ficam fixos com a lista rolando | manual | ✅ Encerrar fechou o TextEdit; botões fixos com a lista rolando |
| E15-10 | Limpar lixo e Esvaziar Lixeira pedem a mesma confirmação da janela; nada é removido sem ela | manual | ✅ as duas confirmações aparecem; canceladas, nada foi removido |
| E15-11 | Liberar memória inativa pede a senha e informa o resultado | você |⏳ com você |
| E15-12 | Total liberado com os marcos de 10, 50, 100 e 500 GB e 1 TB | auto + manual | ✅ testes e total no painel |
| E15-13 | Manter a tela acordada por um tempo ou até desligar, com o ícone mudando | auto + manual | ✅ 15 minutos cria a asserção no `pmset`, o ícone muda e Desligar remove |
| E15-14 | Limpar a tela: preta ou branca; Esc por 3 s sai; toque curto não sai | manual | ✅ preta e branca: toque de 1 s não sai, Esc por 3,8 s sai |
| E15-15 | Abrir com o Mac registra o app e, no início da sessão, só o ícone aparece | você |⏳ com você |
| E15-16 | Painel fechado: CPU < 1% numa média de 60 s | script | ✅ 0,00% em 60 s |

Rodada em 2026-12-17 sobre o build Release, com a tela desbloqueada. Dois defeitos corrigidos: o painel continuava aberto depois de "Abrir o MacClean", e as leituras do sistema apareciam centralizadas.

Nota de E15-05: a janela é solta ao fechar, mas o `malloc` retém as páginas usadas pela varredura do Início. O `heap` mostra 22 MB vivos e o `footprint`, 48 MB sujos em `Malloc Small`. Fica para o ajuste de memória antes da auditoria final.

## Etapa 16 — Varredura agendada, limpeza automática e alertas

Rodada em 2026-12-17 sobre o build Release. O roteiro foi escrito depois do código, fora da ordem do ciclo.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E16-01 | Semana: roda uma vez no período do dia escolhido | auto | ✅ |
| E16-02 | Mês: dia limitado a 28 | auto | ✅ |
| E16-03 | Mac desligado na hora marcada: uma só execução de recuperação | auto | ✅ |
| E16-04 | Espera na bateria e no Modo de Pouca Energia | auto | ✅ |
| E16-05 | Alerta de atualizações no máximo uma vez por dia | auto | ✅ |
| E16-06 | Varredura, limpeza automática e os dois alertas começam desligados | script | ✅ nenhum tem valor padrão registrado |
| E16-07 | No app, com a referência atrasada, a varredura roda cerca de 1 min depois de abrir | script | ✅ `scanReference` avançou |
| E16-08 | Limpeza automática: só caches de apps, e nada de app aberto | auto | ✅ sobre uma pasta pessoal temporária |
| E16-09 | Limpeza automática de ponta a ponta: aceite, itens na Lixeira e relatório em Ajustes | você | ⏳ com você. O diálogo de aceite aparece e Cancelar mantém desligada |
| E16-10 | Notificação com permissão concedida: aparece e abre o canal certo | você | ✅ apareceu e o clique abriu o Início (ver nota da cópia em /Applications) |
| E16-11 | Permissão negada: aviso em Ajustes e a varredura continua | você | ✅ aviso em Ajustes e a varredura rodou sem notificar |
| E16-12 | Disco com lixo conectado | você | ✅ com imagem de disco de teste. ⏳ com você: pendrive de verdade |
| E16-13 | Aviso de Acesso Total ao Disco | você | ⏳ com você |
| E16-14 | Build sem avisos, testes e traduções | script | ✅ |

## Fase QA-D — Validação do segundo plano

Rodada em 2026-12-17 sobre o build Release da main com as Etapas 15 e 16.

| # | Caso | Como | Resultado |
|---|---|---|---|
| QAD-01 | Regressão: `scripts/test.sh` e build sem avisos | script | ✅ rodados no fim da Etapa 16; a main não mudou o código depois |
| QAD-02 | Regressão na interface: todos os canais pelos atalhos, depois ⌘W | script | ✅ títulos corretos e nenhuma janela depois de fechar |
| QAD-03 | Regressão dos casos que apagam, pedem senha ou dependem de hardware (Etapas 1 a 16) | você | ⏳ com você, não repetidos nesta fase |
| QAD-04 | Barra de menus por 1 hora: CPU média < 1% | script | ✅ 0,64% na hora (3605 s); o trecho acima de 1% é compatível com o painel aberto (D1) |
| QAD-05 | Barra de menus por 1 hora: memória estável | script | ✅ 62 MB no início, pico de 65 MB, 60 MB no fim, 0 vazamentos. Continua acima da meta de 30 MB (E15-05) |
| QAD-06 | Varredura agendada com o relógio adiantado (referência atrasada no app; relógio injetado nos testes) | auto + script | ✅ rodou cerca de 1 min depois de abrir |
| QAD-07 | Varredura agendada na bateria e no Modo de Pouca Energia | auto + você | ✅ testes; na bateria a varredura esperou e rodou na tomada. ⏳ com você: Modo de Pouca Energia |
| QAD-08 | Notificações com a permissão negada e concedida | você | ✅ concedida e negada (E16-10 e E16-11) |
| QAD-09 | Memória com a janela aberta depois de passar por todos os canais, meta de 80 MB | script | ❌ 103 MB, 0,0% de CPU, 0 vazamentos |

Em QAD-04, a varredura agendada rodou por volta do minuto 1. Do minuto 5 ao 26 o processo gastou cerca de 1,8% de CPU, e do 27 ao 60, 0,0%. Numa medida separada, com a tela desbloqueada, o painel aberto gastou 1,7% em 60 s e, fechado, 0,0% em 30 s.

Há uma cópia antiga em `/Applications/MacClean.app` com o mesmo identificador do build de teste. Ao clicar na notificação, o macOS abriu também essa cópia.


## Etapa 17 — Ajustes completos, Boas-vindas e Diagnóstico

Roteiro escrito antes do código.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E17-01 | Idioma, tema, cor e sons valem na hora e continuam depois de reabrir | manual | ⚠️ parcial: idioma mudou na hora para pt-BR em todas as abas e o tema persistiu. Cor e sons não observados na interface |
| E17-02 | Abrir com o Mac liga e desliga o item de início | você | ⏳ com você |
| E17-03 | Ocultar o agente remove o ícone; o app fica no Dock mesmo sem janela; mostrar de novo devolve o ícone | manual | ✅ ícone some e volta na hora; sem janelas o app fica no Dock, reabre, e os comandos dos canais continuam no menu |
| E17-04 | Permissões mostram o estado real de Acesso Total ao Disco, Automação do Finder, Notificações e Itens de Início, atualizam ao voltar ao app e não pedem nada sozinhas | manual + você | ✅ estados lidos sem pedido de permissão; Item de Início mostrava "Desconhecido" sem registro (corrigido). ⏳ com você: mudar uma permissão com a janela aberta |
| E17-05 | Itens protegidos: a lista mostra os itens, remover a proteção vale na hora e o item volta na varredura seguinte, mesmo que o arquivo não exista mais | auto + manual | ✅ testes; no app, a proteção de um arquivo inexistente foi removida pela lista. ⏳ com você: o item voltar na varredura seguinte |
| E17-06 | Onde procurar: adicionar e remover pasta e a chave de dependências persistem e Cópias varre de novo | manual | ✅ chave de dependências persiste. ⏳ com você: adicionar pasta pelo seletor e ver Cópias varrer de novo |
| E17-07 | Espaço liberado mostra o total por canal | manual | ✅ |
| E17-08 | O diagnóstico copiável não tem caminhos nem nomes de arquivo | auto + manual | ✅ testes e texto copiado sem caminhos |
| E17-09 | Sobre mostra a versão, os atalhos e abre as Boas-vindas | manual | ✅ versão, atalhos e botão das Boas-vindas |
| E17-10 | Boas-vindas aparecem na primeira abertura, em 6 passos, e não voltam | manual | ✅ apareceram na primeira abertura, 6 passos, e não voltaram |
| E17-11 | Boas-vindas não aparecem quando o app abre no início da sessão | você | ⏳ com você |
| E17-12 | O passo do Acesso Total ao Disco detecta a concessão com a janela aberta | você | ✅ passo mostra a permissão já concedida. ⏳ com você: conceder com a janela aberta |
| E17-13 | Build sem avisos, testes e traduções | script | ✅ 14, 78, 6, 30 e 191 testes; Release sem avisos; traduções completas |
| E17-14 | Memória só na barra de menus depois de abrir e fechar Ajustes e Boas-vindas não passa de 65 MB (medida anterior: 62 MB) | script | ❌ 89 MB depois de passar pelos Ajustes (base 74 MB). Não é regressão desta etapa: o build da main mede 75 MB de base e 88 MB depois dos Ajustes. Vai para o ajuste de memória |

Rodada em 2026-12-17 sobre o build Release.


## Etapa 18 — Auditoria final e Fase QA-E

Rodada em 2026-12-21 sobre o build Release.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E18-01 | `scripts/test.sh` inteiro e build Release sem avisos | script | ✅ 191 testes em 24 suítes, 30 em 3 e as demais passam; 0 avisos. `releasesWhenTheTimeEnds` falhava sob carga (espera fixa de 200 ms para um prazo de 20 ms); passou a esperar até 5 s |
| E18-02 | Todo caminho que remove ou move passa pelo `RemovalPolicy` e pelo `PathGuard` | revisão | ✅ ver tabela abaixo |
| E18-03 | Traduções pt-BR e en completas, sem chave obsoleta | script | ✅ 517 chaves, nenhuma sem tradução em pt-BR, nenhuma obsoleta (`scripts/sync-strings.sh` não alterou o catálogo) |
| E18-04 | Reduzir Movimento | revisão | ✅ as duas animações decorativas (`DiskUsageBar`, dica do `ScreenCleaner`) respeitam a opção; a barra do botão de segurar é função, e não decoração |
| E18-05 | Memória só na barra de menus, meta < 30 MB | script | ❌ 53 MB, 0,0% de CPU, 0 vazamentos. Meta não cumprida; ver `docs/MEDICOES.md` |
| E18-06 | Memória com a janela aberta no Início, meta < 80 MB | script | ✅ 57 MB. Depois de passar por todos os canais continua 103 MB (QAD-09) |
| E18-07 | Space Lens, Cópias e barra de menus no Instruments (Allocations, Leaks, Time Profiler) | você | ⏳ com você: o Instruments pede a interface gráfica. `leaks` na linha de comando deu 0 |
| E18-08 | VoiceOver em todos os canais, uso completo pelo teclado, Aumentar Contraste e transparência reduzida | você | ⏳ com você |
| E18-09 | Revisão completa dos textos em pt-BR e en na interface | você | ⏳ com você |
| E18-10 | Pendentes das fases anteriores (QA-A a QA-D) marcados com ⏳ | você | ⏳ com você |
| E18-11 | `scripts/install.sh` instala a versão final em `/Applications` | script | ver resultado no fim da rodada |

### Caminhos de remoção (E18-02)

| Caminho | Entrada | Guarda | Teste |
|---|---|---|---|
| Lixeira | `TrashService.outcome` | `policy.verdict` antes de `trashItem` | `TrashServiceTests` |
| Apagar de vez e esvaziar a Lixeira | `PermanentDeleteService.delete` | `policy.verdict` duas vezes (lote e item) mais regra de elegibilidade | `PermanentDeleteServiceTests` |
| Comandos com senha | `PrivilegedRunner.plan` | `policy.verdict` na origem e no destino; `isPlist` para itens de início | `PrivilegedRunnerTests` |
| Itens de início (usuário) | `StartupService.disable`, `enable`, `moveToTrash` | `allowed(target)` e `policy.verdict` no destino | `StartupServiceTests` |
| Privacidade | `PrivacyCleaner.allowed` | lista de nomes protegidos e `policy.verdict`; `FirefoxHistory.erase` só recebe o local aprovado | `PrivacyCleanerTests` |
| Atualizador | `UpdateInstaller.allowed` | `policy.verdict` no app instalado; o resto mexe só na pasta temporária própria | `UpdateInstallerTests` |
| Worktrees do git | `WorktreeRemover.remove` | `policy.verdict`, não ser link simbólico, `commonDirectory` igual ao varrido e sem configuração arriscada, antes do `git worktree remove` | `WorktreeRemoverTests` |
| Simuladores | `SimulatorCleaner.delete` | `policy.verdict` e identificador de dispositivo que ainda aparece como indisponível, antes do `simctl delete` | `SimulatorTests` |
| Snapshots locais e ajustes | `TuneUpCommand.privileged` | comando fixo, sem caminho vindo de varredura; `tmutil deletelocalsnapshots /` pede o botão de segurar | `TuneUpRunnerTests` |
| Finder | `FinderTrash` | `policy.verdict` por item e recusa de link simbólico, antes do AppleScript | `FinderTrashTests` |
| Dock e download | `DockTiles`, `UpdateDownloading` | sem alvo vindo de varredura ou do usuário: só arquivos temporários do próprio app | n/a |

`scripts/test.sh` continua barrando qualquer API de remoção fora de `CleanCore` (e do `ToolRunner`).

## Etapa 19 — Caches do Electron

Roteiro escrito em 2026-12-22, antes do código.

| # | Caso | Como | Resultado |
|---|---|---|---|
| E19-01 | `GPUCache`, `DawnWebGPUCache` e `DawnGraphiteCache` do Claude, do Cursor e do VS Code, `Cache` e `Code Cache` do Cursor `CachedProfilesData` do Cursor e do VS Code e `Code Cache` do VS Code aparecem marcados com o app fechado | auto | ✅ `electronCaches` |
| E19-02 | Com o app dono aberto, as mesmas pastas vêm desmarcadas, com o motivo | auto | ✅ `electronCaches` |
| E19-03 | `User`, `WebStorage`, `agent-host` e `agentSessionData` nunca aparecem | auto | ✅ `electronCaches` |
| E19-04 | Nos dados reais, as pastas novas aparecem em Ferramentas de IA, só leitura | script (`walker-bench junk ~`) | ✅ só o VS Code está instalado: 8 itens em `aiTools`, todos desmarcados com ele aberto. Claude e Cursor não têm pasta neste Mac e ficam cobertos só pelos testes |
| E19-05 | Depois de limpar as pastas novas com o app dono fechado, ele abre normalmente | manual | pendente com você |
