#!/bin/sh
# Testes de integração com mocks de pm e settings. Falha ao primeiro erro.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
export PATH="$ROOT/tests/fake_bin:$PATH"
export FAKE_STATE="$TMP/state"
export BACKUP_FILE="$TMP/backup.txt"
export SETTLE_SECONDS=0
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
afirmar "$(grep -c overlay "$FAKE_STATE/actions")" "0" "pílula intocada sem flag"
afirmar "$(settings get global development_settings_enabled)" "1" "opções do desenvolvedor intocadas sem flag"

preparar_estado
saida=$(sh "$ROOT/debloat.sh" --dry-run --esconder-pilula --desligar-dev)
afirmar_contem "$saida" "[dry-run] cmd overlay enable --user 0 $PILULA"
afirmar_contem "$saida" "[dry-run] settings put global adb_enabled 0"
afirmar "$(cat "$FAKE_STATE/actions")" "" "dry-run das flags não executa ações"

preparar_estado
sh "$ROOT/debloat.sh" --esconder-pilula >/dev/null
afirmar "$(grep -c "^\[x\] $PILULA\$" "$FAKE_STATE/overlays")" "1" "overlay da pílula ativado"
afirmar "$(grep "overlay enable $PILULA" "$FAKE_STATE/actions")" "overlay enable $PILULA cts=0" \
  "Circle to Search desligado enquanto o overlay é ativado"
afirmar "$(settings get secure search_all_entrypoints_enabled)" "1" "Circle to Search religado"
afirmar "$(grep "^overlay $PILULA " "$BACKUP_FILE")" "overlay $PILULA disabled" "backup guarda o overlay"
sh "$ROOT/debloat.sh" --esconder-pilula >/dev/null
afirmar "$(grep -c "overlay enable" "$FAKE_STATE/actions")" "1" "segunda execução não reativa o overlay"
saida=$(sh "$ROOT/debloat.sh" --dry-run --esconder-pilula)
case "$saida" in *search_all_entrypoints_enabled*)
  echo "FALHOU: pílula já escondida não deve mexer no Circle to Search"; exit 1 ;;
esac
sh "$ROOT/revert.sh" >/dev/null
afirmar "$(grep -c "^\[ \] $PILULA\$" "$FAKE_STATE/overlays")" "1" "revert desativa o overlay"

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
