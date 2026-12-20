#!/bin/sh
# Testes de integração com mocks de pm e settings. Falha ao primeiro erro.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
export PATH="$ROOT/tests/fake_bin:$PATH"
export FAKE_STATE="$TMP/state"
export BACKUP_FILE="$TMP/backup.txt"
export SETTLE_SECONDS=0
export UI_DUMP="$TMP/ui.xml"
mkdir -p "$FAKE_STATE"
PILULA=com.android.internal.systemui.navbar.hidegestural

afirmar() { [ "$1" = "$2" ] || { echo "FALHOU: $3 (esperado=$2 obtido=$1)"; exit 1; }; }
afirmar_contem() { echo "$1" | grep -qF "$2" || { echo "FALHOU: saída não contém '$2'"; exit 1; }; }

preparar_estado() {
  printf '%s\n' com.facebook.katana com.motorola.gamemode com.outro.app > "$FAKE_STATE/packages"
  printf '%s\n' "peak_refresh_rate=120" "screen_off_timeout=15000" > "$FAKE_STATE/settings_system"
  printf '%s\n' "animator_duration_scale=1.0" "disable_window_blurs=0" \
    "development_settings_enabled=1" "adb_enabled=1" > "$FAKE_STATE/settings_global"
  printf '%s\n' "doze_enabled=0" "search_all_entrypoints_enabled=1" > "$FAKE_STATE/settings_secure"
  printf '%s\n' "[x] com.android.internal.systemui.navbar.gestural" "[ ] $PILULA" > "$FAKE_STATE/overlays"
  : > "$FAKE_STATE/actions"
  rm -f "$BACKUP_FILE"
}

preparar_estado
saida=$(DRY_RUN=1 sh "$ROOT/debloat.sh" --dry-run)
afirmar_contem "$saida" "[dry-run] pm uninstall -k --user 0 com.facebook.katana"
afirmar "$(cat "$FAKE_STATE/actions")" "" "dry-run não deve executar ações"
afirmar "$(test -f "$BACKUP_FILE" && echo sim || echo nao)" "nao" "dry-run não deve gravar backup"

preparar_estado
sh "$ROOT/debloat.sh" >/dev/null
afirmar "$(grep -c com.facebook.katana "$FAKE_STATE/actions")" "1" "pacote conservador desativado uma vez"
afirmar "$(grep -c com.motorola.gamemode "$FAKE_STATE/actions")" "0" "opcional não desativado sem flag"
afirmar "$(grep -c com.outro.app "$FAKE_STATE/actions")" "0" "pacote fora da lista intocado"
afirmar "$(grep '^system peak_refresh_rate ' "$BACKUP_FILE" | cut -d' ' -f3)" "120" "backup guarda valor original"
afirmar "$(settings get system screen_off_timeout)" "30000" "setting existente aplicado"
afirmar "$(settings get global ambient_enabled)" "null" "chave inexistente não é criada"
afirmar "$(grep -c -E "overlay|tap" "$FAKE_STATE/actions")" "0" "pílula intocada sem flag"
afirmar "$(settings get global development_settings_enabled)" "1" "opções do desenvolvedor intocadas sem flag"

preparar_estado
saida=$(sh "$ROOT/debloat.sh" --dry-run --esconder-pilula --desligar-dev)
afirmar_contem "$saida" "[dry-run] tocar em hide_button"
afirmar_contem "$saida" "[dry-run] settings put global adb_enabled 0"
afirmar "$(cat "$FAKE_STATE/actions")" "" "dry-run das flags não executa ações"

preparar_estado
touch "$FAKE_STATE/ui_scroll_needed"
sh "$ROOT/debloat.sh" --esconder-pilula >/dev/null
afirmar "$(grep -c "^\[x\] $PILULA\$" "$FAKE_STATE/overlays")" "1" "pílula escondida pela tela (após rolar)"
afirmar "$(grep "tap hide" "$FAKE_STATE/actions")" "tap hide cts=0" \
  "Circle to Search desligado enquanto Hide é tocado"
afirmar "$(settings get secure search_all_entrypoints_enabled)" "1" "Circle to Search religado"
afirmar "$(grep "^overlay $PILULA " "$BACKUP_FILE")" "overlay $PILULA disabled" "backup guarda o overlay"
sh "$ROOT/debloat.sh" --esconder-pilula >/dev/null
afirmar "$(grep -c "tap hide" "$FAKE_STATE/actions")" "1" "segunda execução não toca em Hide de novo"
saida=$(sh "$ROOT/debloat.sh" --dry-run --esconder-pilula)
case "$saida" in *search_all_entrypoints_enabled*)
  echo "FALHOU: pílula já escondida não deve mexer no Circle to Search"; exit 1 ;;
esac
sh "$ROOT/revert.sh" >/dev/null
afirmar "$(grep -c "^\[ \] $PILULA\$" "$FAKE_STATE/overlays")" "1" "revert mostra a pílula pela tela"

preparar_estado
printf '%s\n' 1 > "$FAKE_STATE/taps_perdidos"
sh "$ROOT/debloat.sh" --esconder-pilula >/dev/null
afirmar "$(grep -c "tap hide" "$FAKE_STATE/actions")" "2" "toque perdido é repetido"
afirmar "$(grep -c "^\[x\] $PILULA\$" "$FAKE_STATE/overlays")" "1" "pílula escondida na segunda tentativa"

preparar_estado
printf '%s\n' 1 2 3 > "$FAKE_STATE/taps_perdidos"
saida=$(sh "$ROOT/debloat.sh" --esconder-pilula)
afirmar_contem "$saida" "FAIL overlay $PILULA"
case "$saida" in *"on   overlay"*) echo "FALHOU: não pode dizer 'on' sem o overlay ativo"; exit 1 ;; esac
afirmar "$(grep -c "^overlay " "$BACKUP_FILE" 2>/dev/null || true)" "0" "toques perdidos não gravam backup"
rm -f "$FAKE_STATE/taps_perdidos"

preparar_estado
touch "$FAKE_STATE/ui_sem_botoes"
saida=$(sh "$ROOT/debloat.sh" --esconder-pilula)
rm -f "$FAKE_STATE/ui_sem_botoes"
afirmar_contem "$saida" "FAIL hide_button"
afirmar "$(settings get secure search_all_entrypoints_enabled)" "1" "Circle to Search religado mesmo com falha"
afirmar "$(grep -c "^overlay " "$BACKUP_FILE" 2>/dev/null || true)" "0" "falha não grava backup do overlay"

preparar_estado
sh "$ROOT/debloat.sh" --desligar-dev >/dev/null
afirmar "$(settings get global development_settings_enabled)" "0" "opções do desenvolvedor desligadas"
afirmar "$(settings get global adb_enabled)" "0" "depuração USB desligada"
afirmar "$(settings get global disable_window_blurs)" "1" "blur continua desligado"
afirmar "$(tail -n 1 "$BACKUP_FILE" | cut -d' ' -f2)" "adb_enabled" "adb_enabled é o último passo"

preparar_estado
sh "$ROOT/debloat.sh" --com-opcionais >/dev/null
afirmar "$(grep -c com.motorola.gamemode "$FAKE_STATE/actions")" "1" "opcional desativado com flag"

sh "$ROOT/debloat.sh" >/dev/null
afirmar "$(grep '^system screen_off_timeout ' "$BACKUP_FILE" | cut -d' ' -f3)" "15000" "segunda execução não sobrescreve backup original"

sh "$ROOT/revert.sh" >/dev/null
afirmar "$(settings get system screen_off_timeout)" "15000" "revert restaura valor original"

rm -rf "$TMP"
echo "OK: todos os testes passaram"
