#!/bin/bash
# The authors' figure-eight controller on the PC and on an emulated Cortex-M4F (QEMU mps2-an386).
# Usage: figure8.sh <firmware dir> <work dir>
set -eu
FW=$1; WORK=$2
HERE=$(cd "$(dirname "$0")" && pwd)
MCU=$HERE/../mcu
APP=$FW/examples/controller_tinympc_eigen
INC="-I$HERE/shim -I$APP/src -I$APP/TinyMPC-ADMM/src -I$APP/TinyMPC-ADMM/ext/Eigen -I$FW/src/modules/interface -I$FW/src/utils/interface -I$FW/src/utils/interface/lighthouse -I$FW/src/hal/interface"
DEF="-DEIGEN_INITIALIZE_MATRICES_BY_ZERO -DEIGEN_NO_MALLOC -DNDEBUG -w -fpermissive -std=gnu++17"
SRC="$HERE/figure8.cpp $(ls "$APP"/TinyMPC-ADMM/src/tinympc/*.cpp)"
cd "$WORK"
printf 'extern "C" unsigned long long usecTimestamp(void) { return 0; }\n' > clock_host.cpp
printf 'extern "C" { unsigned long micros(void); unsigned long long usecTimestamp(void) { return micros(); } }\n' > clock_mcu.cpp
g++ -O2 $DEF $INC $SRC clock_host.cpp -o figure8
for lag in 0 20 40; do for hold in 5 3; do ./figure8 $hold $lag 0; done; done

TC=$(ls -d "${PLATFORMIO_CORE_DIR:-/opt/platformio}"/packages/toolchain-gccarmnoneeabi-teensy*/bin | head -1)
CPU="-mcpu=cortex-m4 -mthumb -mfloat-abi=hard -mfpu=fpv4-sp-d16 -ffunction-sections -fdata-sections"
# the controller brings its own empty system calls (cpp_compat.h); rename them, start.c has working ones
STUBS="-D_sbrk=fw_sbrk -D_close=fw_close -D_read=fw_read -D_fstat=fw_fstat -D_isatty=fw_isatty -D_lseek=fw_lseek -D_write=fw_write"
# the optimisation flags of the firmware's Makefile
"$TC/arm-none-eabi-gcc" $CPU -O2 -c "$MCU/start.c" -o start.o
"$TC/arm-none-eabi-g++" $CPU -Ofast -funsafe-math-optimizations -fno-math-errno -fsingle-precision-constant \
  -fno-exceptions -fno-rtti $STUBS -DSTEPS_LIMIT=1500 $DEF $INC $SRC clock_mcu.cpp start.o \
  -T "$MCU/an500.ld" -nostartfiles --specs=nosys.specs -Wl,--gc-sections -u _printf_float -lm -o figure8.elf 2> link.log \
  || { cat link.log; exit 1; }
echo "Emulated Cortex-M4F, first 1500 control steps:"
timeout 900 qemu-system-arm -M mps2-an386 -nographic -monitor none -serial none \
  -semihosting-config enable=on,target=native -icount shift=0 -kernel figure8.elf
