#
# 
#

.ONESHELL:

TOP_MODULE  := toyriscv
GENUS_HOME  ?= /home/w281/tools/cadence/DDI2310
GENUS       := $(GENUS_HOME)/bin/genus

RUN_TCL     := ./cmds/syn.tcl
FILELIST    := ./data/${TOP_MODULE}.f
LOGS_DIR    := ./logs
RPTS_DIR    := ./rpts
RUNS_DIR    := ./runs
SDC_FILE    := ../sdc/${TOP_MODULE}.func.sdc

.PHONY: all run clean check

all: run

check:
	@test -x "$(GENUS)" || { echo "ERROR: genus not found at $(GENUS)" >&2; exit 1; }
	@test -f "$(FILELIST)" || { echo "ERROR: missing $(FILELIST)" >&2; exit 1; }
	@echo "Genus binary: $(GENUS)"
	@echo "Top_module: $(TOP_MODULE)"
	@echo "Filelist: $(FILELIST)"

run: check
	@mkdir -p $(LOGS_DIR) $(RPTS_DIR) $(RUNS_DIR)
	@cd runs
	${GENUS} -batch -f ../${RUN_TCL} -log ../${LOGS_DIR}/genus.log

clean:
	@rm -rf $(LOGS_DIR) $(RPTS_DIR) $(RUNS_DIR)
