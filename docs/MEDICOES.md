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
