.PHONY: all test hardware firmware verify
.NOTPARALLEL:

all: firmware

test:
	mkdir -p build/tmp
	TMPDIR="$(CURDIR)/build/tmp" $(CC) -std=c11 -O2 -Wall -Wextra -Werror -pedantic \
	    -Itests/include -Isrc src/qsfp_counter.c tests/test_counter.c -o build/test_counter
	timeout 5s build/test_counter
	tclsh tests/test_boot.tcl

hardware: build/hw/handoff.sha256
	cd build/hw && sha256sum -c handoff.sha256

build/hw/handoff.sha256:
	nice -n 10 scripts/tools.sh bash scripts/hardware.sh

firmware: test hardware
	nice -n 10 scripts/tools.sh bash scripts/firmware.sh
	$(MAKE) verify

verify:
	mkdir -p build
	cd images && sha256sum -c SHA256SUMS
	scripts/tools.sh tclsh scripts/40_management/pdi_metadata.tcl \
	    images/qsfp_counter_boot.pdi images/v80_base_pl.pdi > build/pdi_metadata.log
	grep '^parent_match 1 ' build/pdi_metadata.log | diff - images/pair.txt
	cat images/pair.txt
