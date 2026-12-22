# Revisões de código

Achados das revisões de código de cada etapa e de cada fase de QA, como manda o ciclo de `docs/PLANO-DE-IMPLEMENTACAO.md`.

Gravidade:

- **bloqueante:** erro, risco de perda de dados, falha de segurança ou meta descumprida;
- **importante:** corrigido antes do commit;
- **menor:** fica anotado e entra na fase de QA seguinte.

---

## Etapas 1 e 2 — Esqueleto e núcleo de segurança

Revisão atrasada, feita na Fase QA-A em 2026-12-14 sobre o diff de `d0119fd` a `6b2cc65`, com a skill `code-review` nos dois eixos. A Etapa 1 não teve achados. Os achados da Etapa 2 foram corrigidos junto com os da sonda de caminhos montados à mão (QA-A-03).

### Eixo padrões

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| P1 | bloqueante | `SystemFileRemover`, `FileRemoving` e `OSAScriptRunner.run(_:)` eram públicos: o app podia remover ou rodar AppleScript sem passar pela guarda | Corrigido. Ficaram internos; os serviços têm um `init` público sem o removedor e outro interno para os testes, que usam `@testable import` |
| P2 | importante | `PrivilegedRunner`: entre a guarda e o `mv` com senha, uma pasta do caminho podia virar link e desviar o `mv` (TOCTOU) | Corrigido. O script entra na pasta com `cd -P`, confere com `pwd -P` que é a mesma pasta e move `./nome`; confere também que a Lixeira é uma pasta e não um link. Teste com o shell de verdade (`swappedParentIsRefused`) |
| P3 | menor | A mensagem de erro do Finder voltava como veio: um nome com quebra de linha podia imitar outra linha do resultado | Corrigido. Um handler põe a mensagem numa linha só (`flattensMessages`) |
| P4 | menor | Exclusão permanente aceitava `.Trashes/<uid>` em qualquer lugar | Corrigido. Só no topo do disco, e o lixo de disco externo exige arquivo, não pasta |
| P5 | menor | O cache de volumes do Time Machine nunca mudava, e uma chave por caminho confundia discos com o mesmo nome | Corrigido em parte. A chave leva o UUID do volume |
| P6 | menor | `OSAScriptRunner`: `write(_:)` lançava exceção com o pipe fechado, e cancelar a tarefa não parava o `osascript` | Corrigido. `write(contentsOf:)` e o cancelamento encerra o processo (`cancellingStops`) |
| P7 | menor | O token de confirmação tinha `init` público | Corrigido. O gesto virou um tipo opaco que só o `HoldToConfirm` cria |
| P8 | menor | `FinderTrash` e `PrivilegedRunner` bloqueavam o executor cooperativo | Corrigido com `@concurrent` |
| P9 | menor | `#expect(!…)` nos testes, e testes que só conferiam o tipo do erro | Corrigido. `== false`, e os testes conferem a mensagem e o item recusado |
| P10 | menor | Possível código duplicado: a leitura do resultado no `FinderTrash` e no `PrivilegedRunner`, e o copiar, mudar e gravar das listas persistidas | Anotado. Os dois protocolos de resultado ainda divergem; reavaliar quando a Etapa 13 trouxer os comandos privilegiados |
| P11 | menor | Possível generalidade especulativa e nomes pouco claros: `refusalReason` sem uso e `wouldBeTakenWith` | Corrigido. `refusalReason` saiu, e o nome virou `isTakenAlong(byRemoving:)` |
| P12 | menor | `-128` repetido como texto | Corrigido com `AppleScriptError.userCanceledCode` |

### Eixo especificação

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| S1 | bloqueante | A guarda comparava nomes com `lowercased()`, e o APFS iguala mais coisas: `Photos Library.photoſlibrary` e `Containers/com.apple.MobileſMS` passavam e apontavam para os itens reais. Valia também para a lista de protegidos | Corrigido. As chaves usam `folding(options: .caseInsensitive)`, e o resultado liberado leva o nome gravado no disco |
| S2 | bloqueante | Dados de serviços da Apple só eram protegidos por nome exato em `~/Library/Caches`: `com.apple.akd`, `bird`, `cloudd`, `homed` e parecidos passavam na pasta de cache do usuário (`DARWIN_USER_CACHE_DIR`), em `Containers`, `Group Containers` e `Application Support` | Corrigido. Uma regra por nome (`com.apple.` com iCloud, chaves, Casa, Buscar) vale em todas essas pastas |
| S3 | bloqueante | `Group Containers` do Mensagens e do Mail e o conteúdo de `~/Library/HomeKit` passavam | Corrigido |
| S4 | bloqueante | Uma pasta qualquer que contém uma biblioteca de Fotos ou um app da Apple podia ir inteira | Corrigido. A guarda procura pacotes `.app` e `.photoslibrary` dentro da pasta, sem seguir links. Custo medido: 0,5 s para 200 mil itens |
| S5 | bloqueante | Um link para um item protegido pelo usuário passava, e o `FinderTrash` resolve links (`as alias`) e levaria o alvo | Corrigido. A política confere o alvo do link, e o `FinderTrash` recusa links |
| S6 | bloqueante | APIs de remoção públicas (P1), e o `scripts/test.sh` não pegava `unlinkat(` nem `recycle` | Corrigido |
| S7 | importante | Qualquer código criava o token de confirmação | Corrigido com P7 |
| S8 | importante | `PrivilegedCommand` apagava snapshots sem token, e trazia DNS, Spotlight e `purge`, que são da Etapa 13 | Corrigido. O enum ficou só com mover para a Lixeira; o plano diz que snapshots exigem o token |
| S9 | menor | A cópia instalada do app em `/Applications` passava quando o app rodava de outra pasta | Corrigido. A guarda reconhece qualquer cópia pelo identificador do pacote |
| S10 | menor | O volume Recovery e o `DeviceFS` do Xcode passavam, e caminhos relativos eram resolvidos contra a pasta atual | Corrigido. Volumes que o Finder esconde são recusados, menos o de inicialização, e URLs relativas são recusadas |
| S11 | menor | Faltavam testes: pasta com item protegido dentro, ſ e K de Kelvin, `Group Containers`; `realEnvironment` lê o disco de verdade | Corrigido, menos `realEnvironment`, que só consulta caminhos reais, sem escrever nem abrir nada protegido, para conferir que o ambiente real monta as regras |
| S12 | menor | A ordem dos grupos da barra lateral difere da especificação | Anotado para a revisão de interface da Etapa 5 |

## Etapa 3 — Motor de varredura

Revisão de 2026-12-13 sobre o diff desde `36f9993`, com a skill `code-review` nos dois eixos.

### Eixo padrões

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| P1 | importante | `MappedChunk`, `MappedStore` e `MappedNames` eram `@unchecked Sendable` com estado mutável | Corrigido. Só `SpaceTree` é `@unchecked Sendable`, e ela não muda depois de `finish` |
| P2 | importante | Os campos públicos `var` de `WalkOptions` pulavam a normalização. Com `maxConcurrency = 0`, a varredura terminava vazia e sem erro | Corrigido. Os campos viraram `let`, a concorrência mínima é 1, e há o teste `optionsAreNormalized` |
| P3 | importante | `open` e `getattrlistbulk` bloqueavam threads do pool cooperativo | Corrigido. As leituras rodam no `ReadingExecutor`, um `TaskExecutor` sobre uma fila concorrente própria. O tempo não mudou |
| P4 | importante | Nenhum teste atravessava a fronteira entre blocos de armazenamento | Corrigido. O tamanho do bloco pode ser injetado, e há os testes `nodeChunks` e `nameChunks` |
| P5 | importante | O passo de descer numa pasta se repetia 4 vezes, e o caminho era montado 2 vezes por entrada | Corrigido. Há um único `Traversal.descend`, e o caminho é montado uma vez |
| P6 | menor | Um hard link de 0 byte saía duas vezes na busca | Corrigido. `count` devolve `nil` para o link repetido, e há o teste `hardLinksFoundOnce` |
| P7 | menor | `lstat` aparecia 3 vezes, uma delas em código morto | Corrigido. Ficou só em `RootItem` |
| P8 | menor | `DirectoryReadError.code`, o errno de `interruptedBy` e o produto `.executable` não eram usados | Removidos |
| P9 | menor | A lista de pendentes viajava junto com o percurso, e havia a cadeia `traversal.options.isPackage` | Corrigido. A lista ficou dentro de `Traversal`, e há o método `Traversal.isPackage` |
| P10 | menor | Os nomes `unreachable(code: ENOTDIR)` e `packagesAsItems` não diziam o que eram, e `flags` era público | Corrigido. Viraram `notADirectory` e `defaultPackageExtensions`, e `flags` ficou interno. `NodeID = Int` foi mantido |
| P11 | menor | Sem verificação de limite nos acessos por id, e `MappedNames.bytes` devolvia um ponteiro solto | Corrigido com `precondition` e `withBytes`. O teto de `UInt32` foi aceito: 4 bilhões de nós e 4 GiB de nomes estão mais de mil vezes acima da meta |
| P12 | menor | Os testes negavam com `!`, contavam com `filter().count`, e as duas suítes repetiam o mesmo fixture | Corrigido. Os testes usam `== false`, `count(where:)` e `FixtureTree.sample()` |
| P13 | menor | O `walker-bench` tinha `String(format:)`, dois tipos em `main.swift` e lia argumento fora do limite | Corrigido. Agora usa `FormatStyle`, `EventCounter.swift`, `Footprint.swift` e `value(after:)` |

### Eixo especificação

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| S1 | importante | Pacotes contavam como um item só na árvore. A busca de arquivos entrava neles | Corrigido. A busca devolve o pacote com o tamanho de todo o conteúdo (`FileCollector`), e há o teste `searchTreatsPackagesAsItems` |
| S2 | importante | A busca não pulava itens ocultos nem pastas por nome ou por caminho, que os canais 03 e 08 pedem | Corrigido com `SearchScope` e o teste `searchScope` |
| S3 | importante | Não dá para navegar na árvore parcial enquanto a varredura continua | Adiado para a Etapa 9, que já prevê medir em segundo plano com a navegação liberada. Ficou anotado no plano |
| S4 | importante → menor | A meta de 12 s não estava provada | Medido: cerca de 280 mil itens por segundo no disco interno, o que dá de 8 a 9 s para 2,3 milhões. O teste de carga foi mais lento por entrar em imagens de disco do Simulador e no volume de dados duas vezes. Passou a menor porque a medição com cache frio e Acesso Total ao Disco depende de você e entra na Fase QA-A |
| S5 | menor | A árvore não segue o texto do plano: guarda o começo e a quantidade dos filhos em vez do índice do pai, e os nomes ficam em blocos | Mantido e registrado no plano. Os filhos contíguos servem ao sunburst, e os blocos devolvem a memória ao liberar |
| S6 | menor | O `walker-bench` não media a memória antes da varredura | Corrigido |
| S7 | menor | O tamanho lógico (`ATTR_FILE_DATALENGTH`) não estava na lista de atributos | Mantido e registrado no plano. Duplicados compara tamanho lógico, porque o alocado muda com compressão e clones |
| S8 | menor | O `walker-bench` usava 14 threads em vez do padrão da biblioteca | Corrigido. O `walker-bench` usa o padrão, `min(núcleos, 6)` |
| S9 | menor | A pasta raiz não entrava no total | Corrigido, como no `du`. Os 4 KiB que faltavam na pasta pessoal vêm de um volume `devicefs` montado (QA E3-16, nota 3) |
| S10 | menor | Faltavam pacotes de máquinas virtuais | Corrigido: `pvm`, `vmwarevm` e `utm` |

Fora da revisão, os métodos públicos do `FileWalker` passaram a ser `@concurrent`. Assim, uma chamada do app a partir do `@MainActor` não roda a agregação na thread principal.

Nenhum achado bloqueante ou importante continua aberto.

---

## Etapa 4 — Interface base

Revisão de 2026-12-13 sobre o diff desde `5a8a9ac`, com a skill `code-review` nos dois eixos. Nenhum achado bloqueante.

### Eixo padrões

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| P1 | importante → menor | O Espaço marca a linha, e o HIG usa o Espaço para o Quick Look | Mantido. É uma lista de caixas de marcar, e o Espaço marca a caixa como numa tabela do AppKit. O Quick Look fica no Return, no duplo clique e no menu da linha |
| P2 | importante | O botão de segurar não tinha ação de acessibilidade, então o Controle por Voz e o Controle Assistivo não confirmavam. O Controle Total pelo Teclado era lido uma vez só | Corrigido. A ação de acessibilidade abre o diálogo comum, e o app relê o Controle Total pelo Teclado ao voltar a ficar ativo. Conferido: a ação abre o diálogo, e confirmar nele chega à guarda |
| P3 | importante | Trabalho por linha na lista: o ícone lia o disco com `icon(forFile:)` a cada `body`, e as linhas eram refeitas a cada `body` | Corrigido em parte. O ícone vem do tipo do arquivo (`UTType`), sem tocar no disco. As linhas ficaram: o `OutlineGroup` só pede os filhos das pastas abertas, e a árvore é compartilhada entre as linhas. A medição com uma lista grande entra na Etapa 5 |
| P4 | importante | Marcar várias linhas gravava a árvore inteira uma vez por linha, e cada gravação refazia o resumo | Corrigido. A marcação muda uma cópia e grava uma vez |
| P5 | importante | Os erros do canal de exemplo nunca apareciam | Corrigido com um alerta |
| P6 | importante | Funções que devolvem views no `HoldToConfirmButton` | Corrigido. O gesto virou o tipo `HoldGestureButton` |
| P7 | menor | Outras funções que devolvem views: o menu da linha, o rótulo do resumo e o seletor de cor | Mantido. São pequenas e não têm estado próprio |
| P8 | menor | `if`/`else` em volta de modificadores no título da janela | Corrigido |
| P9 | menor | O atalho P não tem modificador e aparece em dois lugares | Mantido. A especificação pede P. O atalho do menu só mostra a tecla, e quem trata é a lista |
| P10 | menor | Fechar uma folha com clique fora é comportamento de popover no HIG | Mantido. A especificação pede (seção 4.3) |
| P11 | menor | O medidor do disco usava `onReceive` do Combine com uma `Task` sem cancelamento | Corrigido com `.task` e `notifications(named:)` |
| P12 | menor | A varredura do canal de exemplo cria os arquivos falsos | Mantido. O canal é só de desenvolvimento, escondido, e escreve só na pasta temporária |
| P13 | menor | A soma com teto se repete em `CleanupPlan`, `SelectionTree` e `SpaceLedger`, e `RemovalReport` usa `partialValue`. O teste repete o `guard case .finished` | Corrigido na Fase QA-A: `saturatingAdding` e `saturatingSum()` num lugar só, e `finishedResult` nos testes |
| P14 | menor | O mesmo `switch` sobre o destino aparece nas telas do fluxo | Anotado. Entra em `CleanupDestination+Presentation` quando o segundo canal real usar o fluxo |
| P15 | menor | `startupError` é um texto fixo no idioma da abertura; `SidebarDestination` usa o valor 100; `ChannelFindings.revision` também atualiza o medidor; `waitUntilDone` é público só para os testes; o `try?` do registro de espaço; o nome `ExampleChannelEnabled` | Anotado. O registro de espaço não pode fazer a limpeza falhar, por isso o `try?` fica |
| P16 | menor | `.appAppearance()` roda os efeitos em três cenas | Mantido. Os efeitos são idempotentes, e o ícone do Dock guarda a última cor |

### Eixo especificação

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| S1 | importante | Os menus só trocavam de idioma ao abrir de novo | Corrigido em parte. Os canais no menu Visualizar trocam na hora. Os menus padrão do AppKit (app, Editar, Janela e os itens do sistema em Visualizar) trocam ao abrir de novo, e os Ajustes avisam. Registrado como decisão em aberto na seção 12 da especificação |
| S2 | importante | O caso E4-16 dizia "script", e o script não existia | Corrigido com `scripts/accessibility.swift` |
| S3 | menor | Não há componente comum de barra de ferramentas, nem busca e filtros | Anotado. A busca e os filtros entram com os canais que os usam, a partir da Etapa 5 |
| S4 | menor | O selo mostra o tamanho achado, e a especificação fala de um ponto branco | Mantido. O tamanho é o selo nativo da barra lateral do macOS e diz mais |
| S5 | menor | O menu da linha tem Marcar e Desmarcar, que a especificação não lista | Mantido. Dá ao teclado e ao VoiceOver um jeito de marcar várias linhas selecionadas |
| S6 | menor | A tela de conclusão mostra os marcos, que a especificação põe na seção 6 | Mantido. O registro de espaço já existe desde a Etapa 2 |
| S7 | menor | "Adicionar caminho…" manda caminhos reais para o fluxo real | Mantido para a Fase QA-A, que testa a guarda a partir daqui. O aviso está no roteiro de QA |
| S8 | menor | A varredura do exemplo escreve arquivos | O mesmo que P12 |
| S9 | menor | No modo acessível, um clique na folha atrás do diálogo fechava o fluxo | Corrigido. Só fecha com clique numa janela que não é ela mesma uma folha. Conferido com o diálogo aberto |
| S10 | menor | O botão não reagia ao ligar o Controle Total pelo Teclado com a folha aberta | Corrigido junto com P2 |

## Fase QA-A — Validação da fundação

Revisão de 2026-12-14 sobre o marco A inteiro (diff desde `d0119fd`, mais as correções da fase), com as skills `code-review` (dois eixos) e `simplify`, e uma revisão de segurança do diff pendente. A skill `security-review` não roda neste repositório, que não tem `origin`; a revisão de segurança foi feita por um agente com o mesmo roteiro. Nenhum achado bloqueante ou importante ficou aberto.

### Achados da QA

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| Q1 | bloqueante | A guarda abria cada alvo das regras com `open()` ao ser montada, na abertura do app e na thread principal. O macOS pediu acesso às Fotos e o app travou até a resposta | Corrigido. O nome gravado no disco só é lido para um veredito liberado, e as regras não tocam o disco além do `realpath` |
| Q2 | menor | A varredura (`walker-bench`, e no futuro o app) fica parada num `open()` enquanto o macOS espera a resposta a um pedido de permissão | Anotado para a Etapa 5: a varredura da pasta pessoal precisa do Acesso Total ao Disco, ou de pular as pastas protegidas pelo macOS sem abri-las |

### Eixo padrões

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| P1 | importante | A API pública deixava o app montar uma guarda mais fraca: `PathGuard.init(environment:inspector:)`, o `init` e as variáveis do `GuardEnvironment`, o inspetor de disco e o `RemovalPolicy` com as partes expostas | Corrigido. Só ficam públicos `PathGuard(environment:)` e `GuardEnvironment.current(appBundle:bundleIdentifier:)` |
| P2 | importante | O `scripts/test.sh` não pegava `moveItem`, `replaceItem`, `rename(` nem `renameat(` | Corrigido, com `renamex_np(` também |
| P3 | importante | A leitura do resultado `índice⇥código⇥mensagem` estava duplicada no `FinderTrash` e no `PrivilegedRunner` | Corrigido com `IndexedScriptOutput`. A escrita continua em cada script, porque uma é AppleScript e a outra é shell |
| P4 | menor | O teste `realEnvironment` consulta caminhos reais | Mantido. Só consulta, sem escrever nem abrir nada protegido |
| P5 | menor | A varredura do canal de exemplo cria arquivos (regra 3) | O mesmo que P12 da Etapa 4 |
| P6 | menor | Laço e cancelamento repetidos no `TrashService` e no `PermanentDeleteService`, com a ordem do cancelamento diferente | Anotado. Revisitar quando a Etapa 8 usar a exclusão permanente de verdade |
| P7 | menor | Três jeitos de dizer "mesmo caminho" (`NormalizedPath.key`, `DeletionConfirmation.key`, `SelectionTree.pathKey`) e a divisão em pasta e nome escrita à mão em quatro lugares | Corrigido em parte: tirar a barra final virou `URL.plainPath`. O resto fica anotado |
| P8 | menor | Código sem uso ou só dos testes: `RemovalReport.refusedCount`, `SpaceTree.isOnOtherVolume`, `Channel.number`, `SelectionTree.toggle`/`setAll`, `CleanupSession.waitUntilDone`, `DeletionConfirmation.lifetime` | Anotado. `HoldToConfirm.progress(at:)` saiu; o resto entra quando os canais reais mostrarem o que usam |
| P9 | menor | `HoldToConfirm` público aceitava qualquer instante | Corrigido. As versões com instante ficaram internas, e o app usa `press()`, `complete()` e `release()`. Ainda dá para criar um gesto pelo `confirmInAccessibleDialog()` sem diálogo: o token vale por convenção do app, não por tipo |
| P10 | menor | Outros pontos de julgamento: `switch` sobre o destino nas telas do fluxo, marcação em lote na `CheckableTreeView`, padrões repetidos de `@AppStorage`, soma com `&+=` no `FileWalker`, `try?` do registro de espaço, `@unchecked Sendable` na `SpaceTree`, o teste de cancelamento com `sleep`, caixas de `Mutex` parecidas | Anotados |

### Eixo especificação

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| S1 | menor | A janela não se adapta a tamanhos pequenos (inspetor recolhe, barra lateral só com ícones), e nenhuma etapa cobre isso | Anotado para a Etapa 5, junto com a revisão de interface do primeiro canal real |
| S2 | menor | "Adicionar caminho…" continua depois da QA-A | Mantido. O canal inteiro é de desenvolvimento e fica escondido, e a QA do Marco B usa de novo. Um `#if DEBUG` deixaria a frase como velha no catálogo do Release |
| S3 | menor | Qualquer código do app emite um token | O mesmo que P9 |
| S4 | menor | O espaço de itens movidos para a Lixeira entra no registro já na limpeza; quando o canal Lixeira esvaziar, os mesmos bytes contam de novo | Anotado. Decidir antes da Etapa 8 |
| S5 | menor | Um item que o `PrivilegedRunner` move como root fica na Lixeira como root, e o `PermanentDeleteService` não tem privilégio para apagá-lo | Anotado para as Etapas 6 e 8 |
| S6 | menor | "Cleanup Complete" e o som de sucesso aparecem mesmo com nada removido | Anotado para a Etapa 5: separar "nada removido" e "parcial" |
| S7 | menor | Abrir o app depois de sair com a janela fechada pode não mostrar janela | Pendente de conferir com você (E1-07); a correção candidata é `.defaultLaunchBehavior(.presented)` |

### `simplify`

Aplicado:

- um só `refusal(forPackageAt:)` para `.app` e `.photoslibrary`, nos componentes do caminho e dentro da pasta; a busca dentro da pasta para no primeiro pacote protegido e compara a extensão com a mesma dobra de nomes do APFS (antes, `x.photoſlibrary` dentro de uma pasta passava);
- a busca de pacotes saiu do protocolo do inspetor, onde o falso só chamava o real;
- `storedURL` aceita o caminho do disco quando a chave inteira bate, sem dividir o caminho à mão;
- `GuardRule.covers` num `switch` só, sem o ramo que nunca rodava;
- `OSAScriptRunner` sem o `Result` montado e desmontado;
- `URL.plainPath` e `Sandbox.makeFolder`.

Pulado:

- o veredito liberado carregar o item normalizado, para os serviços não lerem o disco de novo: muda a API pública do veredito; anotado;
- ler o nome gravado dentro de `normalize()`: foi o que causou Q1;
- conferir os itens protegidos antes da guarda: muda o motivo que aparece;
- cache do `Info.plist` e chaves pré-calculadas nas regras: ganho pequeno;
- o gesto do diálogo como valor público e o fim da checagem de duração no token: ficam como segunda trava.

### Segurança

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| X1 | importante | A busca dentro da pasta pulava as subpastas que não conseguia ler, e liberava a pasta inteira | Corrigido. Conteúdo que não pode ser lido inteiro recusa a pasta com "The path could not be checked" (`refusesUnreadableContents`) |
| X2 | importante | `PrivilegedRunner`: entre a checagem da Lixeira e o `mv`, a `~/.Trash` ou o destino podiam virar um link, e o root gravaria o item em outra pasta | Corrigido. O item passa primeiro para uma pasta temporária criada pelo root em `/private/var/tmp`; depois o script entra na Lixeira com `cd -P`, confere com `pwd -P` e move com `mv -h -n` para um nome relativo. Se o segundo passo falhar, o item fica na pasta temporária e o relatório diz onde (`swappedTrashIsRefused`) |
| X3 | importante | Corrida entre o veredito e a ação: o `PermanentDeleteService` calculava todos os vereditos antes e apagava um por um; o `FinderTrash` confere o link no Swift, e o `as alias` do AppleScript resolve links depois | Corrigido no `PermanentDeleteService`, que confere cada item de novo logo antes de apagar (`checksAgainBeforeDeleting`). O `FinderTrash` ainda não está ligado no app; a etapa que ligar (Etapa 6) leva a checagem para dentro do script, logo antes do `delete` |
| X4 | menor | `confirmInAccessibleDialog()` cria um token sem diálogo | O mesmo que P9 |
| X5 | menor | Uma marca combinante logo depois da `/` juntava com ela: `hasPrefix`, `split` e `lastIndex` por caractere deixavam passar um nome dentro de uma pasta protegida | Corrigido. Os componentes e as comparações de caminho são por bytes (`combiningMarkAfterSlash`, `combiningMarkInsideProtectedItem`) |
| X6 | menor | O `dialogHold` não volta ao estado inicial, e uma segunda confirmação pelo diálogo na mesma folha não faz nada | Anotado. A folha fecha depois da confirmação |
| X7 | menor | Cancelar para o `osascript`, mas não o `sh` do root nem o pedido já enviado ao Finder; e escrever num pipe fechado mandava SIGPIPE ao app | O SIGPIPE foi corrigido com `F_SETNOSIGPIPE` no descritor. O cancelamento parcial fica anotado para as Etapas 6 e 13: o relatório precisa dizer que itens podem ter sido movidos |
| X8 | menor | Notas, Contatos, Calendários e Safari passam pela guarda | Fora da lista da seção 3.2. Anotado para decidir com você na especificação |

## Etapa 5 — Canal 01 · Lixo do Sistema

Revisão de 2026-12-14 sobre o diff desde `5dc14d3`, com a skill `code-review` nos dois eixos e uma revisão de segurança feita por um agente com o mesmo roteiro da Fase QA-A. Os achados bloqueantes e importantes foram corrigidos antes do commit.

### Segurança

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| X1 | bloqueante | A config local do repositório (`filter.<x>.clean`, `core.fsmonitor`, `include`) roda comandos já no `git status` da varredura e no `worktree remove`, com as permissões do app | Corrigido. A ligação do worktree é lida do disco (`.git`, `commondir`, `gitdir`), sem rodar o git. Config com `filter`, `include`, `includeIf`, `core.fsmonitor`, `core.hooksPath` ou `core.worktree` deixa o worktree como "não deu para verificar" e o git não roda. Todo git roda com `-c core.fsmonitor=false -c core.hooksPath=/dev/null`, sem a config global e a do sistema. A remoção confere tudo de novo (`riskyConfiguration`, nos dois módulos) |
| X2 | importante | Worktrees e simuladores saíam de vez sem o botão de segurar | Corrigido. Rotas que apagam de vez pedem a confirmação de segurar, conferida pela sessão antes de qualquer passo (`holdIsRequired`) |
| X3 | importante | Qualquer app com o identificador do Xcode, até um zip em Downloads, virava fonte de `git` e `simctl` | Corrigido. O `git` e o `simctl` só são usados se o executável for assinado pela Apple (`anchor apple`); o `simctl` roda direto, sem o `xcrun` |
| X4 | importante | `simctl delete unavailable` apagava todos os indisponíveis na hora, inclusive os que não estavam na varredura e os protegidos | Corrigido. Um item por simulador; cada um passa pela guarda, é conferido na lista atual e sai com `simctl delete <udid>` (`simulatorsAreChecked`) |
| X5 | menor | O item sem rota ia para a Lixeira (`?? .trash`) | Corrigido. A rota vem do próprio item da lista; sem item, o pedido é ignorado |
| X6 | menor | O caminho checado pela guarda podia não ser o que o git apaga (link, caixa, outro repositório) | Corrigido em parte. Link no lugar do worktree, outro repositório ou ligação trocada saem como "mudou depois da varredura" (`changedLink`). As retenções "em uso" e "usado recentemente" não são conferidas de novo na remoção; o git ainda recusa o worktree sujo. Anotado |
| X7 | menor | A comparação do AppleScript ignorava caixa e ligaduras | Corrigido. Compara os pontos de código (`id of`) |
| X8 | menor | Os processos herdavam o ambiente do app (`DEVELOPER_DIR`, `GIT_DIR`) | Corrigido. O executor monta o ambiente do zero: `PATH` fixo, `HOME`, `USER`, `LOGNAME` e `TMPDIR` |
| X9 | menor | A trava do `scripts/test.sh` não pegava comandos de remoção rodados por processo | Corrigido. Pega `worktree remove`, `simctl delete` e `Process(` fora do `CleanCore` e do executor |
| X10 | menor | Uma falha da exclusão permanente no meio do plano descarta o relatório dos passos anteriores | Anotado. Nenhum plano mistura exclusão permanente com outras rotas |

### Eixo padrões

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| P1 | importante | O `Scanners` dependia do `CleanCore`, que expõe os serviços de remoção (regra 3) | Corrigido. O executor de ferramentas virou o módulo `SystemTools`; o `Scanners` depende só dele e do `FileWalker` |
| P2 | importante | O código testado rodava o git com a config real do usuário (regra 2) | Corrigido com o X1 |
| P3 | importante | O `core.fsmonitor` podia escrever em `.git` durante a varredura (regra 3) | Corrigido com o X1 |
| P4 | importante | Mensagens em inglês fixas chegavam à tela pelo `.failed(String)` | Corrigido. Casos próprios no resultado: faltam as ferramentas, mudou depois da varredura, parado no meio |
| P5 | importante | O executor só mandava SIGTERM e podia ficar preso lendo o pipe | Corrigido. SIGKILL 2 s depois, e a leitura dos pipes tem prazo depois que o processo sai |
| P6 | menor | `Binding(get:set:)` no inspetor do canal | Mantido. A ligação separa o "escondido porque a janela é estreita" da preferência do usuário; foi a correção do E5-22 |
| P7 | menor | Ordenação e soma de toda a árvore dentro do `body` | Corrigido. O modelo guarda os avisos já ordenados e o total achado |
| P8 | menor | I/O síncrono das listagens no pool cooperativo | Anotado. A busca de projetos confere o cancelamento a cada pasta |
| P9 | menor | Rotas de administrador e do Finder, e `isPrerequisite`, só usadas em testes | Mantido. Entram em uso na Etapa 6, a seguinte |
| P10 | menor | Código repetido: tratamento de erro dos scripts, aviso de progresso, montagem do contexto no `walker-bench` | Corrigido. Os executores falsos dos dois alvos de teste continuam separados |
| P11 | menor | `JunkItem.Removal` espelha `CleanupStep.Route`; `policy` e os locais do Xcode andam juntos | Anotado. O espelho mantém o `Scanners` sem depender do `CleanCore` |
| P12 | menor | `if` repetido na tela final; nomes `GitEnvironment.readOnly` e `interruptedBy` | Corrigido |

### Eixo especificação

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| S1 | importante | O item dos simuladores era a pasta `Devices` inteira, e sem rota iria para a Lixeira | Corrigido com o X4 e o X5 |
| S2 | menor | Os itens não se expandem em subpastas ("pasta por pasta") | Anotado. A categoria se expande em itens; descer dentro de um cache fica para quando houver pedido |
| S3 | menor | A barra lateral não vira só ícones (S1 da QA-A) | Decidido: o macOS recolhe a barra lateral inteira, e o app segue o comportamento nativo (nota 5 da Etapa 5 em `docs/QA.md`) |
| S4 | menor | "Sem processo rodando dentro" só olhava a pasta de trabalho | Corrigido. Conta também o executável |
| S5 | menor | A medição de ≤ 5 s não estava registrada | Registrada em E5-21 |
| S6 | menor | Extras: `.mpkg`, `tvOS DeviceSupport`, casamento por fabricante, subtítulo com a duração | Mantido. `isCheckedByDefault`, sem uso, saiu |
| S7 | menor | `main` e `master` eram testados mesmo com `origin/HEAD` apontando outro branch | Corrigido. Com `origin/HEAD`, só ele e o branch local de mesmo nome |
| S8 | menor | A pergunta e o resumo final contavam worktrees e simuladores como Lixeira | Corrigido. A confirmação e a tela final separam o que vai para a Lixeira do que sai de vez |
| S9 | menor | "Parados há mais de 24 h" não via arquivos ignorados mexidos | Corrigido em parte. Conta também a data dos itens do primeiro nível do worktree |

---

## Etapa 6 — Inventário de apps, canal 05 · Restos e canal 04 · Desinstalador

Revisão feita depois do commit `f9f6418`, em 2026-12-15, com a skill `code-review` (Padrões e Spec em paralelo) e uma revisão de segurança, porque a etapa remove apps e pede senha.

### Segurança

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| E1 | importante | Duas cópias do mesmo app, ou um app que imita o bundle ID de outro, levavam os restos como se fossem só de uma cópia, marcados | Corrigido. O casamento junta todos os donos do mesmo ID; com mais de um, o item vem compartilhado e desmarcado (`duplicateIdentifiersShareData`) |
| E2 | importante | `SMPrivilegedExecutables` valia como bundle ID em qualquer pasta | Corrigido. Só vale em `LaunchDaemons` e `PrivilegedHelperTools` |
| E3 | menor | Prefixo com dois componentes (`com.foo`) casava `com.foo.*` de todo o fabricante | Corrigido. O prefixo exige 3 componentes |
| E4 | importante | Processos auxiliares dentro do `.app` (itens de início, helpers) não contavam como o app aberto | Corrigido. `running` compara o caminho e tudo que está dentro do pacote |
| E5 | importante | O plug-in com prefixo do ID do app vem marcado, mesmo podendo ser de outro produto do fabricante | Mantido. A especificação manda plug-ins e métodos de entrada irem junto com o app; vão para a Lixeira |
| E6 | importante | A equipe da assinatura não é validada contra uma âncora (`SecStaticCodeCheckValidity` sem requisito) | Corrigido. A validação exige `anchor apple generic`; assinatura própria ou ad hoc não tem equipe |
| E7 | importante | A detecção de apps de segurança só vê fabricante conhecido e extensão de Endpoint Security | Corrigido. Entitlement de `NetworkExtension` ou assinatura ilegível numa `.systemextension` contam como segurança |
| E8 | menor | Nada é conferido de novo entre a varredura e a remoção (app trocado, reaberto durante a confirmação) | Aberto |
| E9 | menor | `Program` de LaunchAgent não é normalizado (`..`) antes do `hasPrefix` | Aberto. Como a guarda confere cada caminho, o dano é só um casamento a mais |
| E10 | menor | Nome igual a pasta da Apple (app chamado "Dock") casa `Application Support/Dock` | Aberto. Vem desmarcado e vai para a Lixeira |
| E11 | menor | Backups do Dock: só 10, sem restauração; falha ao gravar o plist ou `killall` sem aviso; caixa e firmlinks | Aberto |
| E12 | menor | Apps em volumes desmontados ou depois do prazo do Spotlight (3 s) contam como órfãos | Mantido. Restos nunca vêm marcados |

### Eixo padrões

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| P1 | bloqueante | `SpotlightGatherer` não era guardado: o observador e o prazo capturavam `self` fraco, o objeto sumia e a continuação nunca retomava (varredura presa com disco externo montado) | Corrigido. A tarefa do prazo segura `self` até terminar |
| P2 | importante | `DockTiles.removeTiles` rodava E/S bloqueante no ator principal | Corrigido com `@concurrent` |
| P3 | importante | O laço de espera do fechamento virava espera ocupada ao cancelar a tarefa | Corrigido. Sai no cancelamento |
| P4 | importante | `AppIconCache` renderiza ícones (E/S) dentro do ator | Corrigido com `@concurrent` |
| P5 | importante | `AppServices.init(bundle:)` ignora o parâmetro para o identificador | Corrigido |
| P6 | importante | Sem testes de `SpotlightApps` e dos modelos | Mantido como menor: o Spotlight só roda com disco externo gravável e entra na QA manual; `UninstallSteps` é coberto por `DockTilesTests` |
| P7 | menor | `DockTiles` apaga os backups velhos sem passar pelo serviço de remoção | Mantido. É a pasta do próprio app; a trava do `scripts/test.sh` não pega |
| P8 | menor | Inventário e assinaturas refeitos em cada canal, sem cache; `LibraryLocation` com vários `switch` paralelos; `SelectionEntry` de `Leftover` montado em dois modelos; divisão da lista na mão | Anotado |

### Eixo especificação

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| S1 | importante | Group Containers compartilhados só têm o rótulo; marcar um não avisa | Corrigido. A confirmação do Desinstalador traz a exceção "Alguns itens são compartilhados…" |
| S2 | importante | `com.foo.Foo.Pro` sem o `Foo Pro` instalado vai para o `Foo`, desmarcado, e some dos órfãos | Mantido. Desmarcado, pelo nome, vai para a Lixeira |
| S3 | importante | `AppIcon.icon` custa cerca de 30 MB e estoura a meta de 80 MB (E6-18) | Corrigido em parte. O ícone não era a causa (72 MB com e sem ele); a retenção entre canais foi cortada com `release()` (ver `docs/MEDICOES.md`) |
| S4 | menor | O aviso de fechar o app aparecia mesmo com o `.app` desmarcado | Corrigido. Só pede se o `.app` está marcado |
| S5 | menor | Origem "instalador" só por falta de permissão de escrita; nome do grupo de órfãos tirado do bundle ID; busca no Desinstalador fora da especificação | Anotado |
| S6 | menor | Se o `.app` sai mas a etapa de `/Library` falha, os restos somem da lista sem ir embora do disco | Mantido. Os restos reaparecem em Restos (canal 05) na próxima varredura, desmarcados |

---

## Etapa 7 — Canal 00 · Início e núcleo do monitor

Revisão feita por mim sobre o diff da etapa, nos dois eixos. Nenhuma operação de remoção nova: o Início reaproveita a limpeza do canal 01. `security-review` dispensada.

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| R1 | importante | Os medidores mostravam o título duas vezes (rótulo do `Gauge` não era escondido) | Corrigido |
| R2 | menor | A leitura do disco repete a de `DiskMeterView` | Anotado. Sai quando o monitor de disco entrar no `SystemMonitor` (Etapa 10) |
| R3 | menor | A barra do disco tem três faixas, não as quatro da especificação (Pessoal, Apps, Sistema) | Anotado como decisão em aberto na nota 1 da Etapa 7 em `docs/QA.md` |
| R4 | menor | Limpar no Início só age no canal 01; restos de apps ficam em Revisar | Mantido: os restos nunca vêm marcados |
| R5 | menor | A primeira amostra de CPU vem sem valor (precisa de duas leituras) e a barra mostra 0 | Mantido; o texto mostra "—" |

---

## Etapa 8 — Canais 06 · Lixeira e 03 · Grandes e Antigos

Revisão com a skill `code-review` (Padrões e Spec em paralelo) e com a `security-review`, porque Esvaziar apaga de vez.

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| T1 | importante | `TrashModel.scan()` ignorava a chamada se já havia varredura; a releitura depois de esvaziar podia se perder e a lista mostrar itens já apagados | Corrigido. Cancela a varredura anterior e descarta resultado de geração velha |
| T2 | menor | Erros do `TrashScanner` fora de permissão viram "Lixeira vazia"; falha em Grandes vira "Nenhum arquivo grande" | Anotado. Seguro: o botão Esvaziar fica desligado com a lista vazia. Estado de erro entra com a Etapa 9 |
| T3 | menor | Sem teste de `TrashModel.startCleanup` nem de `ScanVolume.available()` (E8-14, E8-10) | Anotado. O modelo está no alvo do app; cobertura vem do manual e da `security-review` |
| T4 | menor | Fora da especificação: `bundle`, `framework`, `plugin`, `kext` excluídos junto com `.app`; `sparseimage`, `sparsebundle`, `img`, `cdr` como imagem de disco | Mantido: são pacotes de sistema que o usuário não deve apagar solto |
| T5 | menor | Duplicação entre `TrashModel` e `LargeFilesModel` (varredura, limpeza, barra de ferramentas) e `ScanVolume` da pasta pessoal montado 3 vezes | Anotado para a próxima limpeza de estrutura |
| T6 | menor | Data na Lixeira cai para a modificação quando falta `addedToDirectoryDate` | Mantido |
| T7 | segurança | Nenhum achado. Esvaziar passa pelo `DeletionConfirmation` (URLs exatas, uso único, 120 s, 1500 ms de segurar) e pelo `isEligible(.trashContents)` (só filhos diretos da Lixeira do usuário ou `/.Trashes/<uid>`). Links simbólicos são julgados como link, não pelo alvo | Fechado |

## Etapa 9 — Canal 02 · Space Lens

Revisão com a skill `code-review` (Padrões e Spec em paralelo), com o eixo de segurança da remoção junto do de Spec.

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| L1 | bloqueante | Em outro disco (backup de um Mac antigo), `System` e Mail, Mensagens e Chaves de `Users/*` podiam ir para a Lixeira | Corrigido na guarda, com testes. A primeira correção deixava passar `Containers` e `Group Containers`; agora a regra de outro disco usa a mesma lista da pasta pessoal |
| L2 | importante | `~/Library/Messages` ou `Mail` como link simbólico: o destino não era protegido | Corrigido na guarda, com teste |
| L3 | importante | Item trocado por outro de mesmo nome (ou outro cartão com o mesmo nome) era removido | Corrigido em parte. A identidade é guardada ao marcar e conferida no Remover, e item de outro volume não é marcado. Fica a troca no mesmo volume entre a varredura e a marcação (vai para a Lixeira, recuperável) |
| L4 | importante | Clicar no arco de um pacote abria um mapa vazio | Corrigido, com teste |
| L5 | importante | Proteger com P não atualizava o cadeado, e a guarda rodava `realpath` no corpo da view | Corrigido. Os bloqueados são calculados quando o mapa muda |
| L6 | menor | Pasta sem permissão e de tamanho zero sumia do mapa | Corrigido |
| L7 | menor | Aumentar Contraste não mudava os anéis | Corrigido |
| L8 | menor | A especificação 3.3 diz que o item protegido some das varreduras; no Space Lens ele aparece com cadeado | Mantido: o mapa mede o espaço, e tirar o item mudaria os totais |
| L9 | menor | `SpaceTree.remove` escreve no armazenamento compartilhado de uma `struct` `@unchecked Sendable` | Anotado. Só a thread principal chama, depois da varredura |
| L10 | menor | `map(at:)` ordena todos os filhos na thread principal | Anotado para a Fase QA-B |
| L11 | menor | Duplicação com Grandes (barra de ferramentas, subtítulo, nome do disco) e o caminho como `[String]` | Anotado junto com T5 |
| L12 | menor | T2 da Etapa 8 (estado de erro): o Space Lens tem; Lixeira e Grandes continuam sem | Anotado para a Fase QA-B |
| L13 | segurança | `security-review` de `main..HEAD`, depois das correções na guarda | Nenhum achado alto ou médio |

## Fase QA-B — Validação da limpeza

Revisão do marco inteiro (`git diff 5dc14d3..main`), feita por um subagente só de leitura, mais os achados deixados para esta fase.

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| B1 | importante | Grandes e Antigos não aplicava a guarda nem os itens protegidos na varredura: o item protegido com P voltava | Corrigido. A varredura filtra por `RemovalPolicy.screen` |
| B2 | importante | Proteger o `.app` no Desinstalador só tirava a linha; os restos marcados ainda podiam ir para a Lixeira | Corrigido. O app protegido sai da lista com os restos, e item protegido não volta ao reselecionar |
| B3 | menor | Grandes tirava da lista itens cuja proteção não foi salva | Corrigido |
| L10 | menor | `map(at:)` ordena os filhos na thread principal | Fechado sem mudança: 3,6 ms com 100 mil filhos |
| L12 | menor | Lixeira e Grandes sem estado de erro | Corrigido |
| B4 | menor | O primeiro acesso ao Início depois do canal 01 varre de novo e perde a marcação | Anotado |
| B5 | menor | "Pode já estar na Lixeira" também aparece para `simctl` e `git worktree`, que apagam de vez | Anotado |
| B6 | menor | Falha ao listar simuladores aparece como "mudou depois da varredura" | Anotado |
| B7 | menor | API pública sem uso fora do `CleanCore` (`FinderTrash`, `PrivilegedRunner`, `TrashService`, `PermanentDeleteService`) | Anotado |
| B8 | menor | Duplicação: tela do Lixo no Início, subtítulo com a duração, soma saturada e `realpath` | Anotado junto com T5 e L11 |

## Etapa 10 — Canal 11 · Discos

Revisão por um subagente só de leitura, nos eixos de segurança, especificação e padrões.

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| D0 | bloqueante | Achado pelo teste com imagem real: um `._` já removido pelo macOS derrubava a limpeza inteira | Corrigido, com teste |
| D1 | No teste de 1 hora, 21 minutos com cerca de 1,8% de CPU só na barra de menus | menor | Fechado: o painel aberto gasta 1,7%, por ler o sistema a cada 2 s; fechado, 0,0% |
| D2 | O item do inspetor no menu Visualizar não acompanha o estado: mostra "Show Inspector" com o inspetor visível ou "Hide Inspector" com ele escondido. ⌃⌘I funciona | menor | Aberto |
| D2 | importante | Outro disco montado no mesmo caminho podia ter o lixo apagado | Corrigido. A identidade do volume vai no tipo da exclusão e é conferida item a item |
| D3 | importante | Aceitava a Lixeira de outros usuários e seguia um `.Trashes` que é link | Corrigido, com testes |
| D4 | importante | Uma atualização durante a ejeção varria o disco de novo e o segurava | Corrigido |
| D5 | importante | O próprio MacClean podia aparecer como quem segura o disco | Corrigido |
| D6 | importante | Um `.Trashes/<uid>` estranho derrubava a varredura do disco | Corrigido |
| D7 | importante | A lista de discos era lida na thread principal | Corrigido no canal Discos. O seletor de disco não lê mais a raiz dos discos |
| D8 | menor | Ejetar leva as outras partições do mesmo disco, sem avisar | Anotado |
| D9 | menor | A espera de 10 s pode vencer com o app ainda perguntando se salva | Anotado |
| D10 | menor | Item já removido conta no espaço liberado | Anotado |
| D11 | menor | Falha na limpeza não atualizava a lista | Corrigido |
| D12 | menor | O medidor do disco não tinha nome para o VoiceOver | Corrigido |

A ejeção usa `FileManager.unmountVolume`, que usa o `DiskArbitration` por baixo.

## Etapa 11 — Canal 08 · Arquivos Duplicados e Fotos parecidas

Revisão por um subagente só de leitura, com prioridade para perda de dados.

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| C1 | bloqueante | Uma nova varredura marcava de novo as cópias que o usuário tinha desmarcado | Corrigido. A marcação é guardada por modo e sobrevive à nova varredura |
| C2 | importante | A cópia que fica era conferida antes da confirmação, e não na hora de remover | Corrigido. O plano confere cada item quando a limpeza começa, com teste |
| C3 | importante | Arquivos dentro de pacotes fora da lista fixa (como `.dSYM`) eram oferecidos | Corrigido. As pastas acima são consultadas pelo sistema, com teste |
| C4 | importante | Fotos parecidas sem pré-visualização | Corrigido. Quick Look por duplo clique e menu |
| C5 | menor | A miniatura podia aparecer ao lado da marcação de outra foto | Corrigido |
| C6 | menor | O filtro por tipo olhava só a cópia que fica, e `zip` contava como instalador | Corrigido |
| C7 | menor | O piso de tamanho era aplicado depois de coletar todos os arquivos | Corrigido |
| C8 | menor | "Sem mudança" não compara o `ctime` | Mantido: etiquetas e o Spotlight mudam o `ctime` sem mudar o conteúdo |
| C9 | menor | A "pasta de origem" da especificação não tem regra | Anotado como decisão em aberto |
| C10 | menor | Fotos parecidas comparam com um representante por grupo, em O(n·g), sem medição com 10 mil fotos | Anotado para a Fase QA-C |
| C11 | menor | Leitura e decodificação bloqueiam threads do pool cooperativo | Anotado para a Fase QA-C |
| C12 | menor | `.venv` nunca entra, mesmo com as dependências ligadas | Anotado |
| C13 | segurança | Com a Lixeira adicionada como pasta, a cópia que fica podia ser a que está na Lixeira | Corrigido depois do merge, com teste |

Passagem de segurança feita por mim depois do merge, sobre o diff da etapa: a remoção passa pela `RemovalPolicy`, a leitura usa `O_NOFOLLOW`, o mesmo inode não vira par e arquivo não baixado do iCloud fica de fora. A skill `security-review` não foi usada. Um único achado, o C13.

## Etapa 12 — Canal 09 · Itens de Início

Revisão por um subagente só de leitura, com prioridade para segurança e perda de dados.

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| I1 | bloqueante | Proteger um item desligado o deixava desligado sem volta | Corrigido. Só dá para proteger item ligado |
| I2 | importante | Falha no `bootstrap` perdia o registro de que o item estava carregado | Corrigido. O arquivo volta para a pasta guardada, com teste |
| I3 | importante | O mesmo `Label` em duas pastas descarregava o serviço do outro | Corrigido. Só conta como carregado se o `path` do `launchctl print` for o arquivo, com teste |
| I4 | importante | Lixeira com senha descarregava e movia em passos independentes | Corrigido. Um comando encadeado, que recarrega se a movida falhar |
| I5 | menor | `.plist` ilegível desligava sem descarregar | Corrigido. A chave fica desativada |
| I6 | menor | A pasta dos itens desligados em `/Library` não estava na guarda | Corrigido |
| I7 | menor | O script não conferia `/Library/Application Support` | Corrigido |
| I8 | menor | O lado com senha não recusava rótulos da Apple | Corrigido |
| I9 | menor | Uma varredura antiga podia sobrescrever a lista nova | Corrigido |
| I10 | menor | Alerta vazio quando o script não respondia | Corrigido |
| I11 | menor | Lixeira oferecida para daemon órfão; órfão desligado precisa ser religado antes | Daemon tirado. O órfão desligado fica anotado |
| I12 | menor | Sem registro sobre o `SMAppService` | Anotado abaixo |

Não há API pública para listar os Itens de Início do `SMAppService`, e o `sfltool dumpbtm` pede administrador. Fica só o botão que abre os Ajustes do Sistema, e o tipo "Item de Início" não aparece na lista.

A skill `security-review` não foi usada: a segurança foi a prioridade desta revisão.

## Etapa 13 — Canal 10 · Revisão do Mac e Privacidade

Revisão por um subagente só de leitura, com prioridade para perda de dados e comandos como root.

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| R1 | importante | Histórico do Firefox sobrava nas tabelas de metadados, buscas, downloads e ícones | Corrigido. Tabelas apagadas e `favicons.sqlite` vai para a Lixeira |
| R2 | importante | Firefox Developer Edition ou Nightly aberto não era percebido | Corrigido |
| R3 | importante | O teste dos favoritos usava um esquema de brinquedo | Corrigido com colunas, palavras-chave e anotações. O banco de um Firefox de verdade fica com você |
| R4 | menor | Um arquivo que sumiu depois da varredura fazia a limpeza falhar no meio | Corrigido |
| R5 | menor | Páginas de palavra-chave dependiam só do `foreign_count` | Corrigido |
| R6 | menor | Falha no `VACUUM` aparecia como falha da limpeza | Corrigido |
| R7 | importante | O botão de segurar dos snapshots era conferido fora do executor com senha | Corrigido. O executor deixou de ser público |
| R8 | importante | Apagar por data atingia snapshots de outros discos, e a falha da listagem virava sucesso | Corrigido com `deletelocalsnapshots /` |
| R9 | importante | O aviso de Acesso Total ao Disco do Safari não aparecia | Corrigido |
| R10 | importante | Refazer o banco de fontes não avisava o efeito | Corrigido na nota da tarefa |
| R11 | menor | As tarefas com senha ficam em andamento juntas e terminam juntas | Aceito: é um pedido de senha só |
| R12 | menor | Rodar de novo os snapshots desmarcava as outras tarefas | Corrigido |
| R13 | menor | "Nada vem marcado" continuava na tela depois de marcar | Corrigido o texto |

Os perfis do Safari não são separados: só o padrão é limpo. O "Abrir com" usa `lsregister -gc -f -r`, porque o macOS 27 não tem mais o `-kill`.

A skill `security-review` não foi usada: a segurança foi prioridade desta revisão.

## Etapa 14 — Canal 07 · Atualizador de apps

Revisão por um subagente só de leitura, com prioridade para a segurança da instalação.

| # | Gravidade | Achado | Decisão |
|---|---|---|---|
| U1 | importante | Um pacote antigo passava se só um dos dois números de versão fosse maior | Corrigido. Nenhum pode ser menor |
| U2 | importante | "Atualizar Tudo" instalava uma versão ignorada no meio da rodada | Corrigido |
| U3 | importante | Nenhum teste ligava o appcast ao instalador nem usava o verificador real | Corrigido com dois testes. DMG e a volta atrás da troca seguem sem teste |
| U4 | menor | Sem equipe dos dois lados, a comparação passava | Corrigido. Sem equipe, só app da Apple |
| U5 | menor | Download sem limite de tempo nem de tamanho | Corrigido |
| U6 | menor | App com chave do Sparkle podia ser atualizado pelo Homebrew, sem EdDSA | Corrigido |
| U7 | menor | O cask é casado pelo nome do `.app` | Aceito. O bundle ID é conferido antes de instalar |
| U8 | menor | Podia instalar uma versão só para Intel | Corrigido |
| U9 | menor | DMG com licença falhava sem saída | Corrigido com "Abrir o Site" |
| U10 | menor | A troca não é atômica | A mensagem agora aponta a Lixeira |
| U11 | menor | Um auxiliar aberto dentro do app não era percebido | Corrigido |

Decisões:

1. O app de teste não é notarizado, então o Gatekeeper é substituído nos testes. No app ele roda com `spctl --assess`.
2. App sem equipe de desenvolvedor (assinatura própria ou ad hoc) não é atualizado por aqui.
3. O alerta de atualizações na barra de menus fica para a Etapa 16.

## Fase QA-C — Marco C inteiro

`security-review` sobre o diff `688972d..main`: nenhuma vulnerabilidade de alta confiança. Observação não confirmada: `ditto` e `hdiutil` abrem o download antes da conferência de assinatura, e alguns pacotes não têm soma.

`code-review` nos eixos de padrões e de spec, com a passada de simplificação junto.

| # | Achado | Decisão |
|---|---|---|
| Q1 | A segurança da remoção de duplicados vivia no app, sem teste | Corrigido: `DuplicateRemoval` em Scanners, com teste |
| Q2 | Itens de Início reconheciam a Apple só pelo prefixo | Corrigido: a mesma regra dos apps |
| Q3 | Conferência de itens alterados era quadrática | Corrigido |
| Q4 | Cask instalado pelo Homebrew seria trocado por fora | Corrigido: só oferece o site |
| Q5 | Falha na consulta do Homebrew repetia a cada vez | Corrigido |
| Q6 | Sem tecla P nas Fotos parecidas | Corrigido. ⏳ com você: conferir no teclado |
| Q7 | O cache do Homebrew era gravado dentro de Scanners | Corrigido: a gravação foi para CleanCore |
| Q8 | Atualizador e Revisão não têm o inspetor com o botão principal (§4.2) | Aberto: depende da decisão de janela da Etapa 15 |
| Q9 | A limpeza de privacidade não mostra tamanho nem tela de conclusão (§4.3) | Corrigido |
| Q10 | Notas de versão embutidas no appcast e as do Homebrew não aparecem | Corrigido no appcast. O catálogo do Homebrew não traz notas |
| Q11 | O seletor de disco não lista todos os volumes do canal Discos (§11) | Corrigido |
| Q12 | Repetições apontadas: visibilidade pela política, fila com limite, `lstat`, miniaturas, `zip` dos tipos de privacidade | Aberto, para o ajuste antes da auditoria |
| Q13 | Dois testes do verificador de assinatura leem `/Applications` e `/System/Applications` | Aceito: só leitura, e não há outra assinatura real para comparar |

## Etapa 15 — Agente na barra de menus

Três revisões sobre `git diff main`: padrões, especificação e segurança. A segurança não achou desvio da guarda nem do botão de segurar.

| # | Achado | Gravidade | O que foi feito |
|---|---|---|---|
| M1 | "Limpar lixo" com simulador marcado mostrava o botão "Esvaziar a Lixeira" | importante | O título vem da ação |
| M2 | A lista de apps reordenava a cada 2 s e o "Encerrar" podia atingir outro app | importante | A ordem fica parada com o ponteiro sobre a lista |
| M3 | Confirmação continuava aberta depois de fechar o painel | importante | Descartada ao fechar |
| M4 | Os modelos da janela sobreviviam ao fechamento | importante | Descartados quando não há operação em andamento |
| M5 | O aviso da memória inativa escondia os avisos seguintes | importante | Limpo quando outra ação começa |
| M6 | Sem serviços de limpeza, o painel dizia que a Lixeira estava vazia | menor | Aviso próprio |
| M7 | A janela ficava desatualizada depois de limpar pelo painel | menor | Lixo e Lixeira são varridos de novo |
| M8 | Reinício do contador de rede aparecia como pico de 4 GB | menor | Diferença implausível é descartada |
| M9 | A tela de limpeza dependia só do teclado para sair | menor | Segurar o clique por 3 s também sai |
| M10 | Linhas do painel e ícone sem informação para o VoiceOver | menor | `LabeledContent` e valor de acessibilidade |
| M11 | Marco alcançado não aparecia | menor | Aparece no painel |
| M12 | Padrões vazios no `MonitorReading` | menor | Removidos |
| M13 | Painel e janela podem pedir senha ou limpar ao mesmo tempo | menor | Aberto; cada item é conferido de novo na remoção |
| M14 | ⌘0 a ⌘9 ativos com os Ajustes em foco | menor | Aberto |
| M15 | O Início lê bateria e GPU sem mostrar | menor | Aberto |
| M16 | Testes de `KeepAwake` esperam tempo real | menor | Aberto |
| M17 | Só apps com ícone no Dock entram na lista de memória | menor | Mantido: "Encerrar" é o do Dock |
| M18 | Seleção e inspetor salvos pela cena antiga não migram; "%lld cores" sem plural; núcleos lidos na view; sem `LSUIElement` o Dock pode piscar no login | menor | Aberto |
| M19 | Painel fechado não guarda resumo nenhum ("Fechado, mantém só um resumo leve") | menor | Lido como: nada é amostrado com o painel fechado, o que atende a meta de CPU |
| M20 | O fim de uma observação cancelada podia apagar os dados da nova | menor | A observação não apaga mais nada; o fechamento do painel apaga |
| M21 | `services` passa por vários métodos do painel e é lido pelo controlador da janela | menor | Aberto |

## Etapa 16 — Varredura agendada, limpeza automática e alertas

Duas revisões sobre `git diff main`: padrões com especificação, e segurança. Nenhum achado bloqueante.

Decisões:

- A limpeza automática só manda para a Lixeira. Apagar de vez exige segurar o botão, e não há quem segure.
- Entram só os caches de apps instalados e fechados e os caches de ferramentas de IA. Caches sem dono identificado e caches de desenvolvimento ficam, porque não dá para verificar se estão em uso.
- A notificação abre o Início, que varre de novo. O resultado da varredura em segundo plano não é guardado, para não segurar memória.

| # | Achado | Gravidade | O que foi feito |
|---|---|---|---|
| S1 | Cache sem dono identificado (brew, pip, Playwright) podia ir para a Lixeira | importante | Exige um app instalado como dono |
| S2 | App aberto durante a medição perdia o cache | importante | Os apps abertos são conferidos de novo antes de remover |
| S3 | As condições eram vistas só antes da medição, sem olhar a varredura do painel | importante | Conferidas de novo antes de remover |
| S4 | A limpeza automática revarria os git worktrees | menor | Só os caches são listados |
| S5 | Clicar na notificação revarria o Início com uma limpeza pendente | importante | Não revarre com operação em andamento |
| S6 | Notificação de limpeza ignorava o mínimo | menor | Segue o mínimo; o relatório fica em Ajustes |
| S7 | Limpeza sem nada removido apagava o relatório anterior | menor | Só salva com itens |
| S8 | A varredura de um disco continuava durante a ejeção | menor | Cancelada ao ejetar |
| S9 | A limpeza automática é invisível para a janela e o painel, que podem limpar ao mesmo tempo | menor | Aberto; cada item é conferido de novo na remoção |
| S10 | Sair no meio da limpeza deixa itens na Lixeira sem relatório | menor | Aberto |
| S11 | Sem rede, o alerta de atualizações do dia é perdido | menor | Aberto |
| S12 | Não há conferência de arquivos abertos nos caches | menor | Aberto |

## Fase QA-D — Validação do segundo plano

| # | Achado | Gravidade | O que foi feito |
|---|---|---|---|
| D1 | No teste de 1 hora, 21 minutos com cerca de 1,8% de CPU só na barra de menus | menor | Fechado: o painel aberto gasta 1,7%, por ler o sistema a cada 2 s; fechado, 0,0% |
| D2 | O item do inspetor no menu Visualizar não acompanha o estado: mostra "Show Inspector" com o inspetor visível ou "Hide Inspector" com ele escondido. ⌃⌘I funciona | menor | Aberto |

## Etapa 17 — Ajustes completos, Boas-vindas e Diagnóstico

Duas revisões sobre `git diff main`: padrões e especificação. Nenhum achado bloqueante. A etapa não remove, move nem pede senha, por isso não houve `security-review`.

| # | Achado | Gravidade | O que foi feito |
|---|---|---|---|
| A1 | Ocultar o agente deixaria o app sem Dock e sem ícone, inclusive ao arrastar o ícone para fora | importante | Sem agente, o app continua no Dock; a reação mora na cena, e não na aba Geral. O arraste do ícone para fora não foi testado |
| A2 | Remover proteção durante uma varredura trocava os modelos com tarefas em andamento, e durante uma limpeza nunca refazia os resultados | importante | A recarga espera o app ficar parado |
| A3 | Mudar as pastas durante uma limpeza, ou fora do canal no meio de uma varredura, deixava Cópias com resultados antigos | importante | Cópias compara o que varreu com o que está nos Ajustes |
| A4 | Faltavam as medições da etapa | importante | Anotadas em `MEDICOES.md` |
| A5 | Início, Discos, Atualizador e Revisão apareciam como "never"; varreduras com falha contavam como feitas | menor | Registradas só quando dão certo |
| A6 | Item de Início sem registro aparecia como "Desconhecido" e não tinha correção no diagnóstico | menor | Aparece como não solicitado, e o aviso de aprovação tem "Corrigir" |
| A7 | Avisos do diagnóstico mostravam a finalidade da permissão, e não o problema | menor | Texto do problema |
| A8 | Totais e permissões só atualizavam ao ativar o app | menor | Atualizam também quando a janela vira a principal |
| A9 | Textos errados com o agente oculto e "Space / Return" sem tradução | menor | Corrigidos |
| A10 | `aeDesc` usado sem manter o descritor vivo | menor | `withExtendedLifetime` |
| A11 | `ScanLog.record` espalhado pelos modelos, lista de pastas repetida nos Ajustes e no menu de Cópias, símbolos de atalho fixos em Sobre, dois tipos por arquivo | menor | Aberto |
| A12 | Recarregar depois de remover proteção perde as marcações da lista | menor | Aberto |
| A13 | A recarga adiada podia sobreviver ao fechamento e deixar a janela vazia | importante | Descartada ao fechar e consumida antes de criar a janela. O caso com a varredura ainda em andamento não foi reproduzido |
| A14 | Mostrar o agente de novo não tirava o app do Dock depois de fechar os Ajustes | menor | Reavaliado quando uma janela fecha |

Anterior à etapa, para o ajuste de memória: a cena `Settings` do SwiftUI segura cerca de 14 MB depois de fechada.


## Etapa 18 — Auditoria final e Fase QA-E

Revisão de 2026-12-21 dos caminhos de remoção (tabela em `docs/QA.md`, E18-02) e da acessibilidade de movimento. A revisão de código do projeto inteiro com `code-review` e `simplify` não rodou nesta rodada.

| # | Gravidade | Achado | O que foi feito |
|---|---|---|---|
| F1 | menor | `releasesWhenTheTimeEnds` falhava com a suíte inteira rodando em paralelo: esperava 200 ms por um prazo de 20 ms | Corrigido: espera até 5 s, em passos de 20 ms |
| F2 | menor | `DiskUsageBar` e a dica do `ScreenCleaner` animavam com Reduzir Movimento ligado | Corrigido: sem animação quando a opção está ligada |
| F3 | importante | Memória só na barra de menus: 53 MB, meta 30 MB (E18-05) | Aberto: medições anteriores apontam a cena `Settings` (cerca de 14 MB) e o `malloc` que retém páginas da varredura do Início; a causa não foi isolada nesta rodada. A decisão da seção 12, item 4, é sua |
| F4 | importante | Memória com a janela aberta depois de passar por todos os canais: 103 MB, meta 80 MB (QAD-09) | Aberto: o `malloc` guarda páginas liberadas das varreduras; precisa de decisão entre ajustar ou subir a meta |

Nenhum caminho de remoção sem guarda foi encontrado.

## Etapa 19 — Caches do Electron

Revisão manual do diff em 2026-12-22, nos eixos padrões e especificação. A skill `code-review` não rodou. A etapa não muda como algo é removido, por isso não houve `security-review`.

| # | Gravidade | Achado | O que foi feito |
|---|---|---|---|
| G1 | menor | A lista mostra só o nome da pasta: com mais de um app, há linhas `Cache` ou `GPUCache` iguais, diferenciadas apenas quando o app está aberto. Já acontecia com `Cache` | Aberto |
| G2 | menor | O VS Code tem `Code Cache` em disco, e o plano não a inclui | Corrigido: incluída a pedido do usuário |
