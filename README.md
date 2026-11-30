# w32
This is a microprocessor for FPGA to coordinate different (soft-)hardware microcircuits within the FPGA, such as BLDC controller, quadrature encoder, MODBUS transciever, facilitate data movement
### ISA
rv32i + zmmul + clmul 
### Details
Output interface of core is ahb-lite. 
Currently supports only nonseq mode. 
1 interrupt is available on core, it can be extended with Controller, later
