#!/bin/bash
# timeline.sh AGENT MODEL PHASE EVENT [NOTE] : append one event with the fixed schema
source "$(dirname "$0")/lib.sh"
[ $# -ge 4 ] || { echo "usage: timeline.sh AGENT MODEL PHASE EVENT [NOTE]" >&2; exit 1; }
tl "$@"
