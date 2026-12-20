#!/bin/sh
# Toca em Show/Hide da barra de gestos na tela de Configurações da Motorola.
# A escolha fica em hide_gesture_pill (provedor com.motorola.android.providers.settings),
# que o shell não pode escrever, e o sistema reaplica o overlay da pílula a partir dela.
# Por isso "cmd overlay enable/disable" não persiste e o script usa a tela.

NAV_SETTINGS_ACTIVITY='com.android.settings/.Settings$GestureNavigationSettingsActivity'
UI_DUMP="${UI_DUMP:-/data/local/tmp/best-edge-ui.xml}"
SETTLE_SECONDS="${SETTLE_SECONDS:-2}"

# Imprime "x y" do centro do botão com o resource-id dado, ou nada se não estiver na tela.
button_center() {
  grep -oE "<node[^>]*resource-id=\"com.android.settings:id/$1\"[^>]*>" "$UI_DUMP" 2>/dev/null |
    grep -oE 'bounds="[^"]*"' | grep -oE '[0-9]+' | paste -s -d ' ' - | {
    read -r x1 y1 x2 y2
    [ -n "$y2" ] && echo "$(((x1 + x2) / 2)) $(((y1 + y2) / 2))"
  }
}

# Rola usando o tamanho do nó raiz, para funcionar em retrato ou paisagem.
scroll_down() {
  dims="$(grep -oE 'bounds="\[0,0\]\[[0-9]+,[0-9]+\]"' "$UI_DUMP" | head -n 1 |
    grep -oE '[0-9]+' | tail -n 2 | tr '\n' ' ')"
  read -r w h <<EOF
$dims
EOF
  [ -n "$h" ] || return 1
  input swipe $((w / 2)) $((h * 4 / 5)) $((w / 2)) $((h / 5)) 300
}

find_button() {
  for _ in 1 2 3 4 5 6; do
    uiautomator dump "$UI_DUMP" >/dev/null 2>&1
    pos="$(button_center "$1")"
    [ -n "$pos" ] && { echo "$pos"; return 0; }
    scroll_down || return 1
    sleep 1
  done
  return 1
}

# 1 = overlay da pílula no estado esperado (hide_button: ativo; show_button: inativo).
nav_pill_matches() {
  if [ "$1" = "hide_button" ]; then
    overlay_enabled "$NAV_HIDE_OVERLAY"
  else
    ! overlay_enabled "$NAV_HIDE_OVERLAY"
  fi
}

open_and_tap() {
  am start -f 0x10008000 -n "$NAV_SETTINGS_ACTIVITY" >/dev/null 2>&1
  sleep "$SETTLE_SECONDS"
  if ! pos="$(find_button "$1")"; then
    log "FAIL $1 não encontrado na tela"
    return 1
  fi
  # shellcheck disable=SC2086 # pos é "x y"
  input tap $pos
  sleep "$SETTLE_SECONDS"
}

# Uso: tap_nav_option hide_button | show_button
# Confere o overlay depois do toque: no edge 60 pro um toque durante a animação de
# abertura da tela se perde, e o script dizia "on" sem nada mudar.
tap_nav_option() {
  if [ "$DRY_RUN" = "1" ]; then
    log "[dry-run] tocar em $1 (Configurações > Navegação por gestos)"
    return 0
  fi
  for _ in 1 2 3; do
    open_and_tap "$1" || break
    nav_pill_matches "$1" && { input keyevent HOME; return 0; }
  done
  input keyevent HOME
  log "FAIL overlay $NAV_HIDE_OVERLAY não mudou após tocar em $1"
  return 1
}
