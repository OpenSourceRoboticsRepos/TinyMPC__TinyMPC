"""One line per build: the sizes printed by the Teensy tools and by PlatformIO."""
import glob
import re
import subprocess
import sys

solver, problem, log, project = sys.argv[1:5]
with open(log, encoding="utf-8", errors="replace") as file:
    text = file.read()
ram1 = re.search(r"RAM1: variables:(\d+), code:(\d+), padding:(\d+)\s+free for local variables:(-?\d+)", text)
elf = glob.glob(project + "/.pio/build/*/firmware.elf")
sections = {}
if elf:
    tool = glob.glob("/opt/platformio/packages/toolchain-gccarmnoneeabi-teensy*/bin/arm-none-eabi-size")[0]
    out = subprocess.run([tool, "-A", elf[0]], capture_output=True, text=True, check=True).stdout
    sections = {m[0]: int(m[1]) for m in re.findall(r"^(\.\S+)\s+(\d+)", out, re.M)}
# PlatformIO switches its own RAM line off for Teensy 4; this is its formula (SIZEDATAREGEXP in builder/main.py)
PIO = (".usbdescriptortable", ".dmabuffers", ".usbbuffers", ".data", ".bss", ".noinit", ".text.itcm", ".text.itcm.padding")
pio_ram = sum(sections.get(name, 0) for name in PIO) if sections else "-"
region = re.findall(r"region `?'?(\w+)'? overflowed by (\d+) bytes", text)
print(f"MEM {solver} {problem} pio_ram={pio_ram} "
      f"variables={ram1[1] if ram1 else '-'} code={ram1[2] if ram1 else '-'} padding={ram1[3] if ram1 else '-'} "
      f"free={ram1[4] if ram1 else '-'} itcm={sections.get('.text.itcm', '-')} data={sections.get('.data', '-')} "
      f"bss={sections.get('.bss', '-')} overflow={region or '-'}", flush=True)
