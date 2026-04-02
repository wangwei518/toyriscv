# PROJECT
toyriscv

# Discripition
from darkriscv, only for learning

# EDA tool
 - XCELIUM, /home/w281/tools/cadence/XCELIUM2309
 - IMC, /home/w281/tools/cadence/VMANAGER2303
 - GENUS, /home/w281/tools/cadence/DDI2310

# Libarary
 - /home/w281/work/libs/smic_180/SM00LB501-FE-00000-r0p0-00rel0/aci/sc-m/synopsys/tt_1v8_25c.lib

# Coding Style
 - n/a

# Top_module
toyriscv

# Directory Stucture
 - rtl
   - <top_module>.v
   - *, other files dependented by <top_module>.v
 - sim
   - cmds, shell/tcl files for tool
   - data, filelist and extra data files for tool
   - rpts, report files by tool 
   - logs, log files by tool 
   - runs, tool running directory
   - Makefile, tool path and run/clean targets
 - syn
   - cmds, shell/tcl files for tool
   - data, filelist and extra data files for tool
   - rpts, report files by tool 
   - logs, log files by tool 
   - runs, tool running directory
   - Makefile, tool path and run/clean targets
 - tb
   - tb.sv, testbench in systemverilog
   - *, others files used by tb.sv
 - test
   - <testcase_index>_<testcase_short_name>.sv, testcase_index is 0000/0001/0002/0003/...
 - sdc
   - <top_module>.func.sdc， sdc file for synthesis in function mode
   - <top_module>.scan.sdc， sdc file for synthesis in scan mode

