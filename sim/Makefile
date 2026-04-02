#
# 
#

.ONESHELL:

TOP_MODULE   := tb
LOGS_DIR     := ./logs
RPTS_DIR     := ./rpts
RUNS_DIR     := ./runs
FILELIST     := ./data/tb.f
WAVE_DIR     := ./data/fsdb
COV_DIR      := ./data/cov_work
XCELIUM_HOME ?= /home/w281/tools/cadence/XCELIUM2309
XRUN         := $(XCELIUM_HOME)/tools.lnx86/bin/xrun
XRUN_DEFINES :=
XRUN_FSDB    :=
XRUN_COV     := -coverage all -covoverwrite -covworkdir ../$(COV_DIR)

.PHONY: all xcelium regression cov-ai clean

all: regression cov-ai

check: 
	@test -x "$(XRUN)" || { echo "ERROR: xrun not found at $(XRUN)" >&2; exit 1; }
	@test -f "$(FILELIST)" || { echo "ERROR: missing $(FILELIST)" >&2; exit 1; }

sim: check
	@mkdir -p $(LOGS_DIR) $(WAVE_DIR) $(COV_DIR)
	cd runs
	$(XRUN) \
		-64bit \
		-clean \
		-access +rwc \
		-messages \
		-status \
		-timescale 1ns/1ps \
		-sv \
		$(XRUN_COV) \
		$(XRUN_DEFINES) \
		$(XRUN_FSDB) \
		-top $(TOP_MODULE) \
		-l ../$(LOGS_DIR)/xrun.log \
		-f ../$(FILELIST)

clean:
	rm -rf $(LOGS_DIR)
	rm -rf ${RPTS_DIR}
	rm -rf ${RUNS_DIR}
	rm -rf $(WAVE_DIR)
	rm -rf $(COV_DIR) 

