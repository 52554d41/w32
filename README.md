# w32
This is a microprocessor for FPGA to coordinate different (soft-)hardware microcircuits within the FPGA, such as BLDC controller, quadrature encoder, MODBUS transciever, facilitate data movement
### ISA
rv32im_zicsr_zifencei
### Details
Output interface of core is ahb-lite. 
Currently supports only nonseq mode. 
It is tested on Altera Cyclone4 platform chip. Due to limitations of Altera software, core has to be moved to systemverilog.
### Verification
Using riscv act4 verification suite. 
How to setup: Install
- iverilog 12.0
- python 3.13 + pip + venv
- riscv64-unknown-elf-gcc (GCC 15+)
```bash
curl -L -o toolchain.tar.xz https://github.com/riscv-collab/riscv-gnu-toolchain/releases/download/2026.12.25/riscv64-elf-ubuntu-24.04-gcc.tar.xz
tar xf toolchain.tar.xz -C ~/riscv/
export PATH=~/riscv/riscv/bin:$PATH
```
- binutils-riscv64-unknown-elf
- make
- git
- curl
- riscv-sail 0.17.1
```bash
curl -L https://github.com/riscv/sail-riscv/releases/download/0.17.1/sail-riscv-Linux-x86_64.tar.gz | tar xz -C ~/riscv/
export PATH=~/riscv/sail-riscv-Linux-x86_64/bin:$PATH
```
- riscv-arch-test act4
```bash
git clone --branch act4 https://github.com/riscv/riscv-arch-test ~/riscv-arch-test
```
Setup environment and build tests:
```bash
python3 -m venv ~/act-venv
. ~/act-venv/bin/activate
cd ~/riscv-arch-test
pip install -e ./framework -e ./generators/testgen -e ./generators/coverage
CONFIG_FILES=~/w32/act4/w32-rv32im/test_config.yaml WORKDIR=~/w32/act4/work EXTENSIONS=I,M,Zicsr,Zifencei make -j 4
```
Run tests:
```bash
cd ~/w32
bash act4/run-act.sh
```
