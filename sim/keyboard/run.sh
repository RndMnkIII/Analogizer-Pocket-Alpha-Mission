#!/bin/sh
# Verilator test of the PS/2 keyboard decoder.
set -e
cd "$(dirname "$0")"
verilator --binary --timing -j 2 -Wno-fatal --top-module tb -Mdir obj_dir tb.sv ../../target/pocket/am_keyboard.sv > build.log 2>&1 || { cat build.log; exit 1; }
./obj_dir/Vtb
