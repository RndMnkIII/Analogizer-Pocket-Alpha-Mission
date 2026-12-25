#!/bin/sh
# Verilator test of the Y/C encoder and of its per clock settings.
# Verilator does not take an initialised unpacked wire, so the sine table of the
# simulated copy of the encoder is a localparam, and its shift loop is unrolled:
# Verilator loses later field assignments to an array element copied as a whole, so
# only the fields that rely on that copy are shifted.
set -e
cd "$(dirname "$0")"
mkdir -p obj_dir
sed -e 's/^wire signed \[10:0\] chroma_SIN_LUT\[256\]/localparam logic signed [10:0] chroma_SIN_LUT[256]/' \
    -e '/for (logic \[3:0\] x = 0/,+2c\
phase[2].u <= phase[1].u; phase[2].v <= phase[1].v; phase[3].u <= phase[2].u; phase[3].v <= phase[2].v;' \
    ../../analogizer/rtl/yc_out_legacy.sv > obj_dir/yc_out_legacy.sv
verilator --binary --timing -j 2 -Wno-fatal --top-module tb -Mdir obj_dir tb.sv obj_dir/yc_out_legacy.sv > build.log 2>&1 || { cat build.log; exit 1; }
python3 check.py
