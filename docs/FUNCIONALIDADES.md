# Especificação funcional — limpador nativo para macOS

Documento para revisão e aprovação antes da implementação.

- **Escopo:** todas as funcionalidades da versão Mac. Tudo o que é exclusivo do Windows fica de fora.
- **Distribuição:** só o código-fonte, sob licença MIT; quem usa compila. Fica de fora tudo o que só existe para vender ou distribuir binários: chave de licença, período de teste, pagamento, assinatura para distribuição, notarização e atualização automática do próprio app.
- **Sistema:** macOS 27, o sistema do Mac onde o app vai rodar.
- **Design:** segue o padrão de UI/UX da Apple no **macOS 27**: Liquid Glass, barra lateral, barra de ferramentas uniforme, SF Symbols e controles do sistema (seção 4).
- **Nome:** "MacClean" é provisório.

**[proposta]** marca detalhes propostos para a implementação.

---

## 1. Princípios

1. **Escanear só lê.** Nenhuma varredura move, apaga ou altera arquivos. Nada sai do lugar até o usuário apertar a ação principal (Limpar, Remover, Desinstalar).
2. **A Lixeira é o padrão.** Toda limpeza manda os itens para a Lixeira do macOS, de onde o Finder os recupera.
   - Exceções, sempre avisadas antes na tela de confirmação: o lixo de discos externos sai de vez (na Lixeira do mesmo disco nada seria liberado); git worktrees saem pelo próprio `git`; snapshots locais do Time Machine são apagados pelo sistema.
   - O espaço só é liberado quando a Lixeira é esvaziada, e a interface diz isso.
3. **Apagar de vez só segurando.** Toda exclusão permanente exige segurar o botão (mouse, Espaço ou Return) até a barra encher. Um clique curto não faz nada além de mostrar uma dica. Esc cancela. Com VoiceOver ou Controle Total pelo Teclado, a ação de segurar vira um diálogo de confirmação comum. Duração: 1,5 s. [proposta]
4. **A guarda.** Uma lista fixa de caminhos protegidos, aplicada em todos os canais e na barra de menus, que não pode ser desligada (seção 3.2).
5. **Sem conta e sem telemetria.** Nenhum dado de varredura, mapa de disco ou lista de apps sai do Mac. A rede é usada só pelas consultas e downloads do Atualizador de apps.
6. **Nada é automático por padrão.** Varredura agendada, limpeza automática, alerta de disco conectado e alerta de atualizações começam desligados.

---

## 2. Requisitos não funcionais (desempenho e memória)

O consumo de memória e de CPU é requisito de primeira classe.

### 2.1 Metas

| Métrica | Meta | Origem |
|---|---|---|
| CPU com o app parado e só na barra de menus | < 1% | requisito |
| Atualização do painel da barra de menus | a cada 2 s, só com o painel aberto | requisito |
| Memória residente com o app só na barra de menus | < 30 MB | [proposta] |
| Memória residente com a janela aberta e sem varredura | < 80 MB | [proposta] |
| Varredura inteligente | ~7 s numa pasta pessoal de 295 GB | requisito |
| Space Lens | ~2,3 milhões de itens em ~12 s | requisito |
| Memória após fechar o Space Lens ou a janela | a árvore do disco é liberada | [proposta] |

### 2.2 Diretrizes de implementação [proposta]

- **Um processo só.** Janela principal e barra de menus vivem no mesmo app. Ao fechar a janela, a política de ativação muda para `.accessory` e o app fica só na barra de menus. Não há daemon nem agente em segundo plano instalado.
- **Swift 6 e SwiftUI**, com AppKit só onde o SwiftUI não alcança. Estado com `@Observable` e concorrência estruturada (`TaskGroup` com paralelismo limitado ao número de núcleos).
- **Varredura de disco:** `getattrlistbulk` (ou `FileManager` com chaves pré-buscadas) para listar diretórios em lote. O tamanho usado é o alocado em disco. Hard links contam uma vez (por inode). Links simbólicos não são seguidos.
- **Árvore do Space Lens compacta:** arrays contíguos de structs (índice do pai, tamanho em `UInt64`, deslocamento do nome num buffer único), sem um objeto por nó.
- **Listas preguiçosas:** `List` e `LazyVStack` virtualizados. Ícones de apps em tamanho pequeno, com cache limitado.
- **Hash:** CryptoKit (`SHA256`) lendo em blocos, sem carregar arquivos inteiros na memória.
- **Fotos parecidas:** miniaturas via ImageIO (`CGImageSourceCreateThumbnailAtIndex`) e assinatura via Vision (`VNGenerateImageFeaturePrintRequest`), sem decodificar a imagem inteira.
- **Agendamento:** `NSBackgroundActivityScheduler`, que já adia o trabalho na bateria e no Modo de Pouca Energia.
- **Monitor de sistema:** APIs do kernel e do IOKit (`host_processor_info`, `host_statistics64`, `getifaddrs`, `IOPSCopyPowerSourcesInfo`, estatísticas do `IOAccelerator` e os sensores de temperatura via `IOHIDEventSystemClient`, API privada). Nada de processos externos como `top` ou `ps`.
- **Dependências externas:** nenhuma. Os feeds Sparkle dos outros apps (canal 07) são XML lido com o `XMLParser` do Foundation, sem o framework Sparkle.
- **Medição:** Instruments (Allocations, Leaks, Time Profiler) faz parte do critério de aceite de cada canal.

---

## 3. Segurança e permissões

### 3.1 Três travas

1. Escanear só lê e mede.
2. Limpar manda para a Lixeira, com as exceções avisadas da seção 1.
3. Apagar de vez exige segurar o botão.

### 3.2 A guarda: caminhos que nunca são tocados

Recusados em todos os canais e na barra de menus, "mesmo que alguém peça":

- pastas do sistema;
- Documentos (como alvo de remoção em massa);
- Chaves (Keychains);
- dados do Mail e do Mensagens;
- Biblioteca de Fotos;
- iCloud Drive;
- pastas de outros usuários;
- o próprio app;
- a raiz de qualquer disco;
- tudo em discos do Time Machine, discos somente leitura e discos de rede.

Também nunca tocados: os caches do macOS ligados ao iCloud, às Chaves e à Casa (`CloudKit`, `com.apple.bird`, `com.apple.akd`, `com.apple.HomeKit` e afins), os apps da Apple, e o cache de qualquer app aberto (ele aparece, mas desmarcado).

Detalhes da guarda [proposta]:

- Uma pasta que contém um caminho protegido também é recusada: apagar `~/Library` levaria as Chaves junto.
- Recusados como alvo, mas não o que está dentro: a pasta pessoal, as pastas padrão dela (Mesa, Documentos, Downloads, Filmes, Música, Imagens, Público, Aplicativos e a Lixeira), e `/Applications`, `/Volumes` e `/Applications/Utilities`.
- Recusados como alvo, junto com as pastas logo abaixo: `~/Library` e `/Library`. Dá para limpar `~/Library/Caches/um.app`, mas não `~/Library/Caches` inteira.
- Também recusados: `~/Library/CloudStorage` (Dropbox, Google Drive e afins, onde apagar apaga na nuvem) e qualquer biblioteca `.photoslibrary`, onde quer que esteja.
- Fora da pasta pessoal, só `/Applications`, `/Library`, `/Volumes` e as pastas temporárias do próprio usuário podem ter itens removidos. Todo o resto da raiz, como `/System`, `/usr`, `/private` e `/opt`, é recusado.
- Exceção dentro do Mail: `Mail Downloads`, que é uma categoria do Lixo do Sistema.
- Um link simbólico é julgado pelo lugar dele e também pelo destino. Se qualquer um dos dois for protegido, o link é recusado.
- Os itens protegidos pelo usuário (seção 3.3) passam pela mesma verificação na hora de remover, além de sumirem das varreduras.

### 3.3 Itens protegidos pelo usuário

- Tecla **P**, ou o menu da linha, protege um item para sempre: ele some das varreduras.
- A lista é gerenciada em Ajustes, onde dá para remover a proteção.

### 3.4 Senha de administrador

- Itens em `/Library` (agentes, daemons, `PrivilegedHelperTools`) e algumas tarefas da Revisão exigem a senha de administrador.
- A senha é pedida pelo diálogo do macOS. O app nunca a vê.
- Uma senha por rodada: as tarefas privilegiadas são agrupadas num único pedido.
- Os comandos privilegiados são fixos. Nada do que o usuário digita chega a eles.
- Implementação [proposta]: um script fixo executado com `do shell script … with administrator privileges`, sem instalar um helper privilegiado permanente.

### 3.5 Permissões do macOS

| Permissão | Uso | Obrigatória? |
|---|---|---|
| Acesso Total ao Disco | sem ela, o macOS esconde `Containers`, parte de `Caches` e boa parte de `Library` | não; o app funciona, mas acha menos |
| Automação do Finder | remover apps da App Store e de instaladores pelo Finder, que pede a senha | não |
| Notificações | varredura agendada, alertas | não |
| Itens de Início | abrir com o Mac | não |

- O painel de permissões em Ajustes mostra o estado de cada uma ao vivo, com atalhos para o painel certo dos Ajustes do Sistema.
- O app detecta sozinho quando o Acesso Total ao Disco é concedido.
- Sem essa permissão, a varredura agendada mostra um cartão de aviso.

### 3.6 Build local, sem binário distribuído [proposta]

- O app roda no Mac de quem compila. Não há DMG, notarização, Developer ID, Mac App Store, cask do Homebrew nem atualização automática.
- Sem sandbox, porque precisa ler `~/Library` de outros apps, chamar `launchctl` e remover apps.
- Compilado pelo Xcode ou pelo `xcodebuild` a partir deste repositório e instalado em `/Applications`. Atualizar o app é compilar de novo.
- Assinado com um certificado "Apple Development" (Apple ID gratuito no Xcode). O macOS guarda as permissões (Acesso Total ao Disco, Automação) presas à identidade da assinatura. Com assinatura ad hoc, essa identidade muda a cada build e as permissões precisariam ser concedidas de novo.

---

## 4. Design no padrão do macOS 27

### 4.1 Estrutura da janela

- `NavigationSplitView`:
  - barra lateral com os 12 canais (00 a 11), cada um com um SF Symbol e o nome;
  - área de conteúdo com a lista do canal;
  - inspetor à direita, o painel **Selecionado** (seção 4.2).
- Barra de ferramentas uniforme do macOS 27, com materiais Liquid Glass, contendo:
  - o seletor de disco (Space Lens e Grandes e Antigos);
  - o botão Escanear de novo;
  - a busca e os filtros do canal.
- Na barra lateral:
  - um selo no canal indica achados;
  - um medidor do disco de inicialização fica no rodapé e abre o canal 11 ao ser clicado.
- A janela se adapta a tamanhos pequenos: o inspetor recolhe e a barra lateral vira só ícones.

### 4.2 Padrão comum dos canais de limpeza

- Lista à esquerda com caixas de marcação, tamanho de cada item e expansão pasta por pasta.
- Inspetor **Selecionado**:
  - total em bytes e número de itens;
  - barra de capacidade;
  - "Destino: Lixeira";
  - o botão principal do canal (Limpar, Remover, Desinstalar, Esvaziar, Atualizar tudo, Rodar a revisão).
- Menu de contexto da linha:
  - Mostrar no Finder;
  - Pré-visualizar (Quick Look);
  - Proteger (P).

### 4.3 Fluxos de confirmação

- A confirmação é uma folha (sheet) com o resumo: quantos itens, quanto espaço, destino e exceções.
- Clicar fora ou apertar Esc fecha a folha.
- Durante a limpeza, o progresso mostra o item atual, a contagem e o caminho.
- Ao final, uma tela de "Limpeza concluída" mostra o espaço liberado e um som opcional.

### 4.4 Elementos visuais

| Elemento | macOS 27 |
|---|---|
| Número grande | número grande na fonte do sistema (SF Pro Rounded, monoespaçada nos dígitos) |
| Barra de progresso | `ProgressView` e `Gauge` nativos |
| Medidores de CPU, memória e disco | `Gauge` em estilo de capacidade |
| Anéis do Space Lens | gráfico sunburst desenhado em `Canvas`, com a cor de destaque |
| Botão de segurar | botão de destaque com preenchimento progressivo e feedback háptico no trackpad |
| Cor do app | cor de destaque escolhida em Ajustes, que tinge o app e o ícone do Dock (camadas do ícone no modo tingido) |
| Tema Claro/Escuro/Sistema | Claro, Escuro ou seguir o sistema |

### 4.5 Acessibilidade

- VoiceOver em todos os canais. O Space Lens tem uma visão alternativa em lista (pasta, tamanho, %), navegável pelas setas.
- Uso completo pelo teclado.
- Reduzir Movimento acalma as animações.
- Aumentar Contraste e a transparência reduzida são respeitados (Liquid Glass mais opaco).

### 4.6 Idiomas e sons

- Idiomas: português (Brasil) e inglês. O app segue o idioma do sistema, e a troca em Ajustes vale na hora, sem reiniciar.
- Sons: um clique nos botões principais e um som ao terminar uma limpeza ou instalação. Dá para desligar em Ajustes › Sistema.

---

## 5. Canais

### Atalhos de teclado

| Atalho | Canal |
|---|---|
| ⌘0 | 00 Início |
| ⌘1 | 01 Lixo do Sistema |
| ⌘2 | 02 Space Lens |
| ⌘3 | 03 Grandes e Antigos |
| ⌘4 | 04 Desinstalador |
| ⌘5 | 05 Restos de apps |
| ⌘6 | 06 Lixeira |
| ⌘7 | 07 Atualizador de apps |
| ⌘8 | 08 Arquivos Duplicados |
| ⌘9 | 09 Itens de Início |
| ⌥⌘0 | 10 Revisão do Mac |
| ⌥⌘1 | 11 Discos |
| ⌘, | Ajustes |
| ⌘R | Escanear de novo (Desinstalador e demais canais [proposta]) |
| P | Proteger item |
| Esc | Cancelar ou fechar |
| Segurar Espaço ou Return | Confirmar exclusão permanente |

---

### 00 · Início — Varredura inteligente

- Resume o Mac em ~7 s e soma o que dá para limpar agora: o lixo do sistema (canal 01) e os restos de apps (canal 05).
- Ficam de fora, por decisão de projeto: arquivos grandes e o mapa do Space Lens.
- Lê só locais conhecidos de lixo, em paralelo, sem indexar o disco inteiro.
- Elementos da tela:
  - Número grande: GB que dá para liberar ("de lixo encontrados").
  - Progresso da varredura, com blocos de categoria (Caches, `~/.cache`, Dev, Logs) que mostram "Varrendo…" e depois o tamanho.
  - Hora da última varredura.
  - Inspetor Selecionado: tamanho, número de itens e "Vai para a Lixeira. Você confere antes de esvaziar."
  - Botão **Limpar**.
  - Barra do Macintosh HD com o uso por tipo (Pessoal, Apps, Sistema, Lixo) e o seletor **Antes / Depois** (como fica o disco depois da limpeza).
  - Medidores de CPU, memória e disco.
- Cada categoria se expande para mostrar o conteúdo e pode ser desmarcada antes de limpar.
- Limpar manda os itens marcados para a Lixeira.

### 01 · Lixo do Sistema

A varredura roda ao abrir o canal. As categorias mostram o tamanho e se expandem pasta por pasta.

| Categoria | Locais | Marcada por padrão |
|---|---|---|
| Caches de apps | `~/Library/Caches` (menos os protegidos e os de apps abertos) | sim |
| Logs | `~/Library/Logs` | sim |
| Xcode | `DerivedData`; `DeviceSupport` de iOS, watchOS, macOS e visionOS; `CoreSimulator/Caches` | sim |
| Simuladores indisponíveis do Xcode | via `xcrun simctl delete unavailable` | sim [proposta] |
| Dev | npm `~/.npm/_cacache` e `~/.npm/_npx`; pnpm `~/Library/pnpm/store`; bun `~/.bun/install/cache`; Gradle `~/.gradle/caches`; Cargo `~/.cargo/registry/cache` | sim |
| `~/.cache` | caches de ferramentas de linha de comando, menos a pasta do Hugging Face | **não** |
| Ferramentas de IA | ver abaixo | sim (caches), não (worktrees) [proposta] |
| Versões antigas de CLIs de IA | versões anteriores guardadas pelas CLIs (ex.: Claude Code), mantendo a atual | sim [proposta] |
| Downloads incompletos | `~/Downloads`: `.download`, `.crdownload`, `.part`, `.partial`, `.opdownload` | sim |
| Anexos do Mail | `~/Library/Containers/com.apple.mail/Data/Library/Mail Downloads` [proposta] | não [proposta] |
| Arquivos de atualização do iOS | `.ipsw` em `~/Library/iTunes/*Software Updates` [proposta] | sim [proposta] |
| Backups de dispositivos | `~/Library/Application Support/MobileSync/Backup` [proposta] | **não** [proposta] |
| Instaladores | `.dmg`, `.pkg` e `.zip` de apps já instalados em `~/Downloads` [proposta] | não [proposta] |
| Artefatos de build de projetos | `node_modules`, `target`, `build`, `.next`, `dist`, `Pods` em projetos parados há mais de 30 dias [proposta] | não [proposta] |

`~/.cache` fica desmarcado.

**Ferramentas de IA**

- Caches no Application Support, que os apps recriam:
  - Claude: `Cache`, `Code Cache`, `GPUCache`, `DawnWebGPUCache` e `DawnGraphiteCache`;
  - Cursor: `CachedData`, `CachedProfilesData`, `Cache`, `Code Cache`, `GPUCache`, `DawnWebGPUCache` e `DawnGraphiteCache`;
  - VS Code: `CachedData`, `CachedExtensionVSIXs`, `CachedProfilesData`, `Cache`, `Code Cache`, `GPUCache`, `DawnWebGPUCache` e `DawnGraphiteCache`.
  - Se o app dono estiver aberto, o cache aparece desmarcado.
- **Git worktrees** criados por ferramentas de código. São oferecidos só quando cumprem tudo isto:
  - ligados a um repositório e destravados;
  - sem mudanças não commitadas;
  - no branch padrão;
  - sem processo rodando dentro;
  - parados há mais de 24 h.
- Os worktrees retidos mostram o motivo: mudanças não commitadas, fora do branch padrão, travado, em uso, usado recentemente, tem submódulos ou não deu para verificar.
- A remoção é por `git worktree remove`, sem `--force`, e não passa pela Lixeira. O branch continua no repositório.
- A confirmação avisa que arquivos ignorados pelo git (como um `.env` local) saem junto.
- Exige as Command Line Tools. Sem elas, nada é removido e o app avisa.
- Nunca tocados: conversas, ajustes, memória e modelos baixados.

### 02 · Space Lens

- Mapa do disco em anéis concêntricos:
  - o centro é a pasta atual e o seu total;
  - cada anel é um nível de pasta abaixo;
  - o tamanho do arco é proporcional ao espaço.
- Interação:
  - passar o mouse mostra nome e tamanho;
  - clicar entra na pasta;
  - a trilha de navegação (breadcrumb) volta a qualquer nível.
- Lista lateral com as maiores pastas do nível (nome, tamanho, cor).
- Visão em lista acessível: pasta, tamanho e %, navegável pelas setas e lida pelo VoiceOver.
- Começa na pasta pessoal. Qualquer pasta pode ser escolhida, inclusive num disco externo, pelo seletor de disco.
- Mede em segundo plano: dá para navegar enquanto a contagem continua. Mostra o total mapeado, o número de itens e o tempo.
- Marcar itens e apertar **Remover** manda para a Lixeira. Pastas protegidas (Documentos, Biblioteca de Fotos) não podem ser removidas.
- O total pode diferir do Finder: conta só os arquivos da pasta mapeada, sem snapshots APFS.

### 03 · Grandes e Antigos

- Escopo: a pasta pessoal. Ficam de fora `Library`, a Lixeira, arquivos ocultos e apps. Pacotes (Biblioteca de Fotos, máquinas virtuais) contam como um item só.
- Tamanho mínimo padrão: 100 MB, ajustável.
- Filtros:
  - **Tipo:** vídeo, áudio, imagem, arquivo compactado, imagem de disco (`.dmg`, `.iso`), documento, outros;
  - **Idade:** qualquer, sem abrir há 3 meses, há 6 meses, há 1 ano;
  - **Ordem:** maiores primeiro, mais esquecidos primeiro, por nome.
- A idade usa a data mais recente entre a última abertura e a última modificação.
- Cada linha mostra o nome, a pasta, a idade ("há 2 anos") e o tamanho, mais o botão Mostrar no Finder.
- Nada vem marcado. **Remover** manda para a Lixeira.
- Seletor de disco para escanear um disco externo.

### 04 · Desinstalador (Apps)

- Lista os apps instalados com o tamanho do app somado ao dos restos. Escanear de novo: ⌘R.
- Ao escolher um app, o inspetor mostra o `.app` (com a versão) e "Tudo o que ele espalhou", pasta por pasta:
  - em `~/Library`: `Preferences` (`.plist`), `Caches`, `Logs`, `Application Support`, `Containers`, `Group Containers`, `Saved Application State`, `HTTPStorages`, `WebKit`, `Cookies`, `LaunchAgents`;
  - em `/Library`: `LaunchDaemons` e `PrivilegedHelperTools`, com a senha de administrador;
  - plugins e métodos de entrada vão junto com o app dono.
- Associação:
  - pelo bundle ID (ex.: `com.spotify.client`) e pelo nome, nas pastas onde os apps usam nome;
  - um app de nome mais longo do mesmo fornecedor não é confundido com um de nome mais curto.
- `Group Containers` são compartilhados entre os apps de um fornecedor, e a interface avisa antes de marcar.
- **Desinstalar** manda o app e os restos para a Lixeira. Se o app estiver aberto, pede para fechá-lo antes.
- Apps da App Store e de instaladores são removidos pelo Finder, que pede a senha (Automação do Finder).
- Remove também o ícone do app no Dock, depois de fazer backup da configuração do Dock.
- Apps de segurança: em vez de remover, aponta o desinstalador do fabricante.
- Apps da Apple nunca são removidos.

### 05 · Restos de apps

- Procura em `~/Library` arquivos com o bundle ID de apps que não estão mais instalados. Locais:
  - `Application Support`, `Caches`, `Preferences` (e `ByHost`), `Containers`, `Group Containers`;
  - `Saved Application State`, `Logs`, `HTTPStorages`, `WebKit`, `Cookies`;
  - `LaunchAgents`, `Application Scripts`.
- Agrupa os resultados por app (nome, bundle ID, tamanho).
- **Nada vem marcado**, porque achar pelo nome não prova que o app sumiu (ele pode estar em outro disco). O cabeçalho diz: "Achados pelo nome, então nada vem marcado. Revise e escolha."
- **Remover** manda para a Lixeira.
- O total entra na Varredura inteligente, mas a escolha dos itens acontece aqui.

### 06 · Lixeira

- Mostra o número de itens, o espaço ocupado e os maiores itens, com nome e data de quando foram para a Lixeira.
- Texto: "Ainda ocupando o disco. Esvaziar apaga de vez: segure a tecla até a barra encher."
- **Esvaziar** exige segurar o botão. É permanente.
- Para recuperar um item antes de esvaziar, use o Finder.

### 07 · Atualizador de apps

- Fontes:
  - **Sparkle:** lê o `SUFeedURL` de cada app e consulta o feed direto no site do fabricante;
  - **App Store:** API pública de busca da Apple, pelo bundle ID; abre a App Store na página certa;
  - **Homebrew:** API pública do Homebrew, para apps com cask; não instala fórmulas nem mexe no Homebrew do usuário;
  - **Apps Electron** que declaram onde publicam as versões (GitHub Releases ou site do fabricante).
- As consultas vão direto do Mac para essas fontes.
- A lista mostra, por app: ícone, versão atual → nova versão, fonte e o botão **Atualizar**. Há também o botão **Atualizar tudo**.
- Abre as notas de versão, no idioma em que o fabricante publicou.
- "Ignorar esta versão" esconde a versão para sempre.
- Atualização via Sparkle:
  1. baixa o DMG ou ZIP do feed;
  2. verifica a assinatura (`codesign` e Gatekeeper), e a equipe precisa ser a mesma do app instalado [proposta];
  3. troca o app com ele fechado;
  4. manda a versão antiga para a Lixeira.
- Alerta na barra de menus, no máximo uma vez por dia. Desligado por padrão.

### 08 · Arquivos Duplicados (Cópias)

- **Onde procurar:**
  - pastas padrão: Downloads, Documentos e Mesa;
  - dá para adicionar outras pastas;
  - "Incluir dependências de projetos" (`node_modules`, `Pods`, venvs) fica desligado por padrão.
- Detecção:
  1. agrupa por tamanho;
  2. compara o hash dos primeiros 64 KB;
  3. lê inteiros só os que ainda batem e compara o SHA-256.
- Nome e data não contam.
- Fica de fora:
  - arquivos menores que 1 MB;
  - ocultos e links simbólicos;
  - apps e pacotes;
  - a Biblioteca de Fotos e os caminhos da guarda.
- Hard links contam uma vez. Clones APFS aparecem com um aviso: apagar um clone quase não libera espaço.
- Em cada grupo, uma cópia fica marcada como **"Fica"** e não pode ser marcada: a mais antiga, ou a da pasta de origem. As outras vêm marcadas e podem ser desmarcadas ou pré-visualizadas. Texto: "Uma cópia sempre fica. As outras vêm marcadas."
- Filtro por tipo: vídeos, fotos, instaladores, documentos.
- **Remover** manda as cópias marcadas para a Lixeira.

**Modo Fotos parecidas**

- Acha fotos parecidas (não idênticas) nas pastas escolhidas. A Biblioteca do Fotos fica de fora.
- Mostra os grupos lado a lado e sempre mantém uma foto por grupo.
- Implementação [proposta]: assinaturas do Vision, comparadas por distância com um limiar.

### 09 · Itens de Início (Ao ligar)

- Locais:
  - `~/Library/LaunchAgents`;
  - `/Library/LaunchAgents`;
  - `/Library/LaunchDaemons`;
  - os Itens de Início que aparecem nos Ajustes do Sistema.
- Cada linha mostra o nome, o app dono, o tipo (Agente, Item de Início, Serviço do sistema), o selo **Órfão** quando o app não existe mais, e uma chave liga/desliga. Texto: "Desligar é reversível: dá para religar depois."
- Desligar roda `launchctl bootout` e move o `.plist` para uma pasta do app. Religar restaura o `.plist` e recarrega o item.
- Itens em `/Library` exigem a senha de administrador.
- Itens registrados por `SMAppService` só o macOS desliga: o app abre o painel certo dos Ajustes do Sistema.
- Um agente órfão (programa sumiu) pode ir para a Lixeira. O selo Órfão leva ao canal 05.

### 10 · Revisão do Mac

Oito tarefas. Cada uma mostra a duração típica. Nada roda sozinho.

| # | Tarefa | Senha | Observações |
|---|---|---|---|
| 1 | Limpar o cache de DNS | sim | |
| 2 | Reindexar o Spotlight | sim | a busca fica incompleta por um tempo |
| 3 | Refazer o "Abrir com" | não | |
| 4 | Refazer as pré-visualizações do Quick Look | não | |
| 5 | Refazer o banco de fontes | não | recusado com navegador aberto, e a tela diz o porquê |
| 6 | Apagar snapshots locais do Time Machine | sim | libera o espaço "purgável"; irreversível; não toca o disco de backup |
| 7 | Liberar memória inativa | sim | |
| 8 | Verificar o disco | não | só leitura; se achar erro, sugere Primeiros Socorros do Utilitário de Disco |

- O macOS pede a senha uma vez só por rodada. Texto: "O macOS pede a senha uma vez só por rodada."
- Botão **Rodar a revisão**.
- Relatório ao vivo, tarefa por tarefa. Se uma tarefa falha, o relatório mostra o motivo e permite rodar só ela de novo.
- Marcadas por padrão, Limpar o cache de DNS e Verificar o disco. [proposta]

**Modo Privacidade**

- Navegadores: Safari, Chrome, Arc, Brave, Edge e Firefox, perfil por perfil.
- Itens: histórico, cookies e cache.
- Nada vem marcado.
- Um navegador aberto é pulado.
- Favoritos e senhas nunca são tocados.

### 11 · Discos

- Um cartão por disco montado: nome, sistema de arquivos, capacidade, espaço livre e lixo:
  - a Lixeira do disco;
  - arquivos `._*` (AppleDouble, criados em exFAT, FAT e NTFS);
  - `.DS_Store`.
- Ações: **Limpar** e **Ejetar**.
- Limpar apaga de vez, porque a Lixeira do mesmo disco não liberaria nada. A confirmação avisa e exige segurar o botão. Texto: "Sai de vez: na Lixeira do mesmo disco, nada seria liberado."
- Ejetar:
  - se um app usa o disco, o app diz qual é e pede para ele fechar (como ⌘Q);
  - se houver trabalho não salvo, pergunta antes;
  - nunca força o encerramento: se o app não fecha, o disco fica montado e o usuário é avisado.
- Discos do Time Machine, somente leitura e de rede: só visualização.
- O seletor de disco no Space Lens e em Grandes e Antigos usa a mesma lista.
- Alerta opcional ao conectar um disco com lixo. Desligado por padrão.

---

## 6. Agente na barra de menus

`MenuBarExtra` em estilo janela. Pode abrir com o Mac. Fechar a janela principal mantém o agente.

Painel:

- **Sistema:**
  - CPU com o número de núcleos;
  - memória;
  - disco;
  - rede (download e upload);
  - bateria, só em MacBooks;
  - uso de GPU;
  - temperatura do chip (CPU e GPU), do SSD e da bateria, pelo sensor mais quente de cada um; em graus, marcada como dentro ou acima do esperado (chip até 95 °C, SSD até 70 °C, bateria até 40 °C); a linha some se não houver leitura.
- **"Comendo memória":** até 6 apps que mais usam memória, com ícone e o botão **Encerrar**. Encerrar pede ao app para fechar como o "Encerrar" do Dock, e o app pode pedir para salvar. Os botões ficam fixos enquanto a lista rola.
- **Ações rápidas:**
  - Limpar lixo, com a mesma guarda do app;
  - Esvaziar Lixeira, segurando o botão;
  - Abrir o app.
- **Espaço liberado:** total desde a primeira limpeza, com marcos em 10, 50, 100 e 500 GB e 1 TB.
- **Manter a tela acordada:** por um tempo definido ou até desligar. O ícone muda quando está ativo.
- **Limpar a tela:** tela cheia preta ou branca para limpar o monitor. Segurar Esc por 3 s sai.
- Atualiza a cada 2 s com o painel aberto. Fechado, mantém só um resumo leve, com meta de < 1% de CPU.
- Liberar memória inativa também fica no painel. [proposta]

---

## 7. Varredura agendada e limpeza automática

Em Ajustes › Varredura agendada.

- Desligada por padrão.
- Frequência: semanal (escolhe o dia da semana) ou mensal (escolhe um dia de 1 a 28).
- Período: manhã, tarde ou noite. O sistema escolhe a hora exata dentro dele.
- Mínimo para notificar: 1 GB por padrão. Abaixo disso, não há notificação.
- Roda só com o app aberto ou na barra de menus, sem agente em segundo plano. Ajustes oferece "abrir com o Mac".
- Se o Mac estava dormindo ou desligado na hora marcada, roda uma vez assim que possível.
- Na bateria ou no Modo de Pouca Energia, espera.
- Por padrão não remove nada. A notificação abre o Início com o resultado.
- **Limpeza automática:**
  - desligada por padrão, e exige aceitar um termo na primeira vez;
  - depois de cada varredura agendada, remove só os caches que os apps recriam e deixa o que está em uso ou não dá para verificar;
  - informa o que removeu;
  - o destino é definido em Ajustes (Lixeira por padrão), e a interface lembra que o espaço só volta quando a Lixeira é esvaziada.

---

## 8. Ajustes (⌘,)

Janela de Ajustes nativa, com grupos nomeados em duas colunas.

- **Geral:**
  - idioma (Português ou English, aplicado na hora);
  - tema (Claro, Escuro ou Sistema);
  - cor de destaque, que também tinge o ícone do app e do Dock;
  - abrir com o Mac;
  - mostrar o agente na barra de menus.
- **Sistema:** sons.
- **Permissões:** painel ao vivo, conforme a seção 3.5.
- **Varredura agendada** e **Limpeza automática**, conforme a seção 7.
- **Alertas:**
  - disco com lixo conectado (desligado por padrão);
  - atualizações de apps, no máximo uma vez por dia (desligado por padrão).
- **Itens protegidos:** lista com a opção de remover a proteção.
- **Onde procurar (Cópias):** pastas e a chave de dependências de projetos.
- **Espaço liberado:** totais por canal.
- **Diagnóstico:**
  - relatório copiável com o estado das permissões e das últimas varreduras, sem nomes de arquivo;
  - os avisos levam à correção.
- **Sobre:**
  - versão;
  - Revisar boas-vindas;
  - atalhos de teclado.

---

## 9. Boas-vindas

- Tour em 6 passos.
- Detecta quando o Acesso Total ao Disco é concedido.
- Pode ser revisto em Ajustes.

---

## 10. Fora do escopo

- Tudo o que é exclusivo do Windows.
- Tudo o que só existe para vender um produto ou distribuir binários:
  - chave de licença, período de teste de 7 dias, ativação e pagamento;
  - DMG, notarização, Developer ID, Mac App Store e cask do Homebrew;
  - atualização automática do próprio app (Sparkle) e "Procurar atualizações…";
  - envio de feedback.
- Antimalware.
- Limpeza de registro, "turbinar memória" e atualização de drivers.

---

## 11. Skills instaladas (find-skills)

Instaladas no projeto em 12/12/2026 com `npx skills add <skill> -y`. Os números de instalações vêm do skills.sh na mesma data.

| Skill | Para quê | Instalações |
|---|---|---|
| `twostraws/swiftui-agent-skill@swiftui-pro` | boas práticas de SwiftUI | 41,6 mil |
| `avdlee/swift-concurrency-agent-skill@swift-concurrency` | Swift 6 e concorrência estruturada (varreduras paralelas) | 18,5 mil |
| `dimillian/skills@swiftui-performance-audit` | auditoria de desempenho de SwiftUI | 11,4 mil |
| `twostraws/swift-testing-agent-skill@swift-testing-pro` | testes com Swift Testing | 11,6 mil |
| `dimillian/skills@swiftui-liquid-glass` | APIs de Liquid Glass | 7 mil |
| `ehmo/platform-design-skills@macos-design-guidelines` | diretrizes de design do macOS (HIG) | 5,4 mil |
| `getsentry/mobilebuildmcp@mobilebuildmcp` | compilar, rodar e testar pelo terminal (antigo `xcodebuildmcp`; depende do servidor MCP MobileBuildMCP) | 1,3 mil |

---

## 12. Decisões em aberto

1. **Nome do app:** "MacClean" é provisório.
2. ~~**Itens marcados por padrão**~~ — decidido em 14/12/2026: as linhas [proposta] da seção 5, canal 01, ficam como propostas. Na mesma data: um worktree está "no branch padrão" quando todo commit dele já está no branch padrão (`git merge-base --is-ancestor`), porque o git não deixa dois worktrees no mesmo branch; e, sem Acesso Total ao Disco, a varredura abre os contêineres dos outros apps e deixa o macOS pedir a permissão.
3. **Idioma dos menus padrão:** a janela, os Ajustes e os canais no menu Visualizar trocam de idioma na hora. Os menus que vêm do AppKit (app, Editar, Janela e os itens do sistema em Visualizar) trocam só ao abrir o app de novo, e os Ajustes avisam. Recriar esses menus à mão traria a troca na hora, ao custo de manter a tradução deles: decidir se vale.
4. **Memória só na barra de menus:** a meta de 30 MB não é atingível com a cena `Window` do SwiftUI, que guarda cerca de 20 MB da janela depois de fechada (medido na Fase QA-A: 60 MB no app, 41 MB num app mínimo). Uma janela do AppKit solta ao fechar dá cerca de 31 MB num app mínimo. Decidir na Etapa 15 entre trocar a janela principal por uma do AppKit, que o SwiftUI continua desenhando por dentro, ou subir a meta.
5. **Mais dados pessoais na guarda:** Notas (`group.com.apple.notes`), Contatos (`Application Support/AddressBook`), `~/Library/Calendars` e `~/Library/Safari` não estão na lista da seção 3.2 e passam pela guarda (achado X8 da Fase QA-A). Decidir se entram na lista fixa; o Safari precisa conversar com o modo Privacidade da Etapa 13, que limpa histórico e cache por perfil.
