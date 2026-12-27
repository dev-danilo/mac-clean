<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/icon-dark.png">
  <img src="docs/assets/icon-light.png" alt="Ícone do MacClean: um foguete" width="128">
</picture>

# MacClean

Um limpador nativo para macOS: acha lixo, restos e arquivos grandes, e você revisa tudo antes de remover.

![macOS 27](https://img.shields.io/badge/macOS-27-black) ![Apple silicon](https://img.shields.io/badge/Apple_silicon-arm64-black) ![Swift 6](https://img.shields.io/badge/Swift-6-orange) ![versão 0.1.0](https://img.shields.io/badge/vers%C3%A3o-0.1.0-blue) ![licença MIT](https://img.shields.io/badge/licen%C3%A7a-MIT-green)

[Recursos](#recursos) · [Instalação](#instalação) · [Segurança](#segurança-e-privacidade) · [English](README.md)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/home-pt-dark.png">
  <img src="docs/assets/home-pt-light.png" alt="Canal Início com o lixo encontrado, o uso do disco e as categorias marcadas" width="800">
</picture>

</div>

As capturas usam dados de demonstração.

## Recursos

### Limpeza

- **Lixo do Sistema:** caches de apps, logs, caches do Xcode e de desenvolvimento, caches de ferramentas de IA e git worktrees, downloads incompletos, instaladores e pastas de build paradas.
- **Space Lens:** mapa em anéis de qualquer pasta ou disco.
- **Grandes e Antigos:** filtros por tipo, idade e tamanho.
- **Lixeira:** veja o que ocupa espaço e esvazie.
- **Duplicados:** arquivos idênticos e fotos parecidas; uma cópia sempre fica.

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/system-junk-pt-dark.png">
  <img src="docs/assets/system-junk-pt-light.png" alt="Canal Lixo do Sistema com caches de apps e logs" width="700">
</picture>
</p>

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/space-lens-pt-dark.png">
  <img src="docs/assets/space-lens-pt-light.png" alt="Canal Space Lens com o mapa em anéis do tamanho das pastas" width="700">
</picture>
</p>

### Aplicativos

- **Desinstalador:** remove o app junto com o que ele espalhou em `Library`.
- **Restos de apps:** arquivos de apps que já saíram. Nada vem marcado.
- **Atualizador:** consulta feeds Sparkle, App Store, casks do Homebrew e versões de apps Electron.
- **Itens de Início:** desliga e religa agentes e daemons.

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/uninstaller-pt-dark.png">
  <img src="docs/assets/uninstaller-pt-light.png" alt="Canal Desinstalador filtrado para apps de demonstração" width="700">
</picture>
</p>

### Sistema

- **Revisão do Mac:** cache de DNS, Spotlight, Quick Look, fontes, snapshots locais, memória e verificação do disco, além da limpeza de dados de navegação.
- **Discos:** limpa e ejeta discos montados.

### Barra de menus

Monitor do sistema com a temperatura dos componentes, apps que mais usam memória, limpeza rápida, manter a tela acordada, limpeza de tela, varredura agendada e alertas. Varredura agendada, limpeza automática e alertas vêm desligados.

#### Temperaturas

O painel mostra a temperatura atual de cada componente, na unidade da sua região, e marca como **Dentro do esperado** ou **Acima do esperado**. Vale o sensor mais quente de cada um, e a linha some quando não há leitura.

| Componente | Esperado até |
|---|---|
| Chip (CPU e GPU) | 95 °C |
| SSD | 70 °C |
| Bateria | 40 °C |

A Apple não publica limites para esses componentes, só a [faixa de temperatura ambiente de 10 a 35 °C](https://support.apple.com/102336) para MacBooks. Os limites acima são estimativas deste projeto, e uma carga pesada pode levar o chip além do limite sem que haja defeito.

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/menu-bar-pt-dark.png">
  <img src="docs/assets/menu-bar-pt-light.png" alt="Painel da barra de menus com CPU, memória, disco, rede, bateria e temperatura" width="360">
</picture>
</p>

## Requisitos

| | |
|---|---|
| Sistema | macOS 27 ou mais novo |
| Processador | Apple silicon |
| Para compilar | Xcode 27 em `/Applications` |
| Idiomas | inglês e português do Brasil |

Não roda em macOS 26 ou anterior, em Mac com Intel, no Windows nem no Linux.

## Instalação

### Download

1. Baixe o `.dmg` em [Releases](https://github.com/dev-danilo/mac-clean/releases/latest).
2. Abra o arquivo e arraste o MacClean para Aplicativos.
3. Abra o MacClean. O macOS avisa que o app não foi aberto (**"MacClean" Not Opened**), porque ele não é notarizado pela Apple. Feche o aviso sem mover o app para o Lixo.
4. Abra Ajustes do Sistema > Privacidade e Segurança, role até Segurança e clique em **Abrir Mesmo Assim**. Confirme com a sua senha. Isso só é preciso uma vez a cada versão baixada.

Se você confia no build, este comando no Terminal resolve o mesmo ao remover a marca de quarentena, o que pula a verificação do Gatekeeper para este app:

```sh
xattr -dr com.apple.quarantine /Applications/MacClean.app
```

### Compilar a partir do código

```sh
git clone https://github.com/dev-danilo/mac-clean.git
cd mac-clean
scripts/setup-signing.sh
scripts/install.sh
```

O `install.sh` compila o app, **substitui** o `/Applications/MacClean.app` se ele já existir e abre. Na primeira abertura, um tour curto explica as permissões.

<details>
<summary>Assinatura, atualização, desinstalação e problemas comuns</summary>

- **Assinatura:** o `setup-signing.sh` cria no seu chaveiro um certificado local chamado "MacClean Local Signing", para o macOS manter as permissões entre builds. Se o macOS perguntar se o `codesign` pode usar a chave, escolha Sempre Permitir. Para assinar com o seu time Apple Development, copie `Config/Local.xcconfig.example` para `Config/Local.xcconfig` e informe o ID do time.
- **Atualizar:** `git pull && scripts/install.sh`.
- **Desinstalar:** desligue "abrir com o Mac" nos Ajustes, encerre o app, apague `/Applications/MacClean.app` e `~/Library/Application Support/local.macclean` e rode `defaults delete local.macclean`. O certificado pode ser removido no Acesso às Chaves.
- **A varredura acha pouco:** conceda o Acesso Total ao Disco.
- **Permissões perdidas depois de recompilar:** rode o `setup-signing.sh` e instale de novo.
- **O build falha:** confira se o Xcode 27 está instalado e já foi aberto uma vez. Defina `DEVELOPER_DIR` se ele estiver em outro lugar.

</details>

## Permissões

| Permissão | Para quê | Sem ela |
|---|---|---|
| Acesso Total ao Disco | ler partes protegidas de `Library` | o app funciona, mas acha menos |
| Automação (Finder) | remover apps da App Store e de instaladores | esses apps não são desinstalados |
| Automação (System Events) | ler e mudar os Itens de Início | não dá para gerenciá-los |
| Notificações | varredura agendada e alertas | sem notificações |
| Item de Início | abrir com o Mac | você abre quando quiser |
| Senha de administrador | itens de `/Library` e algumas tarefas da revisão | essas ações não rodam |

## Segurança e privacidade

- Varrer só lê.
- A Lixeira é o padrão. As exceções, avisadas antes da confirmação, são: esvaziar a Lixeira, limpar discos externos, remover git worktrees e simuladores indisponíveis, apagar snapshots locais do Time Machine e apagar o histórico do Firefox.
- Apagar de vez exige segurar o botão.
- Uma guarda fixa recusa Chaves, Mail, Mensagens, a Fototeca, o iCloud Drive, pastas de outros usuários e pastas do sistema.
- Sem conta e sem telemetria. Só o Atualizador usa a rede.

## Condições de uso

O software é fornecido como está, sem garantia, conforme a [licença MIT](LICENSE). Confira a seleção antes de limpar e mantenha um backup. Quem usa responde pelo que remove. O projeto não tem vínculo com a Apple nem com os apps mostrados ou citados; as marcas são dos donos.

## Limitações conhecidas

- Os itens de segundo plano são só leitura e dependem de um formato não documentado do macOS.
- As temperaturas vêm de uma API privada do macOS, então uma atualização do sistema pode fazer as linhas sumirem.
- Dados de Notas, Contatos, Calendário e Safari não estão na lista fixa da guarda.
- As metas de memória ainda não são cumpridas só na barra de menus nem depois de passar por todos os canais ([medições](docs/MEDICOES.md)).

## Desenvolvimento

| Caminho | Conteúdo |
|---|---|
| `MacClean/` | app em SwiftUI |
| `Packages/MacCleanKit/` | scanners, núcleo de remoção e testes |
| `scripts/` | compilar, testar, instalar e medir |
| `docs/` | [especificação](docs/FUNCIONALIDADES.md), [plano](docs/PLANO-DE-IMPLEMENTACAO.md) e [QA](docs/QA.md) |

```sh
scripts/build.sh
scripts/test.sh
```

Para contribuir, abra uma issue antes, deixe o código de remoção no `CleanCore`, escreva testes que não tocam arquivos reais, use Conventional Commits e não adicione dependências.

## Licença

[MIT](LICENSE)
