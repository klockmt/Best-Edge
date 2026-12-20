#!/bin/sh
# Remove pacotes para o usuário 0 e aplica ajustes de settings, sem root.
# Uso: sh debloat.sh [--dry-run] [--com-opcionais] [--esconder-pilula] [--desligar-dev]
# Execução: adb shell sh /sdcard/mm-android-debloat/debloat.sh (PC) ou via aShell/Shizuku.

HERE="$(cd "$(dirname "$0")" && pwd)"
. "$HERE/lib/common.sh"
. "$HERE/lib/navbar_ui.sh"

INCLUIR_OPCIONAIS=0
ESCONDER_PILULA=0
DESLIGAR_DEV=0

parse_args() {
  for arg in "$@"; do
    case "$arg" in
      --dry-run) DRY_RUN=1 ;;
      --com-opcionais) INCLUIR_OPCIONAIS=1 ;;
      --esconder-pilula) ESCONDER_PILULA=1 ;;
      --desligar-dev) DESLIGAR_DEV=1 ;;
      *) log "argumento desconhecido: $arg"; exit 2 ;;
    esac
  done
}

disable_list() {
  read_list "$1" | while IFS= read -r pacote; do
    disable_package "$pacote"
  done
}

apply_tuning() {
  read_list "$HERE/settings/tuning.txt" | while read -r ns key valor; do
    set_setting "$ns" "$key" "$valor"
  done
}

# A Motorola desativa o "Hide" da barra de gestos com o Circle to Search ligado.
# Sequência validada no edge 60 pro: desliga o Circle to Search, toca em Hide,
# religa o valor original (o Circle to Search volta mesmo se o toque falhar).
hide_nav_pill() {
  if overlay_enabled "$NAV_HIDE_OVERLAY"; then
    log "keep overlay $NAV_HIDE_OVERLAY"
    return 0
  fi
  cts="$(settings get secure search_all_entrypoints_enabled)"
  [ "$cts" = "1" ] && run_cmd settings put secure search_all_entrypoints_enabled 0
  if tap_nav_option hide_button; then
    backup_setting overlay "$NAV_HIDE_OVERLAY" disabled
    log "on   overlay $NAV_HIDE_OVERLAY"
  fi
  [ "$cts" = "1" ] && run_cmd settings put secure search_all_entrypoints_enabled 1
  return 0
}

# Pelo settings, sem a tela de Configurações: a tela volta disable_window_blurs ao padrão.
# adb_enabled por último porque derruba a sessão ADB/Shizuku que roda este script.
disable_developer_options() {
  set_setting global development_settings_enabled 0
  set_setting global adb_enabled 0
}

main() {
  parse_args "$@"
  if ! command -v pm >/dev/null 2>&1 || ! command -v settings >/dev/null 2>&1; then
    log "pm/settings indisponíveis neste shell"
    exit 1
  fi
  log "== pacotes (conservadores) =="
  disable_list "$HERE/packages/conservative.txt"
  if [ "$INCLUIR_OPCIONAIS" = "1" ]; then
    log "== pacotes (opcionais) =="
    disable_list "$HERE/packages/optional.txt"
  fi
  log "== settings =="
  apply_tuning
  if [ "$ESCONDER_PILULA" = "1" ]; then
    log "== pílula de navegação =="
    hide_nav_pill
  fi
  log "backup: $BACKUP_FILE"
  if [ "$DESLIGAR_DEV" = "1" ]; then
    log "== opções do desenvolvedor (a conexão ADB cai aqui) =="
    disable_developer_options
  fi
}

main "$@"
