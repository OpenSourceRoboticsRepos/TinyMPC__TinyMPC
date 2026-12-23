#!/bin/bash
# Instruction counts of the authors' Teensy programs on an emulated Cortex-M7 (QEMU mps2-an500).
# Instructions are neither cycles nor microseconds.
# Usage: qemu_count.sh <bench dir> <work dir> [problems...]
set -eu
BENCH=$1; WORK=$2; shift 2
HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/../problems.sh"
TC=$(ls -d "${PLATFORMIO_CORE_DIR:-/opt/platformio}"/packages/toolchain-gccarmnoneeabi-teensy*/bin | head -1)
# compiler flags of the Teensy core
OPT="-O2 -w -ffunction-sections -fdata-sections -mcpu=cortex-m7 -mthumb -mfloat-abi=hard -mfpu=fpv5-d16 -I$HERE/shim"
CPP="-std=gnu++17 -fno-exceptions -fpermissive -fno-rtti -fno-threadsafe-statics -felide-constructors"
LINK="-T $HERE/an500.ld -nostartfiles --specs=nosys.specs -Wl,--gc-sections -u _printf_float"
CC=$TC/arm-none-eabi-gcc; CXX=$TC/arm-none-eabi-g++
mkdir -p "$WORK/q" "$WORK/txt"; cd "$WORK/q"
$CC $OPT -c "$HERE/start.c" -o start.o
$CC $OPT -c "$HERE/main.c" -o main.o
T=$ICRA/teensy_tinympc_benchmark; O=$ICRA/teensy_osqp_benchmark
cp -r "$T/include" tiny_include_base; mkdir -p tiny; cp -r tiny_include_base tiny/include
mkdir -p osqp/include osqp/src osqp/lib; cp -r "$O/lib/osqp" osqp/lib/

link() { "$@" 2> link.log || { cat link.log; exit 1; }; }  # newlib warns about unused system calls

run() {  # elf, output
  timeout 1500 qemu-system-arm -M mps2-an500 -nographic -monitor none -serial none \
    -semihosting-config enable=on,target=native -icount shift=0 -kernel "$1" > "$2" 2>&1 || true
}

for p in ${*:-$PROBLEMS}; do
  put_tiny "$p" tiny
  link $CXX $OPT $CPP -Itiny/include -I"$T/lib/tinympc" "$T/src/quadrotor_track_traj.cpp" "$T/src/admm.cpp" \
    start.o main.o $LINK -o tiny.elf
  run tiny.elf "$WORK/txt/tinympc.$p.txt"
  put_osqp "$p" osqp
  for f in osqp/lib/osqp/src/*.c osqp/src/osqp_data_workspace.c; do
    $CC $OPT -Iosqp/lib/osqp/inc -Iosqp/lib/osqp/inc/public -Iosqp/lib/osqp/inc/private -Iosqp/include \
      -c "$f" -o "osqp/$(basename "$f" .c).o"
  done
  link $CXX $OPT $CPP -Iosqp/lib/osqp/inc -Iosqp/lib/osqp/inc/public -Iosqp/lib/osqp/inc/private -Iosqp/include \
    "$O/src/main.cpp" osqp/*.o start.o main.o $LINK -o osqp.elf
  run osqp.elf "$WORK/txt/osqp.$p.txt"
  python3 "$HERE/qemu_line.py" "$p" "$WORK/txt"
done
