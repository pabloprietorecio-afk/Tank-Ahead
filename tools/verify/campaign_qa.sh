#!/usr/bin/env bash
set -euo pipefail

python3 tools/verify/menu_catalog.py
logs=$(mktemp -d)
run_check() {
  local scenario=$1 scene=$2 marker=$3
  shift 3
  local output="$logs/$scenario.log"
  local frame_guard=(--quit-after 20000)
  # Los reinicios incluyen una espera real de cierre: el límite de cuadros
  # virtuales puede terminar el proceso antes de verificarla. timeout 180
  # sigue siendo obligatorio y también se exige el marcador de éxito.
  if [[ "$scene" == mission_retry ]]; then frame_guard=(); fi
  XDG_DATA_HOME="$logs/$scenario" timeout 180 godot --headless --fixed-fps 60 \
    "res://tools/verify/$scene.tscn" "${frame_guard[@]}" -- "$@" > "$output" 2>&1 || { rc=$?; cat "$output"; echo "QA_EXIT $scenario status=$rc" >&2; return 1; }
  if grep -q '^SCRIPT ERROR' "$output" || ! grep -q "^$marker" "$output"; then
    cat "$output"
    return 1
  fi
  grep -E "^($marker|RETRY_BENCH|RETRY_REPAIRED_MS)" "$output"
}
for layout in standard wide tablet; do
  run_check "$layout" menu_audit MENU_AUDIT_OK "--$layout"
done
for kind in assault base_alert boss breakthrough defend destroy infiltration liberate night_route rail_escort recon rescue sabotage sink; do
  run_check "$kind" mission_retry MISSION_RETRY_OK "$kind" restart
done
run_check arcade mission_retry MISSION_RETRY_OK base_alert restart arcade

run_check fog-hud fog_hud_check FOG_HUD_OK
run_check fog-150m fog_hud_check FOG_GOALS_OK --complete --drive-exit
run_check africa-fog night_check PASS 9 africa fog
run_check kursk-fog night_check PASS 9 kursk fog
run_check world-maps mission_maps_world_check MISSION_MAPS_WORLD_OK
run_check puerto-africa merchant_port_check MERCHANT_PORT_OK
run_check puerto-normandia merchant_port_check MERCHANT_PORT_OK --normandy
