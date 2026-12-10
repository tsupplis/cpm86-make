# CP/M-86 Make Utility

Simple build automation, state management, and timestamp tracking for CP/M-86 1.1+ and above.

---

## Overview

CP/M-86 1.1 (BDOS 2.2) lacks file timestamps, sub-process execution (`fork`/`exec`), and process exit codes. 
`make` and `ts` resolve this through persistent indexed timestamps (`ndbm`), disk-backed state management (`make.sta`), and CCP batching (`$$$.SUB`).

BDOS >= 3.0 is now supported (Concurrent CP/M-86, Concurrent DOS ...). Concurrent BDOS 31h through 41h uses p_spawn for native and PC-MODE DOS programs. Other concurrent versions use p_cli. so commands are executed iteratively. Right now process exit codes are not yet scrutinized and file timestamp is not assumed. It will come in subsequent releases. Currently Concurrent CP/M-86, Concurrent DOS 4.1.

DOS Plus is not supported as it does not implement MP/M and CCP/M process management. It is really ok as sophisticated DOS Make utilities are widely available from Concurrent DOS >= 4.1.

![make running on CP/M-86](images/make.png)

---

## Command Reference

### `ts` (Timestamp Management Utility)

Manages persistent epoch modification timestamps stored in an `ndbm` database (`<db>.dir` / `<db>.pag`, default `ts`). Supports explicit timestamp values for testing in environments without BDOS clock support.

```
Usage:
  ts [-t db] <filepattern...>         Query timestamp for files (0 if not recorded)
  ts [-t db] -s <file> [timestamp]   Set file timestamp (system epoch or explicit value)
  ts [-t db] -d <filepattern...>       Delete file timestamp records
  ts [-t db] -l                       List all recorded timestamps
```

**Options:**
- `-t <db>`: Alternate timestamp database name (default: `ts`).
- `-s`: Stamp file with current system epoch (calls `epoch.lib` and enforces BDOS <= 2.2 guard if `[timestamp]` is omitted; uses given integer if specified).
- `-d`: Remove matching entries from database (supports wildcards `*`, `?`).
- `-l`: List all recorded timestamps in database.

**Examples:**
```
A>ts *.c                   ; Query timestamps for all C source files
A>ts -s foo.cmd            ; Record current epoch timestamp (requires clock/CP/M-86)
A>ts -s foo.cmd 1712000000 ; Record explicit simulated timestamp (no clock guard needed)
A>ts -t myproj -s main.o   ; Record timestamp in myproj.db
A>ts -d *.o                ; Delete all .o records from ts.db
```

---

### `make` (CP/M-86 Build Utility)

Evaluates prerequisite rules, tracks build state on disk via `state` API, and schedules batches via `$$$.SUB`.

```
Usage:
  make [-f makefile] [-t db] [-a] [-r] [-n] [-v] [target]
```

**Options:**
- `-f <file>`: Alternate makefile (default: `makefile`).
- `-t <db>`: Alternate timestamp database name (default: `ts`).
- `-a`: Unconditional rebuild (forces all targets to be rebuilt).
- `-r`: Reset build state (restores an active output backup when valid state is available, then clears `make.sta`). A dry run never resets state.
- `-n`: Dry run (test mode) - bypasses epoch retrieval, prints action plan without modifying disk or `$$$.SUB`.
- `-v`: Verbose mode - traces dependency evaluation, out-of-date reasons, and batch creation.
- `target`: Target to build (defaults to first target in `makefile`).

**Makefile Syntax & Variables:**

- **Explicit Rules Only**: In keeping with the minimalist CP/M-86 environment, all dependency rules and recipes must be explicit. Pattern rules (e.g. `%.o: %.c`) and suffix rules (e.g. `.c.o:`) are **not** supported.
- **Variable Definitions**: Defined at the top level using `NAME = VALUE` or `NAME=VALUE` (e.g. `PIP=a:pip`, `CC=cc -o $@`). Variable names are matched case-insensitively.
- **Variable Expansion**: Evaluated inside recipe command lines using `$(VAR)`, `${VAR}`, or `$V`.
- **Automatic Variables**:
  - `$@` : Evaluates to the target name.
  - `$<` : Evaluates to the first prerequisite name.
  - `$*` / `$^` : Evaluates to all prerequisites (space-separated).
  - `$$` : Literal `$` character.
- **Line Continuations**: Lines ending with `\` are joined with the subsequent line.

```makefile
# Simple dependency rule with variables and automatic macros
.phony: all clean

PIP=a:pip

all: bundle.out

bundle.out: part1.out \
	part2.out
	$(PIP) $@=part1.out,part2.out

part1.out: part1.txt
	$(PIP) $@=$<

part2.out: part2.txt
	$(PIP) $@=$*

clean:
	era *.out
	ts -d *.out
```

### Build validation and recovery

File recipes must recreate their target. Make preserves the old output as
`make.bak`, restores it if no replacement appears, and timestamps successful
replacements. Partial outputs cannot be distinguished from successful builds
without child exit status.

If the system clock cannot provide a representable epoch timestamp, completion
fails with an error and the normal rollback restores the old output. No synthetic
timestamp is stored. With a signed 32-bit epoch, dates after
2038-01-19 03:14:07 UTC are unsupported. Phony targets do not require a clock.

A bare `make` resumes the saved build; `-r` resets it and restores any recorded
backup. Inspect `make.bak` manually if state is damaged. Dry runs preserve state.

`ts -d` processes wildcard matches in bounded batches until all matches are
removed. Database read/delete failures and unsuccessful deletion are reported
as incomplete operations; a missing exact key is harmless.

Limits: 32 targets, 16 prerequisites and commands per target, 32 variables,
127-character logical lines, and 125-character expanded commands. Limit and
write errors stop the build; failed submit writes roll back the appended batch.

---

## Diagnostics Standard

Output follows `cmdinfo` format:
- `INF: <message>` : Normal status and information
- `WRN: <message>` : Non-fatal warning
- `ERR: <message>` : Fatal error leading to exit

---

## Build

Requires the `cpm86-crossdev` toolchain (`aztec43_acc`).

The project also depends on the `util` library from
[cpm86-hacking](https://github.com/tsupplis/cpm86-hacking) and on the `ndbm`
library from [cpm86-ports](https://github.com/tsupplis/cpm86-ports). The
following files are taken from there and kept in this directory; they are not
built here:

| File | Source | Purpose |
|------|--------|---------|
| `util.lib` | cpm86-hacking | Library linked into `ts.cmd` and `make.cmd` |
| `util.h`, `conio.h`, `debug.h`, `dirent.h`, `epoch.h`, `gfx.h`, `sub.h` | cpm86-hacking | Headers used at compile time |
| `ndbm.lib` | cpm86-ports | Indexed timestamp database library linked into `ts.cmd` and `make.cmd` |
| `ndbm.h` | cpm86-ports | Header used at compile time |

```sh
make            # build MAKE.CMD, TS.CMD and CCPMEXEC.CMD
make test       # run the CP/M-86 regressions under emu2
make dist       # package the three commands and demo files in make.zip
make cpmtest    # interactive CP/M-86 session under PCE
make ccpmtest   # interactive Concurrent CP/M-86 session under PCE
make dosplustest # interactive DOS Plus session under PCE
```

The test runner uses Python 3 and the installed toolchain. The fault-injection
programs are compiled with Aztec C and run under emu2 in temporary directories.
The PCE targets use the boot media in `ref/` and firmware in `rom/`.
Both generated data disks are 320 KiB. The DOS disk preserves the system
files and boot sector from `ref/dosbase.img`.

---

## Architecture

`make.c` parses and plans builds; `state.c` saves progress. `recipe.c` handles
output backup and validation for both `subproc.c` and `execproc.c`.

### Component Interaction

```mermaid
flowchart LR
    MF[makefile] --> MK[make.cmd]
    MK <-->|Progress| STA[make.sta]
    MK <-->|Timestamps| DB[ts.dir / ts.pag]
    MK <-->|Preserve / restore| BAK[make.bak]
    MK -->|CP/M-86: batch| SUB[$$$.SUB]
    SUB -->|Warm boot| CCP[CCP]
    CCP -->|Recipes| TOOLS[Build tools]
    CCP -->|Resume| MK
    MK -->|Concurrent 31h–41h: p_spawn| TOOLS
    TOOLS --> TGT[Target files]
    TGT -->|Validate output| MK
```

### Execution Lifecycle

```mermaid
flowchart TD
    A[make invocation] --> B{Dry run?}
    B -->|Yes| C[Parse, plan and print commands]
    B -->|No| D[Load saved build or initialize new build]
    D --> E[Parse selected makefile and resume or plan dependencies]
    E --> F{Pending target?}
    F -->|No| END[Delete state and finish]
    F -->|Yes| G{Has recipe?}
    G -->|No| V{File exists or target is phony?}
    G -->|Yes| H[Invalidate timestamp, preserve old output, save state]
    H --> I{Execution mode?}
    I -->|CP/M-86| J[Append recipe and resume command to submit queue]
    J --> K[Warm boot: CCP executes recipe and restarts make]
    K --> L[Reload state and saved makefile]
    L --> V
    I -->|CCP/M-86| M[Launch commands and wait for console attachment]
    M --> V
    J -->|Write failure| ERR[Roll back batch, restore backup and stop]
    M -->|Launch failure| ERR
    V -->|No| ERR
    V -->|Yes| N[Timestamp file, remove backup and save progress]
    N --> F
```

Phony targets skip file validation and timestamps. Make updates the timestamp
database itself; no `ts -s` command is added to the submit queue.

### Dependency Decision Logic

```mermaid
flowchart TD
    A{Forced or phony?} -->|Yes| Build[Build target]
    A -->|No| T{Target file exists?}
    T -->|No| Build
    T -->|Yes| S{Recorded timestamp?}
    S -->|No| Build
    S -->|Yes| P{Any prerequisite needed or newer?}
    P -->|Yes| Build
    P -->|No| OK[Up to date]
```

--

## Companion projects

| Project | Description |
|---------|-------------|
| [cpm86-kernel](https://github.com/tsupplis/cpm86-kernel)     | CP/M-86 1.1 distribution rebuilt from patched and reconstituted sources |
| [cpm80-kernel](https://github.com/tsupplis/cpm80-kernel)     | CP/M-80 2.2 distribution for v20 rebuilt from patched and reconstituted sources |
| [ccpm86-kernel](https://github.com/tsupplis/ccpm86-kernel)         | CCP/M-86 3.1 distribution rebuilt from patched and reconstituted sources |
| [cdos41-kernel](https://github.com/tsupplis/cdos41-kernel)         | Concurrent DOS 4.1 distribution rebuilt from patched and reconstituted sources |
| [cpm86-speedstart](https://github.com/tsupplis/cpm86-speedstart)     | CP/M-86 speedstart example and reconstituted sources |
| [cpm86-crossdev](https://github.com/tsupplis/cpm86-crossdev) | Unix CP/M-86 cross development project (compilers, emulation and tools) |
| [cpm86-hacking](https://github.com/tsupplis/cpm86-hacking)   | CP/M-86 miscellaneous tools and PCE emulator helpers |
| [cpm86-cmdtools](https://github.com/tsupplis/cpm86-cmdtools) | CP/M-86 `.cmd` file manipulation tools |
| [cpm86-ports](https://github.com/tsupplis/cpm86-ports)       | CP/M-86 application ports in C and assembler |
| [cpm86-vi](https://github.com/tsupplis/cpm86-vi)             | STevie vi port for CP/M-86 and PC-DOS |
| [cpm86-msbasic](https://github.com/tsupplis/cpm86-msbasic)   | A recreaction of msbasic-86 for CP/M-86 and PC-DOS 1.1 from gwbasic sources |
| [cpm86-menu](https://github.com/tsupplis/cpm86-menu)   | A submit replacement and a menu system for submit orchestration for CP/M-86 1.1 |
| [cpm86-make](https://github.com/tsupplis/cpm86-make)   | A simple submit based make tool for CP/M-86 |
| [pcdos11-hacking](https://github.com/tsupplis/pcdos11-hacking) | PC-DOS 1.1 distribution, tools and notes |
| [msdos40-kernel](https://github.com/tsupplis/msdos40-kernel) | MS-DOS 4.0 distribution, tools and notes |

--

## License

The whole repository is under MIT [License](LICENSE.md) unless specified otherwise in a subdirectory.


On Concurrent BDOS 31h through 41h inclusive, recipe execution uses the
local util.lib `p_spawn` dispatcher. Native CMD and PC-MODE DOS programs
share the same return path. Recipe execution continues after console
recovery; the result indicates launch success, not the child exit code.

CCPMEXEC is built with header flag bit 1 set (`cmdmod -f 1=1`). On a kernel
supporting KEEP_TAIL this preserves argument case before p_spawn forwards the
command. Stock kernels retain their previous uppercase behaviour. This does
not change MAKE or MENU; the command-selection APIs are unchanged. Run
`make check-ccpmexec-tail` to validate the build flag.
