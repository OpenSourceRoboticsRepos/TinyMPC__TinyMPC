# Replication image for TinyMPC (ICRA 2024, arXiv 2310.16985).
#
#   docker build -t tinympc-icra24:demo .
#   docker run --rm tinympc-icra24:demo                    # all parts and the verdict, about 15 min
#   docker run --rm tinympc-icra24:demo docker/run_demo.sh quality|memory|speed|flightlogs|figure8|obstacle
#
# CPU only. No microcontroller and no Crazyflie are needed: the authors' Teensy programs are
# cross-compiled to measure their memory, and QEMU counts instructions on an emulated Cortex-M7.
# Results are also written to $OUT_DIR (default: a new temporary directory).
FROM python:3.11-slim-bookworm

RUN apt-get -o Acquire::Retries=5 update \
 && apt-get -o Acquire::Retries=5 install -y --no-install-recommends \
      build-essential cmake git ca-certificates \
 && rm -rf /var/lib/apt/lists/*
RUN apt-get -o Acquire::Retries=5 update \
 && apt-get -o Acquire::Retries=5 install -y --no-install-recommends qemu-system-arm \
 && rm -rf /var/lib/apt/lists/*

RUN pip install --no-cache-dir --retries 10 --timeout 60 numpy==1.26.4 scipy==1.13.1 clarabel==0.9.0
RUN pip install --no-cache-dir --retries 10 --timeout 60 platformio==6.1.16

RUN useradd -m demo && mkdir -p /opt/platformio /opt/bench /opt/firmware /opt/tinympc2023 \
 && chown demo /opt/platformio /opt/bench /opt/firmware /opt/tinympc2023
ENV PLATFORMIO_CORE_DIR=/opt/platformio PLATFORMIO_SETTING_ENABLE_TELEMETRY=no
USER demo

# The authors' benchmark programs with all problem instances of Fig. 3 (folder ICRA_benchmarks)
RUN git init -q /opt/bench && cd /opt/bench \
 && git remote add origin https://github.com/RoboticExplorationLab/mcu-solver-benchmarks.git \
 && for i in 1 2 3 4 5; do git fetch -q --depth 1 origin dfa77a5c86e4c86226b928f02732f625b16e263b && break; sleep 5; done \
 && git checkout -q FETCH_HEAD

# The authors' Crazyflie firmware: branch khai/tracking of 2023-09-15 (figure-eight controller, flight logs) and, for the
# parameters of the stick-avoidance flight, branch demos/avoid-stick of 2023-09-10
RUN git init -q /opt/firmware && cd /opt/firmware \
 && git remote add origin https://github.com/RoboticExplorationLab/tinympc-crazyflie-firmware.git \
 && for i in 1 2 3 4 5; do git fetch -q --depth 1 origin b68e365747917b4e55846e29bc0780e0ac22e98e && break; sleep 5; done \
 && for i in 1 2 3 4 5; do git fetch -q --depth 1 origin 4fbfd17e98d5939e94389fa02d8321861cc34644 && break; sleep 5; done \
 && git checkout -q FETCH_HEAD

# TinyMPC of 2023-09-09, branch demos/avoid-stick-plane-constraint: solver of the obstacle-avoidance flight
RUN git init -q /opt/tinympc2023 && cd /opt/tinympc2023 \
 && git remote add origin https://github.com/TinyMPC/TinyMPC.git \
 && for i in 1 2 3 4 5; do git fetch -q --depth 1 origin 169f9b937b03411008b947ea0cfa7d5d140ed053 && break; sleep 5; done \
 && git checkout -q FETCH_HEAD

# Arm toolchain and Arduino core of early 2024
RUN pio pkg install -g --platform teensy@4.18.0
RUN pio pkg install -g --tool platformio/framework-arduinoteensy@~1.158.0 \
 && pio pkg install -g --tool platformio/toolchain-gccarmnoneeabi-teensy@~1.110301.0

USER root
COPY . /opt/TinyMPC
RUN chown -R demo /opt/TinyMPC
USER demo
WORKDIR /opt/TinyMPC
CMD ["docker/run_demo.sh", "all"]
