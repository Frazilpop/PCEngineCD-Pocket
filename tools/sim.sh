#!/bin/bash
# The whole console in Verilator (src/sim/console): a system card and a disc in,
# frames as PNGs and the sound as a WAV out, in build/sim_pce (src/sim/console/README.md).
#   bash tools/sim.sh                                    the repo's test card and disc for 240 frames; checks what they report
#   bash tools/sim.sh --card CARD --disc CUE [--frames N] [--every K] [--save F,F] [--press F:buttons[:N]] [--arcade] [--change F:CUE] [--reset F] [--mb128] [--save-in F] [--save-out F] [--skip-run] [--overscan-hidden] [--composite-blend]
#   NO_BUILD=1 bash tools/sim.sh ...                     a run on the build there is
#   SIM_OUT=DIR NO_BUILD=1 bash tools/sim.sh ...         somewhere else, for several at once
# The build is kept in build/sim (SIM_BUILD: another folder, to build while a run goes on) and made again only when a source changes.
set -euo pipefail
cd "$(dirname "$0")/.."
R=$PWD/src/fpga/core/rtl
S=$PWD/src/sim/console
B=${SIM_BUILD:-$PWD/build/sim}
OUT=${SIM_OUT:-$PWD/build/sim_pce}
mkdir -p "$B/gen" "$OUT"

GHDL=$PWD/build/tools/ghdl/bin/ghdl
VHDL=("$R/CEGen.vhd" "$R/huc6202.vhd" "$R/huc6260.vhd" "$R/huc6270.vhd"
      "$R/HUC6280/HUC6280_PKG.vhd" "$R/HUC6280/AddSubBCD.vhd" "$R/HUC6280/HUC6280_ALU.vhd" "$R/HUC6280/HUC6280_AG.vhd"
      "$R/HUC6280/HUC6280_MC.vhd" "$R/HUC6280/HUC6280_CPU.vhd" "$R/HUC6280/psg.vhd" "$R/HUC6280/HUC6280.vhd"
      "$R/cd/MSM5205.vhd" "$R/cd/SCSI.vhd" "$R/cd/cd.vhd" "$R/pce_top.vhd")

build() {
# 1 of 3: GHDL, fetched once
bash tools/get-ghdl.sh
echo "1 of 3 build steps"

# 2 of 3: the VHDL chips in Verilog, again when one of them changes
KEY=$(cat "${VHDL[@]}" "$S/bram_sim.vhd" "$S/wrap.py" "$R/../main.sv" tools/sim.sh | shasum | cut -c1-16)
if [ "$(cat "$B/gen/key" 2>/dev/null)" != "$KEY" ]; then
  echo "Translating the chips from VHDL (half a minute)"
  rm -rf "$B/gen"; mkdir -p "$B/gen/work" "$B/gen/vhd" "$B/gen/HUC6280"
  (
    cd "$B/gen"
    # The chips' image files as plain hex, for bram_sim.vhd's and bram.sv's reads
    python3 -I - "$R" <<'PY'
import re, sys
rtl = sys.argv[1]
for src, dst in (('huc6260_palette_init.mif', 'huc6260_palette_init.mif.hex'),
                 ('HUC6280/voltab.mif', 'HUC6280/voltab.mif.hex'),
                 ('palette.mif', 'palette.hex')):
    text = open(f'{rtl}/{src}').read()
    depth = int(re.search(r'DEPTH\s*=\s*(\d+)', text).group(1))
    vals = ['0'] * depth
    for a, v in re.findall(r'^\s*([0-9A-Fa-f]+)\s*:\s*([0-9A-Fa-f]+)\s*;', text, re.M):
        vals[int(a, 16)] = v.lower()
    open(dst, 'w').write('\n'.join(vals) + '\n')
PY
    A=(--std=08 -frelaxed -fsynopsys --workdir=work)
    "$GHDL" -a "${A[@]}" "$S/bram_sim.vhd" 2>> ghdl.log || { tail -20 ghdl.log; exit 1; }
    for f in "${VHDL[@]}"; do
      b=$(basename "$f")
      # Two things Quartus lets by and GHDL doesn't, written out in build's copies; rtl/ is untouched.
      # - huc6270.vhd: a reset value of two bits for a four-bit field (as tools/vdc-compare.sh).
      # - psg.vhd: CH(CHSEL).x <= in one process with other fields of CH in another. GHDL takes an
      #   assignment through a run-time index as driving all of CH, so each is written as a loop
      #   over the channels, the same registers. A CHSEL of 6 or 7 then writes nothing.
      sed -E "s/'0',\"00\",'0','0',\"00\",/'0',\"0000\",'0','0',\"00\",/" "$f" > "vhd/$b"
      if [ "$b" = psg.vhd ]; then
        perl -pi -e 's/^(\s*)CH\(CHSEL\)(\.\S+(?:\(.*?\))?\s*<=.*;)\s*$/$1for i in 0 to 5 loop if i = CHSEL then CH(i)$2 end if; end loop;\n/' "vhd/$b"
      fi
      "$GHDL" -a "${A[@]}" "vhd/$b" 2>> ghdl.log || { tail -20 ghdl.log; exit 1; }
    done
    "$GHDL" --synth --latches "${A[@]}" --out=verilog -gLITE=1 pce_top > pce_top.raw.v 2>> ghdl.log \
      || { grep -i error ghdl.log | tail -20; exit 1; }
    # (a latch GHDL writes as always @(enable) never follows its input in Verilator: Genesis-Pocket's sim.sh)
    if grep -nE 'always @\(n[0-9]+\)' pce_top.raw.v; then echo "A latch in the translation that won't work in Verilator"; exit 1; fi
    python3 -I "$S/wrap.py" pce_top.raw.v "$R/pce_top.vhd" pce_top "$R/../main.sv" LITE=1 > pce_top.sv
  )
  echo "$KEY" > "$B/gen/key"
fi
echo "2 of 3 build steps"

# 3 of 3: the firmware for the Mac, then Verilator
FW=$PWD/src/cdfw
mkdir -p "$B/fw/stubs"
(cd "$B/fw/stubs" && touch apf.h fileio.h spi.h timer.h riscprintf.h osd_menu.h)
FW_FLAGS=(-std=gnu++17 -O2 -w -Wno-c++11-narrowing -I"$B/fw/stubs" -I"$FW/drivers/cue" -I"$FW/.." -I"$S"
          -include "$FW/tests/host/host_stubs.h" -include "$S/drive_host.h")
(
  cd "$B/fw"
  for c in sscanf vscanf stropen; do
    [ "$c.o" -nt "$FW/lib/$c.c" ] || gcc -O2 -w -c -I"$FW/lib" -Dsscanf=fw_sscanf "$FW/lib/$c.c" -o "$c.o"
  done
  # drive.cpp holds the firmware's sources, so any of them makes it again
  if [ -z "$(find "$S/drive.cpp" "$S/drive.h" "$S/drive_host.h" "$FW/drivers/cue" "$FW/drivers/apf/fileio.cpp" "$FW/app/pcecd.cpp" "$FW/tests/host/host_stubs.h" -newer drive.o 2>/dev/null || echo new)" ] && [ -f drive.o ]; then :; else
    g++ "${FW_FLAGS[@]}" -c "$S/drive.cpp" -o drive.o
    rm -f "$B/obj/Vsim_top"	# it reaches the link through LDFLAGS, which make doesn't follow
  fi
)
# the Pocket's side of the save states, a model of its own (main.cpp's --pocket)
verilator --cc --build -j 0 -O3 --x-assign fast --x-initial fast --noassert --timescale 1ns/1ps \
  -Wno-fatal -Wno-lint -Wno-style --prefix Vpocket --top-module pocket_bridge -Mdir "$B/pocket" -CFLAGS -O2 \
  "$S/pocket_sim.sv" "$R/../state_bridge.sv" "$R/../data_loader.sv" "$PWD/src/fpga/apf/common.v" "$PWD/src/fpga/MPU/controller_rom.v" \
  > "$B/verilator-pocket.log" 2>&1 || { grep -E '%Error' "$B/verilator-pocket.log" | head -30; tail -5 "$B/verilator-pocket.log"; exit 1; }
[ ! -f "$B/obj/Vsim_top" ] || [ "$B/pocket/Vpocket__ALL.a" -ot "$B/obj/Vsim_top" ] || rm -f "$B/obj/Vsim_top"
echo "Building the simulation (Verilator; some minutes the first time)"
SRC=("$S/sim_top.sv" "$R/../main.sv" "$R/../audio.sv" "$R/../sys/iir_filter.v" "$R/../linebuffer.v"
     "$R/../state_engine.sv" "$R/hps_ext.v" "$R/color_mix.sv" "$R/arcade.sv" "$R/mb128.sv" "$R/../mb128_psram.sv" "$R/../adpcm_psram.sv" "$S/psram_sim.sv" "$S/bram.sv" "$S/sdram_sim.sv" "$B/gen/pce_top.sv" "$S/main.cpp")
# SIM_VFLAGS=-DANZ: the Analogizer in front of the line buffer (tools/anz-test.sh), its
# module with two of its files as Verilator needs them, as the other cores' benches have
# them: scandoubler.v's colour-depth branch for a remainder it never has here selects zero
# bits, which Quartus passes over and Verilator refuses, so the width is held at one;
# serlatch_gc.v reads a seventeenth bit from NES and SNES pads into bit 16 of a 16-bit
# register, a write that does nothing in Quartus and that Verilator wraps onto bit 0
ANZ_SRC=(); ANZ_C=""
case " ${SIM_VFLAGS:-} " in *" -DANZ "*)
  A=$PWD/src/fpga/analogizer
  mkdir -p "$B/anz"
  sed 's/ -:n\]/ -:(n>0?n:1)]/g' "$A/scandoubler.v" > "$B/anz/scandoubler_sim.v"
  sed 's/^\( *\)\(p[12]b_r\[((counter>>1)-1)\] <= i_dat[12];\)/\1if (((counter>>1)-1) < 6'"'"'d16) \2/' \
    "$A/serlatch_gc.v" > "$B/anz/serlatch_gc_sim.v"
  cmp -s "$A/serlatch_gc.v" "$B/anz/serlatch_gc_sim.v" && { echo "serlatch_gc.v: the bench's change no longer applies" >&2; exit 1; }
  ANZ_SRC=("$PWD/src/fpga/core/pocket_analogizer.sv" "$A/openFPGA_Pocket_Analogizer.v" "$A/openFPGA_Pocket_Analogizer_SNAC.sv"
           "$A/vga_out_sw.v" "$A/clock_divider_fract.v" "$A/pcengine_gc.v" "$A/pcengine_game_controller_multitap.v" "$A/yc_out.sv"
           "$B/anz/scandoubler_sim.v" "$B/anz/serlatch_gc_sim.v" "$PWD/src/fpga/apf/common.v")
  ANZ_C=" -DANZ" ;;
esac
verilator --cc --exe --build -j 0 -O3 --x-assign fast --x-initial fast --noassert \
  -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN -Wno-COMBDLY -Wno-LATCH -Wno-UNOPTFLAT -Wno-INITIALDLY -Wno-PROCASSWIRE -Wno-MULTITOP -Wno-TIMESCALEMOD \
  --top-module sim_top -Mdir "$B/obj" ${SIM_VFLAGS:-} \
  -CFLAGS "-O2$ANZ_C -I$S -I$PWD/src/cdfw/app -I$B/pocket" -LDFLAGS "-lz $B/fw/drive.o $B/fw/sscanf.o $B/fw/vscanf.o $B/fw/stropen.o $B/pocket/Vpocket__ALL.a" -MAKEFLAGS OPT_FAST=-O3 \
  "${SRC[@]}" ${ANZ_SRC[@]+"${ANZ_SRC[@]}"} > "$B/verilator.log" 2>&1 || { grep -E '%Error' "$B/verilator.log" | head -30; tail -5 "$B/verilator.log"; exit 1; }
echo "3 of 3 build steps"
}

[ -n "${NO_BUILD:-}" ] || build

rm -f "$OUT"/f_*.png "$OUT"/frames.txt "$OUT"/audio.wav "$OUT"/run.json "$OUT"/drive.log "$OUT"/anz_*
TEST=""
if [ $# -eq 0 ]; then
  TEST=1
  mkdir -p "$B/test"
  python3 -I tools/testcard.py "$B/test"
  set -- --card "$B/test/card.pce" --disc "$B/test/Test Disc.cue" --frames 240 --every 30 --press 200:run:20
fi
# from where the build left the palette's hex (bram.sv reads it)
(cd "$B/gen" && "$B/obj/Vsim_top" --out "$OUT" "$@")
[ -z "$TEST" ] || python3 -I src/sim/console/check_test.py "$OUT" "$B/gen/palette.hex"
