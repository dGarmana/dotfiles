#!/bin/sh
# Prints the top 3 apps by live CPU use (1 s sample), grouped by name, as "% of whole CPU":
#   chrome 4
#   orca-ide 2
n=$(nproc)
top -b -n 2 -d 1 -w 512 | awk -v n="$n" '
  /^top -/ { it++ ; next }
  it == 2 && $1 ~ /^[0-9]+$/ { c[$12] += $9 }
  END { for (k in c) if (c[k] / n >= 0.5) printf "%s %.0f\n", k, c[k] / n }' | sort -k2 -nr | head -3
