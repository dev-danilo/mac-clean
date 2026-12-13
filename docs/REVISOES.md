# Revisões de código

Achados das revisões de código de cada etapa e de cada fase de QA, como manda o ciclo de `docs/PLANO-DE-IMPLEMENTACAO.md`.

Gravidade:

- **bloqueante:** erro, risco de perda de dados, falha de segurança ou meta descumprida;
- **importante:** corrigido antes do commit;
- **menor:** fica anotado e entra na fase de QA seguinte.

---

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
| P13 | menor | A soma com teto se repete em `CleanupPlan`, `SelectionTree` e `SpaceLedger`, e `RemovalReport` usa `partialValue`. O teste repete o `guard case .finished` | Anotado para a Fase QA-A |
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
