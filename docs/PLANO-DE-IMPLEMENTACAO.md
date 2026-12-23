# Plano de implementação

Este plano implementa a especificação de `docs/FUNCIONALIDADES.md`. São 23 etapas em 7 marcos. Cada etapa termina com o app compilando, os testes passando e um commit.

## Ambiente encontrado (12/12/2026)

| Item | Estado |
|---|---|
| macOS | 27.2.1, Apple M4 Pro, 14 núcleos, 24 GB |
| Xcode | 27.2 em `/Applications/Xcode.app` |
| Swift | 6.4.2 |
| SDK | macOS 27.2 |
| `xcode-select` | aponta para `/Library/Developer/CommandLineTools`, e não para o Xcode |
| Certificados de assinatura | nenhum |

---

## Regras que valem para todas as etapas

1. **A guarda vem antes de qualquer remoção.** Nenhum código que move ou apaga arquivos é escrito antes da Etapa 2.
2. **Testes nunca tocam arquivos reais.** Todo scanner recebe as pastas-raiz por injeção (a pasta pessoal, `/Library` etc.), e os testes rodam sobre árvores de arquivos falsas criadas em uma pasta temporária.
3. **Escanear só lê.** Os scanners devolvem uma lista de itens e não têm acesso ao serviço de remoção. Só a camada de ação remove, e sempre passando pela guarda.
4. **Medição em toda etapa.** Ao fim de cada etapa, anotar em `docs/MEDICOES.md`:
   - a memória com `footprint <pid>`, com o app parado e depois do canal novo;
   - a CPU com o app parado;
   - vazamentos com `leaks <pid>`.
   - Uma etapa que piora as metas da seção 2.1 da especificação não está pronta.
5. **Swift 6 com concorrência estrita completa.** Nenhum aviso de compilação.
6. **Sem dependências externas.** Só os frameworks da Apple e bibliotecas do sistema (`libproc`, `sqlite3`, `DiskArbitration`, `IOKit`).
7. **Sem comentários no código.** As explicações ficam nos commits e nas conversas.
8. **Commit ao fim de cada etapa:** só o título, em inglês, seguindo Conventional Commits. O commit só sai depois da revisão de código e da QA da etapa.

### Ciclo de cada etapa

1. **Roteiro de QA primeiro.** Antes de escrever código, a etapa ganha uma seção em `docs/QA.md` com os casos que provam o "Pronto quando" e as regras da especificação que ela toca. Cada caso diz como é verificado: teste automático, script ou passo manual.
2. **Implementação com testes.** Os testes automáticos cobrem os casos do roteiro que não dependem da interface.
3. **Revisão de código.** A revisão olha o diff da etapa (`git diff <commit anterior>`) em dois eixos, com a skill `code-review`:
   - **padrões:** as regras deste plano, Swift 6, desempenho e as skills do assunto (`swiftui-pro`, `swift-concurrency`, `swift-testing-pro`, `macos-design-guidelines`);
   - **especificação:** o código faz o que a especificação e a etapa pedem, nem mais nem menos.
   - Etapas que removem, movem ou rodam algo com senha passam também pela skill `security-review`.
   - Cada achado ganha uma gravidade: **bloqueante** (erro, risco de perda de dados, falha de segurança, meta descumprida), **importante** (corrige antes do commit) ou **menor** (fica anotado).
   - Os achados e o que foi feito com cada um ficam em `docs/REVISOES.md`.
4. **QA da etapa.** Roda o roteiro sobre o build Release:
   - os testes automáticos, o `scripts/test.sh` e o build sem avisos;
   - os passos manuais que eu consigo fazer;
   - os passos manuais que só você consegue fazer (interface, senha, permissões), listados com o resultado esperado.
   - O resultado de cada caso fica em `docs/QA.md`: passou, falhou ou pendente com você.
5. **Medição** (regra 4).
6. **Commit.** Achados bloqueantes ou importantes em aberto e casos automáticos falhando impedem o commit. Passos manuais pendentes com você podem esperar até a fase de QA do marco.

### Fases de QA dos marcos

Ao fim de cada marco há uma fase de QA própria, antes de o próximo marco começar:

- **regressão:** o roteiro de todas as etapas anteriores roda de novo;
- **dados reais:** as varreduras rodam na sua pasta pessoal real, só lendo; remoções reais só em itens de teste criados para isso;
- **exploratório:** uso livre do app atrás de erros que os roteiros não previram, inclusive cancelar no meio, disco cheio, sem permissão e itens que somem durante a varredura;
- **acessibilidade e idiomas:** VoiceOver, teclado, pt-BR e en nas telas do marco;
- **revisão de código do marco inteiro:** consistência entre as etapas, duplicação, código morto e as APIs públicas do `MacCleanKit`, com as skills `code-review` e `simplify`;
- **medição** de todos os estados do marco contra as metas.

Pronto quando não há defeito bloqueante ou importante em aberto e os passos manuais pendentes foram feitos. Os defeitos menores entram na lista da fase seguinte.

As Etapas 1 e 2 foram concluídas antes deste ciclo existir. A revisão de código e a QA delas acontecem na fase QA-A.

### Skills por assunto

| Assunto | Skill |
|---|---|
| Interface | `swiftui-pro`, `macos-design-guidelines`, `swiftui-liquid-glass` |
| Concorrência | `swift-concurrency` |
| Testes | `swift-testing-pro` |
| Desempenho | `swiftui-performance-audit` |

---

## Estrutura do projeto

```
mac-clean/
├── MacClean.xcodeproj             app, com pastas sincronizadas do Xcode
├── MacClean/                      alvo do app: só interface e composição
│   ├── App/                       @main, Window, MenuBarExtra, Settings, AppDelegate
│   ├── Shell/                     barra lateral, inspetor, barra de ferramentas
│   ├── Components/                lista marcável, botão de segurar, folhas de confirmação
│   ├── Channels/                  uma pasta por canal (00…11)
│   ├── MenuBar/
│   ├── Settings/
│   ├── Onboarding/
│   └── Resources/                 Localizable.xcstrings, ícone, sons
├── Packages/MacCleanKit/          pacote Swift local: toda a lógica, testável sem a interface
│   ├── Sources/
│   │   ├── CleanCore/             modelos, guarda, Lixeira, protegidos, privilégio, registro de espaço
│   │   ├── FileWalker/            listagem rápida de diretórios (getattrlistbulk)
│   │   ├── Scanners/              Lixo, Restos, Apps, Grandes, Cópias, Fotos, Início, Discos, Space Lens
│   │   ├── Maintenance/           Revisão do Mac e Privacidade
│   │   ├── AppUpdater/            Sparkle, App Store, Homebrew, Electron
│   │   ├── SystemMonitor/         CPU, memória, disco, rede, bateria, GPU, temperatura, apps
│   │   └── Scheduling/            varredura agendada e limpeza automática
│   └── Tests/                     Swift Testing, um alvo de teste por módulo
├── scripts/
│   ├── build.sh                   compila em Release com DEVELOPER_DIR apontando para o Xcode
│   ├── install.sh                 copia para /Applications e reabre o app
│   └── measure.sh                 footprint, leaks e CPU do processo em execução
└── docs/
```

O app é um processo só, com três cenas:

- `Window`: a janela principal, única.
- `MenuBarExtra(.window)`: o agente da barra de menus.
- `Settings`: os Ajustes.

Quando a janela fecha, a política de ativação vira `.accessory` e o app fica só na barra de menus.

---

## Marco A — Fundação

### Etapa 0 — Preparação (ações suas)

**Objetivo:** deixar o ambiente pronto para compilar e assinar.

1. Adicionar o seu Apple ID no Xcode, em **Settings › Accounts**. O Personal Team gratuito gera o certificado "Apple Development". Ele mantém a mesma identidade entre builds, e é isso que impede o macOS de pedir o Acesso Total ao Disco de novo a cada compilação.
2. Opcional: rodar `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`. Sem isso, os scripts usam `DEVELOPER_DIR` e funcionam do mesmo jeito.
3. Decidir o nome do app e o bundle ID. Até lá, uso "MacClean" e `local.macclean`.
4. Confirmar os itens marcados por padrão que a especificação deixou como [proposta]. Isso só bloqueia a Etapa 5.

**Pronto quando:** `security find-identity -v -p codesigning` lista um certificado "Apple Development".

### Etapa 1 — Esqueleto do projeto · P

**Objetivo:** o app abre, navega pelos 12 canais vazios e compila pelo terminal.

**Depende de:** Etapa 0.

**Tarefas:**
- Criar o projeto do Xcode:
  - alvo de macOS 27 e modo de linguagem Swift 6;
  - sem sandbox, com runtime endurecido desligado;
  - assinatura em `Config/Signing.xcconfig`: ad hoc por padrão, e automática com o Personal Team quando existir `Config/Local.xcconfig` (modelo em `Config/Local.xcconfig.example`, fora do git).
- Criar o pacote `MacCleanKit` com o módulo `CleanCore` e o seu alvo de teste. Os outros módulos nascem na etapa em que ganham código, para não haver módulos vazios.
- Montar as cenas `Window`, `MenuBarExtra` (placeholder) e `Settings`, e a troca da política de ativação ao fechar a janela.
- Criar a barra lateral com os 12 canais e os atalhos ⌘0–⌘9, ⌥⌘0 e ⌥⌘1 no menu Visualizar.
- Escrever `scripts/build.sh`, `scripts/install.sh` e `scripts/measure.sh`.
- Criar `docs/MEDICOES.md` com a linha de base.

**Pronto quando:**
- `scripts/build.sh` compila sem avisos;
- os atalhos trocam de canal;
- fechar a janela deixa o ícone na barra de menus;
- a linha de base de memória está registrada.

### Etapa 2 — Núcleo de segurança · M

**Objetivo:** toda remoção passa por um só caminho, testado.

**Depende de:** Etapa 1.

**Tarefas (`CleanCore`):**
- `PathGuard`: a lista completa da seção 3.2 da especificação.
  - Normaliza o caminho antes de julgar: resolve `..`, links simbólicos, firmlinks (`/System/Volumes/Data`) e diferença de maiúsculas e minúsculas do APFS.
  - Nega a raiz de qualquer disco, os volumes do Time Machine, os somente leitura e os de rede, consultando as propriedades de volume do `URLResourceValues`.
- `ProtectedItemsStore`: os itens que o usuário protegeu com a tecla P, persistidos em Application Support.
- `TrashService`: `FileManager.trashItem` e um relatório item a item (movido, recusado pela guarda, falhou).
- `PermanentDeleteService`: só para as exceções da especificação (lixo de disco externo, snapshots, esvaziar a Lixeira). Exige um token de confirmação que só o botão de segurar emite.
- `PrivilegedRunner`: roda um script fixo com `do shell script … with administrator privileges`, com um pedido de senha por rodada. Só aceita comandos de um enum fechado, nunca texto livre.
  - Os caminhos passam pela guarda e entram no script entre aspas simples, e o resultado volta tarefa por tarefa.
  - O script roda pelo `/usr/bin/osascript` numa fila de fundo, e não pelo `NSAppleScript`, que só pode ser usado na thread principal e travaria a interface enquanto o diálogo de senha está aberto.
- `FinderTrash`: Automação do Finder, para itens que pedem senha (apps de instalador e da App Store). Também pelo `osascript`, com o resultado item a item.
- `SpaceLedger`: o total de espaço liberado por canal e os marcos de 10, 50, 100 e 500 GB e 1 TB.

**Testes:**
- Uma bateria de casos da guarda: caminhos protegidos, links simbólicos que escapam para uma pasta protegida, `..`, maiúsculas e minúsculas, pastas de outros usuários, a raiz de um disco.
- `TrashService` sobre uma pasta temporária.

**Pronto quando:** 100% dos casos da guarda passam e nenhuma API de remoção é pública fora do `CleanCore`. O `scripts/test.sh` falha se `trashItem`, `removeItem`, `moveItem`, `replaceItem`, `unlink`, `unlinkat`, `rename`, `renameat`, `rmdir`, `removefile`, `removefileat`, `recycle`, `/bin/rm` ou `/bin/mv` aparecer fora do `CleanCore`.

### Etapa 3 — Motor de varredura · M

**Objetivo:** listar e medir árvores grandes rápido e com pouca memória.

**Depende de:** Etapa 1.

**Tarefas (`FileWalker`):**
- Listagem com `getattrlistbulk`, pedindo só os atributos necessários: nome, tipo, tamanho alocado, tamanho lógico, inode, número de links, datas e flags. O tamanho lógico serve a Duplicados, porque o alocado muda com compressão e clones.
- Paralelismo com `TaskGroup`, limitado a `min(núcleos, 6)`; o ganho para entre 4 e 8 threads (ver `docs/MEDICOES.md`). As leituras rodam num executor próprio, fora do pool cooperativo. Os métodos públicos são `@concurrent`, e os fechos de progresso e de filtro são `@Sendable`.
- Cancelamento cooperativo e progresso por amostragem (no máximo 10 atualizações por segundo para a interface).
- Hard links contam uma vez, por par dispositivo e inode. Links simbólicos não são seguidos. Pacotes (`.app`, `.photoslibrary`, máquinas virtuais) contam como um item quando pedido, tanto na árvore como na busca de arquivos.
- Busca de arquivos com escopo: pula itens ocultos, pastas por nome (`node_modules`, `Pods`) e pastas por caminho (`~/Library`).
- Árvore compacta para o Space Lens: um array de structs de 24 bytes com o tamanho, o começo e a quantidade dos filhos (contíguos) e a posição do nome. Nós e nomes ficam em blocos de memória mapeada, que voltam ao sistema quando a árvore é liberada. Como não há índice do pai, quem navega guarda a trilha de ids.
- Benchmark no executável `walker-bench`: mede a pasta pessoal real (só leitura) e registra o tempo, os itens e o pico de memória.

**Pronto quando:**
- a pasta pessoal inteira é medida em ≤ 12 s;
- o total bate com o `du -sk` da mesma pasta, com diferença explicada (hard links, pastas sem permissão);
- o pico de memória está registrado, com a meta de ≤ 150 MB para ~2,3 milhões de itens;
- liberar a árvore devolve a memória (`footprint` antes e depois).

### Etapa 4 — Interface base · M

**Objetivo:** todos os componentes que os canais reutilizam.

**Depende de:** Etapas 1 e 2.

**Tarefas:**
- Shell: `NavigationSplitView`, inspetor **Selecionado**, barra de ferramentas uniforme do macOS 27, selos de achados na barra lateral e o medidor de disco no rodapé.
- `CheckableTree`: lista virtualizada com marcação em três estados, expansão pasta por pasta, tamanhos e menu de contexto (Mostrar no Finder, Quick Look, Proteger com P).
- `HoldToConfirmButton`:
  - preenchimento progressivo de 1,5 s, ativado pelo mouse, pelo Espaço ou pelo Return;
  - Esc cancela e um clique curto mostra uma dica;
  - com VoiceOver ou navegação só pelo teclado, vira um diálogo comum.
- Fluxos:
  - folha de confirmação com o resumo e as exceções (fecha com Esc ou clicando fora);
  - tela de progresso com o item atual, a contagem e o caminho;
  - tela de "Limpeza concluída".
- Aparência: tema Claro, Escuro ou Sistema; cor de destaque; ícone do Dock tingido em execução (`NSApp.applicationIconImage`).
- Idiomas:
  - `Localizable.xcstrings` em pt-BR e en;
  - teste curto para validar a troca de idioma na hora, comparando o locale do ambiente do SwiftUI com `String(localized:locale:)`.
- Sons, com a chave em Ajustes › Sistema.

**Pronto quando:**
- um canal de exemplo com itens falsos percorre o fluxo inteiro (marcar, confirmar, progresso, concluído);
- o VoiceOver lê a lista;
- a troca de idioma vale sem reiniciar.

### Fase QA-A — Validação da fundação · M

**Depende de:** Etapas 1 a 4.

**Tarefas:**
- Revisão de código e QA das Etapas 1 e 2, que vieram antes do ciclo.
- Regressão dos roteiros das Etapas 3 e 4.
- Segurança: tentar passar pela guarda com caminhos montados à mão (links, `..`, maiúsculas, firmlinks, volumes) a partir do canal de exemplo da Etapa 4.
- Interface: atalhos ⌘0 a ⌘9 e ⌥⌘0 a ⌥⌘1, ⌃⌘S, fechar a janela e voltar pela barra de menus, botão de segurar com mouse, Espaço, Return, Esc e VoiceOver.
- Medição: só na barra de menus, janela aberta, e o pico da varredura da pasta pessoal.
- Tempo da pasta pessoal com cache frio e Acesso Total ao Disco, que fecha o caso E3-13: você roda `sudo purge` e depois `walker-bench measure ~`.

---

## Marco B — Limpeza

### Etapa 5 — Canal 01 · Lixo do Sistema · G

**Depende de:** Etapas 2, 3 e 4.

**Tarefas:**
- Um scanner por categoria da seção 5 da especificação, cada um com seus caminhos, regras e marcação padrão.
- Detecção de apps abertos (`NSWorkspace.runningApplications`): o cache de um app aberto aparece, mas desmarcado.
- Exceções fixas: `CloudKit`, `com.apple.bird`, `com.apple.akd`, `com.apple.HomeKit` e afins, além da pasta do Hugging Face dentro de `~/.cache`.
- Ferramentas de IA:
  - os caches de Claude, Cursor e VS Code;
  - as versões antigas das CLIs de IA.
- Git worktrees:
  - aplicar as seis condições da especificação e mostrar o motivo de cada um retido;
  - remover com `git worktree remove`, sem `--force`;
  - avisar quando as Command Line Tools faltam.
- Simuladores indisponíveis via `xcrun simctl delete unavailable`.
- Os tamanhos são calculados em paralelo, e a interface mostra cada categoria assim que termina.

**Testes:** árvores falsas para cada categoria, repositórios git temporários para cada motivo de retenção de worktree e um app falso "aberto".

**Pronto quando:** a varredura completa de 01 roda em ≤ 5 s, limpar manda tudo para a Lixeira e o espaço entra no `SpaceLedger`.

### Etapa 6 — Inventário de apps, canal 05 · Restos e canal 04 · Desinstalador · G

**Depende de:** Etapa 5.

**Tarefas:**
- `AppInventory`:
  - apps em `/Applications`, `~/Applications` e outros volumes (via `NSMetadataQuery`);
  - bundle ID, versão, tamanho, origem (App Store, instalador ou arrastado) e se é app da Apple.
- `LeftoverLocator`:
  - casa arquivos por bundle ID e por nome nas pastas da especificação;
  - não confunde um app com outro de nome parecido do mesmo fornecedor (`Foo` e `Foo Pro`);
  - marca `Group Containers` com o aviso de que são compartilhados.
- Canal 05: grupos por app desinstalado, nada marcado e Remover.
- Canal 04:
  - lista de apps com o tamanho total, inspetor "Tudo o que ele espalhou" e Desinstalar;
  - fechar o app aberto antes;
  - itens de `/Library` com a senha de administrador;
  - apps de instalador e da App Store pelo Finder;
  - plugins e métodos de entrada junto com o app;
  - remoção do ícone no Dock com backup de `com.apple.dock.plist`;
  - apps de segurança apontam o desinstalador do fabricante;
  - ⌘R escaneia de novo.

**Pronto quando:** desinstalar um app de teste remove o `.app` e todos os restos esperados, e os apps da Apple não aparecem como removíveis.

### Etapa 7 — Canal 00 · Início e núcleo do monitor · M

**Depende de:** Etapas 5 e 6.

**Tarefas:**
- `SystemMonitor`, primeira parte:
  - CPU (`host_processor_info`), memória (`host_statistics64`) e disco;
  - um só temporizador compartilhado, ativo só enquanto alguém observa.
- Varredura inteligente:
  - junta os resultados de 01 e 05 em paralelo, com cronômetro e hora da última varredura;
  - número grande, blocos de categoria com o estado "Varrendo…" e depois o tamanho;
  - inspetor Selecionado e Limpar.
- Barra do Macintosh HD com o uso por tipo (Pessoal, Apps, Sistema, Lixo) e o seletor Antes / Depois.
- Medidores de CPU, memória e disco.

**Pronto quando:** a varredura inteligente roda em ≤ 7 s na sua pasta pessoal, e o temporizador do monitor para quando o canal sai da tela.

### Etapa 8 — Canal 06 · Lixeira e canal 03 · Grandes e Antigos · M

**Depende de:** Etapas 3 e 4.

**Tarefas:**
- Lixeira: número de itens, espaço, maiores itens e Esvaziar com o botão de segurar (`PermanentDeleteService`).
- Grandes e Antigos:
  - mínimo de 100 MB, ajustável;
  - filtros de tipo (por UTType), idade e ordem;
  - a idade usa a data mais recente entre a última abertura e a última modificação;
  - escopo e exclusões da especificação, com os pacotes contando como um item;
  - seletor de disco.

**Pronto quando:** os filtros respondem na hora, sem varrer de novo, e nada vem marcado.

### Etapa 9 — Canal 02 · Space Lens · G

**Depende de:** Etapas 3 e 4.

**Tarefas:**
- Sunburst em `Canvas`:
  - um anel por nível e arcos proporcionais ao tamanho;
  - os arcos pequenos se agrupam em "outros" para limitar o que é desenhado.
- Interação: passar o mouse mostra nome e tamanho, clicar entra na pasta, a trilha de navegação volta, e uma lista lateral mostra as maiores pastas.
- Medição em segundo plano com navegação liberada. Mostra o total mapeado, os itens e o tempo. O motor da Etapa 3 entrega a árvore só no fim; esta etapa acrescenta a ele uma visão parcial da árvore durante a varredura (achado S3 de `docs/REVISOES.md`).
- Visão em lista acessível (pasta, tamanho, %), navegável pelas setas.
- Marcar e Remover, com a guarda. Seletor de pasta e de disco.
- A árvore é liberada ao sair do canal, depois de um tempo de espera.

**Pronto quando:**
- ~2,3 milhões de itens são mapeados em ≤ 12 s;
- a interface roda a 60 fps ao passar o mouse sobre os arcos;
- a memória volta à linha de base depois de liberar a árvore. A linha de base é a do app depois da primeira varredura: o malloc guarda de 12 a 19 MB já liberados para reaproveitar (QA E3-15, nota 2).

### Fase QA-B — Validação da limpeza · M

**Depende de:** Etapas 5 a 9 e Fase QA-A.

**Tarefas:**
- Regressão dos roteiros das Etapas 1 a 9.
- Dados reais, só lendo: Lixo do Sistema, Restos, Desinstalador, Grandes e Antigos e Space Lens na sua pasta pessoal; conferir os totais com o Finder e o `du`, e conferir à mão uma amostra do que viria marcado por padrão.
- Remoções reais só em itens de teste: um app de teste com restos espalhados, arquivos grandes falsos, caches falsos.
- Conferir que nada saiu da Lixeira sem o botão de segurar e que o espaço liberado entrou no registro.
- Medição: memória e CPU de cada canal durante e depois da varredura, e a memória depois de fechar o Space Lens.

---

## Marco C — Sistema

### Etapa 10 — Canal 11 · Discos · M

**Depende de:** Etapas 2 e 4.

**Tarefas:**
- Cartões por volume: nome, sistema de arquivos, capacidade e espaço livre.
- Lixo do disco: a Lixeira do disco (`.Trashes`), os arquivos `._*` e os `.DS_Store`.
- Limpar apaga de vez, com o botão de segurar.
- Ejetar:
  - via `DiskArbitration`;
  - quem estiver bloqueando o disco é identificado com `proc_listpidspath` e recebe um pedido normal para fechar (`terminate`), nunca forçado;
  - se o app não fechar, o usuário é avisado.
- Discos do Time Machine, somente leitura e de rede: só visualização.
- A lista de discos alimenta o seletor de disco das Etapas 8 e 9.

**Pronto quando:** um pendrive de teste é limpo e ejetado, e um app segurando um arquivo no disco é nomeado.

### Etapa 11 — Canal 08 · Arquivos Duplicados e Fotos parecidas · G

**Depende de:** Etapas 3 e 4.

**Tarefas:**
- Onde procurar: as pastas padrão, pastas adicionais e a chave de dependências de projetos.
- Detecção em três passos: agrupar por tamanho, comparar o hash dos primeiros 64 KB e depois o SHA-256 completo, lendo em blocos de 1 MB.
- Exclusões da especificação:
  - hard links contam uma vez;
  - clones APFS com aviso, detectados por `fcntl` ou pela comparação de blocos alocados.
- Em cada grupo, a cópia que fica é escolhida pela regra da especificação e não pode ser marcada; as outras vêm marcadas. Filtro por tipo.
- Fotos parecidas:
  - miniaturas pelo ImageIO, assinatura pelo Vision e agrupamento por distância;
  - grupos lado a lado, sempre mantendo uma foto por grupo.

**Pronto quando:**
- 10 mil arquivos em Downloads, Documentos e Mesa são processados sem passar de 200 MB de pico;
- um teste prova que arquivos com o mesmo começo e final diferente não são duplicados.

### Etapa 12 — Canal 09 · Itens de Início · M

**Depende de:** Etapas 2 e 6.

**Tarefas:**
- Leitura de `~/Library/LaunchAgents`, `/Library/LaunchAgents` e `/Library/LaunchDaemons`, cruzando com o `AppInventory` para achar o app dono e o selo Órfão.
- Primeiro, um teste curto para descobrir como listar os Itens de Início do `SMAppService` sem API pública. Se não houver um jeito confiável, esses itens só abrem o painel dos Ajustes do Sistema.
- Desligar:
  - `launchctl bootout`, e o `.plist` vai para uma pasta do app;
  - religar restaura o `.plist` e roda `launchctl bootstrap`;
  - itens de `/Library` com a senha de administrador.
- Um agente órfão pode ir para a Lixeira.

**Pronto quando:** desligar e religar um agente de teste devolve exatamente o estado inicial.

### Etapa 13 — Canal 10 · Revisão do Mac e Privacidade · M

**Depende de:** Etapa 2.

**Tarefas:**
- As 8 tarefas, com comandos fixos:

  | Tarefa | Comando |
  |---|---|
  | DNS | `dscacheutil -flushcache` e `killall -HUP mDNSResponder` |
  | Spotlight | `mdutil -E /` |
  | "Abrir com" | `lsregister -kill -r -domain local -domain system -domain user` |
  | Quick Look | `qlmanage -r` e `qlmanage -r cache` |
  | Fontes | `atsutil databases -removeUser`; recusada com navegador aberto |
  | Snapshots | `tmutil listlocalsnapshots /` e `tmutil deletelocalsnapshots` |
  | Memória inativa | `purge` |
  | Verificar o disco | `diskutil verifyVolume /` |

- Agrupar as tarefas privilegiadas num só pedido de senha. Relatório ao vivo e "rodar só esta de novo" em caso de falha.
- Os comandos privilegiados entram no enum `PrivilegedCommand` nesta etapa; a Fase QA-A tirou os que vieram antes da hora. Apagar snapshots exige o token do botão de segurar, como a exclusão permanente.
- Modo Privacidade:
  - Safari, Chrome, Arc, Brave, Edge e Firefox, perfil por perfil; histórico, cookies e cache;
  - nada marcado, e um navegador aberto é pulado;
  - favoritos e senhas nunca são tocados.
  - No Firefox, o histórico é apagado por SQL (`sqlite3` do sistema) dentro de `places.sqlite`, porque o arquivo também guarda os favoritos.

**Pronto quando:** cada tarefa roda sozinha e em lote com um só pedido de senha, e um teste prova que os favoritos do Firefox sobrevivem.

### Etapa 14 — Canal 07 · Atualizador de apps · G

**Depende de:** Etapa 6.

**Tarefas:**
- Fontes:
  - **Sparkle:** lê o `SUFeedURL` e interpreta o appcast com o `XMLParser`;
  - **App Store:** `itunes.apple.com/lookup?bundleId=`;
  - **Homebrew:** a API pública de casks, com cache em disco por ETag e no máximo uma consulta por dia, medindo o pico de memória do JSON;
  - **Electron:** `app-update.yml` (GitHub Releases ou site do fabricante).
- Lista com a versão atual → nova, a fonte, Atualizar e Atualizar tudo. Notas de versão. Ignorar uma versão para sempre.
- Instalação:
  1. baixa;
  2. verifica `codesign`, Gatekeeper e a mesma equipe do app instalado;
  3. troca o app com ele fechado;
  4. manda a versão antiga para a Lixeira.
- Apps da App Store abrem a página na App Store.

**Pronto quando:** um app de teste com um appcast local é atualizado, e um pacote com outra assinatura é recusado.

### Fase QA-C — Validação do sistema · M

**Depende de:** Etapas 10 a 14 e Fase QA-B.

**Tarefas:**
- Regressão dos roteiros das Etapas 1 a 14.
- Disco externo de teste: limpar, ejetar, e um app segurando um arquivo nele.
- Duplicados e Fotos parecidas sobre uma pasta de teste com cópias conhecidas, comparando o resultado com a lista esperada.
- Itens de Início: desligar e religar um agente de teste, e o estado final igual ao inicial.
- Revisão do Mac: cada tarefa sozinha e em lote, com um só pedido de senha; cancelar a senha.
- Atualizador: um app de teste com appcast local; um pacote com assinatura trocada deve ser recusado.

---

## Marco D — Segundo plano

### Etapa 15 — Agente na barra de menus · M

**Depende de:** Etapas 5, 7 e 8.

**Tarefas:**
- `SystemMonitor`, segunda parte:
  - rede (`getifaddrs`), bateria (`IOPSCopyPowerSourcesInfo`), GPU (`IOAccelerator`), temperatura (`thermalState`) e o número de núcleos;
  - os 6 apps que mais usam memória (`proc_pid_rusage`).
- Painel `MenuBarExtra(.window)`, com atualização a cada 2 s só enquanto está aberto.
  - Ações: Encerrar app, Limpar lixo, Esvaziar Lixeira (segurando), Abrir e Liberar memória inativa.
  - Botões fixos enquanto a lista rola.
- Total liberado com os marcos.
- Manter a tela acordada (`IOPMAssertion`) por um tempo ou até desligar, com o ícone mudando.
- Limpar a tela: janela preta ou branca em tela cheia; segurar Esc por 3 s sai.
- Abrir com o Mac (`SMAppService.mainApp`).
- Memória só na barra de menus: a Fase QA-A mediu 60 MB, e a cena `Window` do SwiftUI não solta a janela ao fechar. Antes do resto da etapa, decidir o item 4 da seção 12 da especificação: janela principal do AppKit (`NSWindow` com `NSHostingController`), solta ao fechar, ou meta nova.

**Pronto quando:**
- com o painel fechado: CPU < 1% numa média de 60 s e memória < 30 MB só na barra de menus, ou a meta decidida no item 4 da seção 12;
- com o painel aberto, a atualização a cada 2 s funciona.

### Etapa 16 — Varredura agendada, limpeza automática e alertas · M

**Depende de:** Etapas 5, 7 e 15.

**Tarefas:**
- `NSBackgroundActivityScheduler`: semanal ou mensal (dias 1 a 28), período manhã, tarde ou noite, e uma execução de recuperação se o Mac estava desligado. Espera na bateria e no Modo de Pouca Energia.
- Notificação acima do mínimo (1 GB por padrão), que abre o Início com o resultado.
- Limpeza automática:
  - aceite na primeira vez;
  - só caches que os apps recriam, e nunca itens em uso;
  - relatório do que removeu;
  - destino configurável.
- Alerta de disco com lixo conectado (`NSWorkspace.didMountNotification`).
- Alerta de atualizações no máximo uma vez por dia.
- Cartão de aviso quando falta o Acesso Total ao Disco.

**Pronto quando:** testes com um relógio injetado cobrem a semana, o mês, a recuperação e a espera na bateria. Tudo começa desligado.

### Fase QA-D — Validação do segundo plano · M

**Depende de:** Etapas 15 e 16 e Fase QA-C.

**Tarefas:**
- Regressão dos roteiros das Etapas 1 a 16.
- Barra de menus aberta por 1 hora: CPU média < 1% e memória estável.
- Varredura agendada com o relógio adiantado, na bateria e no Modo de Pouca Energia.
- Notificações com a permissão negada e concedida.

---

## Marco E — Acabamento

### Etapa 17 — Ajustes completos, Boas-vindas e Diagnóstico · M

**Depende de:** todas as anteriores.

**Tarefas:**
- Ajustes em grupos de duas colunas, conforme a seção 8 da especificação, incluindo o painel de permissões ao vivo com atalhos para os Ajustes do Sistema.
- Itens protegidos, Onde procurar e espaço liberado por canal.
- Diagnóstico copiável, sem nomes de arquivo.
- Boas-vindas em 6 passos, com a detecção do Acesso Total ao Disco e "Revisar boas-vindas".

**Pronto quando:** cada ajuste persiste e tem efeito imediato.

### Etapa 18 — Auditoria final e Fase QA-E · M

**Depende de:** todas as anteriores, com as Fases QA-A a QA-D concluídas.

Esta etapa é a fase de QA do Marco E e inclui a regressão de todos os roteiros e uma revisão de código do projeto inteiro.

**Tarefas:**
- Desempenho:
  - aplicar `swiftui-performance-audit` em todos os canais;
  - Instruments (Allocations, Leaks e Time Profiler) no Space Lens, em Cópias e na barra de menus;
  - fechar a tabela de `docs/MEDICOES.md` contra as metas.
- Acessibilidade: VoiceOver em todos os canais, uso completo pelo teclado, Reduzir Movimento, Aumentar Contraste e transparência reduzida.
- Idiomas: revisão completa em pt-BR e en.
- Segurança: revisar todo caminho de remoção e confirmar que passa pelo `PathGuard`.
- Instalar a versão final em `/Applications` com `scripts/install.sh`.

**Pronto quando:** todas as metas da especificação estão cumpridas e medidas.

---

## Marco F — Temporários de ferramentas de IA

Levantamento de 22/12/2026 no seu Mac. As etapas vão do menor para o maior risco, e cada uma pode ser entregue sozinha, com o ciclo de sempre.

O scanner das versões antigas do Claude Code, que não via as versões guardadas em `versions/bundles`, foi corrigido antes deste marco.

### Etapa 19 — Caches do Electron · P

**Depende de:** Etapa 5.

**Tarefas:**
- Acrescentar às listas de `JunkLocations.aiAppCaches`:
  - VS Code: `Code Cache`, `GPUCache`, `CachedProfilesData`, `DawnWebGPUCache` e `DawnGraphiteCache` (cerca de 10 MB);
  - Claude: `GPUCache`, `DawnWebGPUCache` e `DawnGraphiteCache`;
  - Cursor: `Cache`, `Code Cache`, `GPUCache`, `CachedProfilesData`, `DawnWebGPUCache` e `DawnGraphiteCache`.
- Vale a regra que já existe: marcado, e desmarcado com o app dono aberto.
- `aiAppCaches` também alimenta a limpeza automática, então as pastas novas entram nela.
- Fora: `User`, `WebStorage`, `agent-host` e `agentSessionData`, que guardam dados.

**Testes:** cada pasta nova com o app fechado e aberto; as pastas de dados nunca aparecem.

**Pronto quando:** as pastas aparecem em Ferramentas de IA e o app dono abre normalmente depois da limpeza.

### Etapa 20 — Logs de ferramentas de IA · P

**Depende de:** Etapa 19.

**Tarefas:**
- Oferecer `~/.copilot/logs`, `~/.claude/debug`, `~/.npm/_logs` e `~/Library/Application Support/Code/logs` (cerca de 7 MB), na categoria Logs.
- Só entram arquivos e pastas parados há mais de 24 h, porque um processo aberto ainda escreve no log dele.
- `Code/logs` aparece desmarcado com o VS Code aberto.
- Cada pasta de origem vira uma linha só, para não encher a lista com arquivos de poucos KB. Se o `JunkItem` não aceitar várias URLs, oferecer item por item e registrar a decisão.

**Testes:** log recente fica de fora, log antigo entra, app aberto desmarca.

**Pronto quando:** nenhum log em uso é oferecido.

### Etapa 21 — Restos de sessões do Claude Code · M

**Depende de:** Etapa 20.

**Tarefas:**
- Criar um leitor das sessões vivas: `~/.claude/sessions/*.json` traz `pid`, `sessionId` e `startedAt`. A sessão está viva se o `pid` existe e é um processo do Claude Code.
- Se algum arquivo não puder ser lido ou tiver formato desconhecido, nada é oferecido.
- `~/.claude/session-env/<sessionId>`: oferecer só quando a sessão não está viva e a pasta está parada há mais de 24 h.
- `~/.claude/shell-snapshots`: o nome não traz a sessão. Oferecer só o que é mais antigo que o início da sessão viva mais antiga e está parado há mais de 24 h.
- O ganho é menor que 1 MB. O valor da etapa é o leitor de sessões, que a Etapa 22 usa.
- Muitas pastas de `session-env` são vazias, e o scanner esconde itens de tamanho zero: elas continuam lá.

**Nunca tocados:** `projects` (conversas e memória), `file-history`, `plans`, `history.jsonl`, `plugins`, `skills`, `backups` e os ajustes.

**Testes:** sessão viva, encerrada, `pid` reaproveitado por outro programa, JSON inválido e pasta `sessions` ausente.

**Pronto quando:** com uma sessão aberta, nada dela é oferecido.

### Etapa 22 — Temporários do Claude Code em `/private/tmp` · M

**Depende de:** Etapas 2 e 21.

É a etapa de maior ganho (206 MB) e a única que mexe na guarda: hoje o `PathGuard` recusa tudo em `/private/tmp`.

**Tarefas:**
- Abrir na guarda uma exceção só para o conteúdo de `/private/tmp/claude-<uid>`, com o uid do usuário atual. A própria pasta, o resto de `/private/tmp` e as pastas de outros usuários continuam recusados.
- Exigir que a pasta seja do usuário atual e não seja link simbólico, porque qualquer usuário pode criar nomes em `/private/tmp`.
- Oferecer:
  - `claude-<uid>/<projeto>/<sessionId>`, quando a sessão não está viva;
  - `claude-<uid>/s/<número>`, cujo nome não traz a sessão: só quando o conteúdo mais recente é anterior ao início da sessão viva mais antiga.
- Nos dois casos: conteúdo parado há mais de 24 h, contando o arquivo mais recente da árvore, e nenhum processo rodando dentro.
- Conferir de novo essas condições logo antes de remover.
- A remoção vai para a Lixeira. Confirmar se `trashItem` funciona a partir de `/private/tmp`.
- Fora da limpeza automática.

**Testes:** guarda com links, `..`, maiúsculas, `/tmp` no lugar de `/private/tmp`, uid de outro usuário e a pasta raiz; sessão viva, conteúdo recente e processo dentro da pasta.

**Revisão:** passa pela skill `security-review`.

**Pronto quando:** só sessões encerradas são oferecidas e os testes da guarda das etapas anteriores continuam passando.

### Fora do marco

- **Codex, Gemini CLI e Windsurf:** esperam uma instalação para conferir os caminhos.
- **`~/.claude/file-history` e transcrições em `~/.claude/projects`:** são dados do usuário, e a especificação manda não tocar em conversas nem em memória.
- **Modelos baixados** (Ollama, LM Studio, Hugging Face): a especificação proíbe.

---

## Marco G — Apresentação

### Etapa 23 — README do repositório · M

**Depende de:** Etapa 18. Pode andar em paralelo com o Marco F, porque o README só cita o que já está entregue e ganha as novidades depois.

O alvo é até 200 linhas, sem propaganda e sem número que não foi medido.

**Decisões suas antes de escrever:**
1. **Licença.** O repositório não tem nenhuma, e sem ela ninguém pode usar, copiar ou modificar o código legalmente. Recomendo MIT, com o arquivo `LICENSE`.
2. **Visibilidade.** O repositório é privado e a especificação diz que o app é de uso pessoal e não será distribuído. Se ele for ficar público:
   - atualizar o "Uso pessoal" e a seção 10 de `docs/FUNCIONALIDADES.md`;
   - revisar os documentos em `docs/` e o histórico do git atrás de dados pessoais, caminhos e textos copiados de terceiros.
3. **Nome.** A especificação trata "MacClean" como provisório. Confirmar se já existe outro produto com esse nome antes de publicar.
4. **Distribuição.** Hoje só se instala compilando. Um download pronto exigiria Developer ID e notarização, que estão fora do escopo.

**Estrutura do README:**
1. **Topo:** ícone, nome, frase de uma linha, selos (macOS 27, Apple silicon, Swift 6, versão e licença) e links para Recursos, Instalação, Segurança e português.
2. **Imagem principal:** a janela no Início, em claro e escuro.
3. **O que oferece:**
   - Limpeza: Lixo do Sistema, Space Lens, Grandes e Antigos, Lixeira, Duplicados e fotos parecidas;
   - Aplicativos: Desinstalador, Restos de apps, Atualizador e Itens de Início;
   - Sistema: Revisão do Mac, Privacidade e Discos;
   - Barra de menus: monitor, ações rápidas, varredura agendada e alertas.
4. **Segurança e privacidade:**
   - varrer só lê;
   - a Lixeira é o padrão, com a lista das exceções;
   - apagar de vez exige segurar o botão;
   - a guarda protege Chaves, Mail, Mensagens, Fotos, iCloud e o sistema;
   - sem conta e sem telemetria, e a rede só é usada pelo Atualizador.
5. **Requisitos e compatibilidade:** tabela com macOS 27 ou mais novo, Apple silicon, Xcode 27 para compilar e idiomas (inglês e português do Brasil). Dizer com clareza que não roda em macOS 26 ou anterior, em Mac com Intel, no Windows nem no Linux.
6. **Instalação:** clonar, `scripts/setup-signing.sh`, `scripts/install.sh`, primeira abertura, como atualizar e como desinstalar. O `install.sh` substitui o app que já está em `/Applications`, e o texto avisa.
7. **Permissões:** tabela com Acesso Total ao Disco, Automação (Finder e System Events), Notificações, Itens de Início e senha de administrador: para que serve cada uma e o que deixa de funcionar sem ela.
8. **Condições de uso:**
   - fornecido como está, sem garantia, conforme a licença;
   - conferir a seleção antes de limpar e manter um backup;
   - quem usa responde pelo que remove;
   - sem vínculo com a Apple nem com os apps citados, cujas marcas são dos donos.
9. **Limitações conhecidas:** itens de segundo plano são só leitura e dependem de um formato não documentado do macOS; as metas de memória ainda não cumpridas (`docs/MEDICOES.md`).
10. **Desenvolvimento:** estrutura do projeto, `scripts/build.sh`, `scripts/test.sh`, links para `docs/` e como contribuir.
11. **Licença.**

**Tarefas:**
- Exportar o ícone de `MacClean/Resources/AppIcon.icon` para PNG de 512 px em `docs/assets/`, em claro e escuro, porque o GitHub não mostra o formato `.icon`.
- Fazer as capturas em inglês, em claro e escuro: Início, Lixo do Sistema, Space Lens, Desinstalador e barra de menus. Usar dados de demonstração ou conferir uma a uma: nome de usuário, nomes de arquivos e lista de apps não podem aparecer.
- Escrever o README em inglês e a versão em português com as mesmas seções.
- Criar o `LICENSE` conforme a decisão 1.
- Preencher a descrição e os tópicos do repositório no GitHub, depois do seu ok.

**QA:**
- Cada afirmação confere com o código ou com `docs/`, e nada do Marco F aparece antes de estar entregue.
- Os comandos de instalação rodam do zero num clone novo.
- Links, âncoras e imagens funcionam no GitHub, em claro e escuro, e as imagens têm texto alternativo.
- As duas línguas dizem a mesma coisa.
- Nenhum dado pessoal nas imagens nem no texto.
- Imagens com até 500 KB cada.

**Pronto quando:** quem nunca viu o projeto entende em um minuto o que ele faz, se roda no Mac dele e como instalar.

---

## Ordem e paralelismo

| Etapa | Depende de | Tamanho |
|---|---|---|
| 1 Esqueleto | 0 | P |
| 2 Núcleo de segurança | 1 | M |
| 3 Motor de varredura | 1 | M |
| 4 Interface base | 1, 2 | M |
| QA-A Validação da fundação | 1 a 4 | M |
| 5 Lixo do Sistema | 2, 3, 4, QA-A | G |
| 6 Restos e Desinstalador | 5 | G |
| 7 Início e monitor | 5, 6 | M |
| 8 Lixeira e Grandes e Antigos | 3, 4 | M |
| 9 Space Lens | 3, 4 | G |
| QA-B Validação da limpeza | 5 a 9, QA-A | M |
| 10 Discos | 2, 4, QA-B | M |
| 11 Duplicados e Fotos parecidas | 3, 4 | G |
| 12 Itens de Início | 2, 6 | M |
| 13 Revisão e Privacidade | 2 | M |
| 14 Atualizador de apps | 6 | G |
| QA-C Validação do sistema | 10 a 14, QA-B | M |
| 15 Barra de menus | 5, 7, 8, QA-C | M |
| 16 Agendamento e alertas | 5, 7, 15 | M |
| QA-D Validação do segundo plano | 15, 16, QA-C | M |
| 17 Ajustes, Boas-vindas e Diagnóstico | todas | M |
| 18 Auditoria final e QA-E | todas | M |
| 19 Caches do Electron | 5 | P |
| 20 Logs de ferramentas de IA | 19 | P |
| 21 Restos de sessões do Claude Code | 20 | M |
| 22 Temporários do Claude Code | 2, 21 | M |
| 23 README do repositório | 18 | M |

- As Etapas 2 e 3 podem andar em paralelo.
- Depois da Etapa 4, as Etapas 8, 9, 10, 11 e 13 são independentes entre si.
- Um marco só começa depois da fase de QA do marco anterior. As Etapas 10, 11 e 13 esperam a Fase QA-B mesmo podendo começar antes.

Tamanho relativo: **P** pequena, **M** média, **G** grande.

## Riscos conhecidos

| Risco | Etapa | Como tratar |
|---|---|---|
| Não há API pública para listar os Itens de Início do `SMAppService` | 12 | teste curto antes; se não houver jeito confiável, abrir o painel dos Ajustes do Sistema |
| Troca de idioma na hora com String Catalogs | 4 | teste curto antes de traduzir as telas |
| JSON grande da API de casks do Homebrew | 14 | cache por ETag, uma consulta por dia, medir o pico |
| O ícone do Dock tingido só vale com o app em execução | 4 | aceitar a limitação: mudar o ícone dentro do pacote invalidaria a assinatura |
| Histórico do Firefox mora no mesmo arquivo que os favoritos | 13 | apagar por SQL, nunca o arquivo |
| As permissões do macOS se perdem a cada build sem um certificado estável | 0 | certificado Apple Development do Personal Team |
