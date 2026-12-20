# Android Debloat (Motorola, sem root)

Scripts de shell que desativam pacotes para o usuário 0 e aplicam ajustes de `settings`. Não exigem root. Funcionam via ADB no PC ou via aShell/Shizuku no próprio aparelho.

## Arquivos

| Caminho | Função |
|---|---|
| `debloat.sh` | Desativa pacotes e aplica os ajustes. Aceita `--dry-run`, `--com-opcionais`, `--esconder-pilula` e `--desligar-dev` |
| `revert.sh` | Reinstala os pacotes para o usuário 0 e restaura os valores do backup |
| `lib/common.sh` | Funções compartilhadas: pacotes, settings, backup e leitura das listas |
| `packages/conservative.txt` | Pacotes sem perda funcional esperada |
| `packages/optional.txt` | Pacotes que só entram com `--com-opcionais` |
| `settings/tuning.txt` | Ajustes no formato `namespace chave valor` |
| `tests/test_debloat.sh` | Testes de integração com mocks nomeados de `pm`, `settings` e `cmd` |

## Como usar

Pelo PC (ADB com depuração USB ativa):

1. `adb push . /sdcard/mm-android-debloat`
2. `adb shell sh /sdcard/mm-android-debloat/debloat.sh --dry-run` (só mostra o que faria)
3. `adb shell sh /sdcard/mm-android-debloat/debloat.sh` (aplica)

Pelo aparelho (aShell com Shizuku autorizado):

1. Copie a pasta para `/sdcard/mm-android-debloat`.
2. Rode `sh /sdcard/mm-android-debloat/debloat.sh --dry-run`.
3. Rode `sh /sdcard/mm-android-debloat/debloat.sh`.

Para incluir o `com.motorola.gamemode`, adicione `--com-opcionais` ao comando.

Para reverter tudo: `sh /sdcard/mm-android-debloat/revert.sh`.

### Flags extras

- `--esconder-pilula`: esconde a pílula da navegação por gestos sem desligar o Circle to Search. A tela da Motorola bloqueia o "Hide" quando o Circle to Search está ligado. O script desliga o Circle to Search, abre Configurações > Navegação por gestos, toca em **Hide** e religa o valor original. Ele usa a tela porque a escolha fica numa configuração da Motorola que o shell não pode escrever (`cmd overlay` não persiste). Não mexa no celular durante esse passo, e deixe a tela desbloqueada. Sem a pílula, o toque longo embaixo não abre mais o Circle to Search; veja "Circle to Search pela traseira".
- `--desligar-dev`: desliga as opções do desenvolvedor e a depuração USB pelo `settings`, como último passo. Pela tela de Configurações, desligar as opções do desenvolvedor volta `disable_window_blurs` ao padrão e o blur volta; pelo script, o blur continua desligado. **A conexão ADB (ou a sessão do Shizuku) cai no fim.** Para rodar o script de novo, ative as opções do desenvolvedor e a depuração.

Exemplo com tudo: `adb shell sh /sdcard/mm-android-debloat/debloat.sh --esconder-pilula --desligar-dev`.

### Circle to Search pela traseira (manual)

O sistema não deixa nenhum comando de shell abrir o Circle to Search, e o Quick Launch da Motorola não tem essa ação. O caminho é o app [MiCTS](https://github.com/parallelcc/MiCTS) (GPL-3.0, sem root): abrir o app já abre o Circle to Search.

1. Deixe o Google como app de assistente digital.
2. Instale o APK da [última release do MiCTS](https://github.com/parallelcc/MiCTS/releases/latest) (`adb install MiCTS_<versão>.apk`).
3. Configurações → Sistema → Gestos → Quick Launch: ative e escolha **Open App → MiCTS**.
4. Dê dois toques na parte de cima da traseira com qualquer app aberto.

## Antes de rodar

- Rode sempre `--dry-run` primeiro e revise a lista de ações.
- O backup é gravado em `/sdcard/mm-debloat-backup.txt` apenas na primeira alteração de cada chave. Uma segunda execução não sobrescreve os valores originais.
- Chaves que não existem no seu aparelho são puladas e registradas na saída. A lista foi escrita sem validação em um Motorola específico, então algumas chaves podem não existir.

## Observações sobre os ajustes

- `global disable_window_blurs 1`: a opção fica em Opções do desenvolvedor. Se você desativar as opções do desenvolvedor pela tela de Configurações, o Android restaura o valor padrão. Para desligar as opções do desenvolvedor e manter o blur desligado, use `--desligar-dev`.
- `system peak_refresh_rate 60`: força 60 Hz. Economiza bateria, mas a animação fica menos fluida.
- `global dropbox_*`: efeito pequeno, serve só para reduzir gravação de logs.
- `global ble_scan_*` e `location_background_throttle_interval_ms`: reduzem varreduras e consultas de localização em segundo plano. Apps de rastreamento podem atualizar com menos frequência.

## Atenção nos pacotes

- `com.android.hotwordenrollment.okgoogle` e `.xgoogle`: desativam o "Ok Google" por voz. Assistente por botão continua funcionando.
- `com.motorola.ccc.mainplm` e `com.motorola.motocare`: não validei a função de cada um. Confirme no seu aparelho antes de remover.
- `com.motorola.gamemode` (opcional): Moto Gametime. Remove o modo jogo da Motorola; jogos continuam funcionando normalmente.

## Testes

```sh
sh tests/test_debloat.sh
```

Os testes usam mocks em `tests/fake_bin/` e não tocam em nenhum aparelho.

## Licença

GPL-3.0. Veja o arquivo `LICENSE`.
