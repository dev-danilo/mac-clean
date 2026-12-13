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

Notas:

- Etapa 2: o código novo ainda não roda no app. A diferença para a Etapa 1 vem do buffer de desenho da janela, cerca de 10 MB na categoria Malloc Large do `footprint` (1960 × 1280 pixels × 4 bytes).
- Ainda falta a medição só na barra de menus, com a janela fechada.
