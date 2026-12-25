#!/bin/sh
# Verilator test of the game speed (PLL reconfiguration) control.
set -e
cd "$(dirname "$0")"
verilator --binary --timing -j 2 -Wno-fatal --top-module tb -Mdir obj_dir tb.sv ../../target/pocket/am_speed.sv > build.log 2>&1 || { cat build.log; exit 1; }
./obj_dir/Vtb
