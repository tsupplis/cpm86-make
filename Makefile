CC      = aztec43_acc
LD      = aztec43_acc
CMDMOD  = cmdmod
CFLAGS  = -I. -squeeze

all: ndbm.lib util.lib ts.cmd make.cmd ccpmexec.cmd

# --------------------------------------------------------------------
# Binaries
# --------------------------------------------------------------------
ts.cmd: ts.o ndbm.lib util.lib
	$(LD) -o $@ ts.o ndbm.lib util.lib

make.cmd: make.o state.o recipe.o subproc.o subretry.o execproc.o ndbm.lib util.lib
	$(LD) -o $@ make.o state.o recipe.o subproc.o subretry.o execproc.o ndbm.lib util.lib

ccpmexec.cmd: ccpmexec.o util.lib Makefile
	$(LD) -o $@ ccpmexec.o util.lib
	$(CMDMOD) -f 1=1 $@

# Header changes must rebuild every object that shares the graph/state layout.
make.o recipe.o subproc.o execproc.o: make.h state.h
make.o recipe.o execproc.o ts.o: util.h ndbm.h
subproc.o: sub.h
state.o: state.h

# --------------------------------------------------------------------
# Binary zip
# --------------------------------------------------------------------
DIST_CMD  = ts.cmd make.cmd ccpmexec.cmd
DIST_DAT  = part1.txt part2.txt
DIST_MAK  = demo.mk

dist: make.zip

make.zip: $(DIST_CMD) $(DIST_DAT) $(DIST_MAK)
	rm -f make.zip
	zip -j make.zip $^

# --------------------------------------------------------------------
# Compile rules
# --------------------------------------------------------------------
%.o: %.c
	$(CC) $(CFLAGS) -c -o $@ $<

# --------------------------------------------------------------------
# Clean
# --------------------------------------------------------------------
clean:
	rm -f *.o $(DIST_CMD) make.zip cpmtest.img

# --------------------------------------------------------------------
# Test image
# --------------------------------------------------------------------
DISK_INPUTS = $(DIST_CMD) $(DIST_DAT) $(DIST_MAK)

cpmtest.img: $(DISK_INPUTS) Makefile diskdefs ref/bootsect.bin ref/loader.bin tools/pack_floppy_320.py tools/pack_floppy_order.py
	@set -e; work=$$(mktemp -d ./.media.XXXXXXXX); trap 'rm -rf "$$work"' EXIT; \
	python3 tools/pack_floppy_320.py "$$work/logical.img" --format cpm86-320 --boot ref/bootsect.bin --loader ref/loader.bin; \
	cpmcp -f cpm86-320 "$$work/logical.img" $(DIST_CMD) 0:; \
	for file in $(DIST_MAK) $(DIST_DAT); do tr -d '\r' < "$$file" > "$$work/$$file"; done; \
	cpmcp -t -f cpm86-320 "$$work/logical.img" "$$work/demo.mk" 0:makefile; \
	cpmcp -t -f cpm86-320 "$$work/logical.img" $(addprefix "$$work/",$(DIST_DAT)) 0:; \
	python3 tools/pack_floppy_order.py twist "$$work/logical.img" "$$work/physical.img"; \
	mv "$$work/physical.img" $@

dostest.img: $(DISK_INPUTS) Makefile ref/dosbase.img
	@set -e; work=$$(mktemp -d ./.media.XXXXXXXX); trap 'rm -rf "$$work"' EXIT; \
	cp ref/dosbase.img "$$work/dos.img"; \
	mcopy -i "$$work/dos.img" $(DIST_CMD) $(DIST_DAT) ::; \
	mcopy -i "$$work/dos.img" demo.mk ::MAKEFILE; \
	mv "$$work/dos.img" $@

.PHONY: test
test: all check-ccpmexec-tail
	python3 tests/regression.py

cpmtest: cpmtest.img
	./cpm86

ccpmtest: cpmtest.img
	./ccpm86

dosplustest: dostest.img
	./dosplus

# Command forwarding needs the original text on kernels supporting KEEP_TAIL.
.PHONY: check-ccpmexec-tail
check-ccpmexec-tail: ccpmexec.cmd
	python3 -c "from pathlib import Path; assert Path('ccpmexec.cmd').read_bytes()[127] & 2"

subproc.o subretry.o: subretry.h
