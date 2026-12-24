#!/bin/sh
# Fast UI mock for lmon. For local layout work only.
# Temporarily copy this over <installed-plugin>/bin/lmon, then:
#   echo calm > /tmp/lmon-mock-state          # next poll -> calm
#   echo cpu-warning > /tmp/lmon-mock-state   # next poll -> CPU warning
#   echo cpu-critical > /tmp/lmon-mock-state  # next poll -> CPU critical/alerta
#   echo net-warning > /tmp/lmon-mock-state   # next poll -> NET warning
# The real lmon install/helper is untouched. Restore the original bin/lmon when done.
set -eu
STATE_FILE="${LMON_MOCK_STATE_FILE:-/tmp/lmon-mock-state}"
mode=$(cat "$STATE_FILE" 2>/dev/null || echo calm)
c_state=ok; c_value=0
n_state=ok; n_value=38
case "$mode" in
  cpu-warning)  c_state=warning; c_value=80 ;;
  cpu-critical|cpu-alert) c_state=critical; c_value=100 ;;
  net-warning)  n_state=warning; n_value=160 ;;
  net-critical) n_state=critical; n_value=300 ;;
esac
now=$(date -u +%Y-%m-%dT%H:%M:%SZ)
printf '{"time":"%s","exit_code":0,"columns":[' "$now"
printf '{"id":"N","head":"NET","value":%s,"state":"%s"},' "$n_value" "$n_state"
printf '{"id":"G","head":"GTW","value":0,"state":"ok"},'
printf '{"id":"C","head":"CPU","value":%s,"state":"%s"},' "$c_value" "$c_state"
printf '{"id":"L","head":"RUN","value":0,"state":"ok"},'
printf '{"id":"M","head":"MEM","value":41,"state":"ok"},'
printf '{"id":"I","head":"IOW","value":0,"state":"ok"},'
printf '{"id":"T","head":"C°","value":null,"state":"no_sensor"},'
printf '{"id":"U","head":"DSK","value":38,"state":"ok"},'
printf '{"id":"S","head":"SWP","value":0,"state":"ok"}'
printf ']}\n'
