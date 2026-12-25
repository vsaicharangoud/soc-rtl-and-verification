#!/usr/bin/env bash
# ============================================================================
# Script: run_sim.sh
# Project: Reliable Data Transport System SoC - CRC-32 IP Core
# Description: Compiles and runs the self-checking testbench using Synopsys VCS.
# ============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Set up Synopsys VCS environment
export VCS_HOME="/home/student/snps_tools_target/vcs/U-2023.03"
export PATH="$VCS_HOME/bin:$PATH"
export SNPSLMD_LICENSE_FILE="27021@14.139.1.126"
export LM_LICENSE_FILE="27021@14.139.1.126"

echo "=== Compiling CRC-32 IP Core with Synopsys VCS (64-bit) ==="
vcs -full64 -sverilog +incdir+. \
    crc32_engine.v \
    crc_checker.v \
    crc_axi4lite_slave.v \
    crc_top.v \
    tb_crc_top.v \
    -o simv \
    -l compile.log

echo "=== Running Simulation ==="
./simv -l sim.log
