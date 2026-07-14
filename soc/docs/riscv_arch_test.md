# Official RISC-V Arch Test Integration

The official architecture/compliance test suite is pinned as a git submodule:

```text
soc/third_party/riscv-arch-test
```

Check that the submodule is present with:

```bash
make -C soc check-arch-test
make -C soc arch-test-plan
make -C soc generate-arch-tests
```

If the directory is missing after a fresh clone:

```bash
git submodule update --init --recursive
```

## Current Status

The official ACT4 flow is connected for the generated RV32IMC/Zicsr/Zifencei
instruction tests. `make -C soc generate-arch-tests` currently targets the
official `I`, `M`, `Zicsr`, `Zifencei`, and `Zca` test directories, producing
80 ELF files, and `make -C soc test-arch-generated` runs those ELFs with both
Icarus and Verilator.

The first M32 DUT configuration draft is tracked out-of-tree at:

```text
soc/tests/arch/m32-rv32i
```

`make -C soc check-arch-test` verifies that both the official submodule and the
M32 draft config files are present.

The existing target:

```bash
make -C soc test-compliance
```

runs the local `sw/compliance` compliance-style tests. It is a bring-up
harness, not an official certification result.

## ACT4 Requirements

The current `riscv-arch-test` flow generates self-checking ELFs through ACT4.
For M32, the integration uses:

- `test_config.yaml` for the M32 DUT
- UDB YAML describing the implemented ISA and parameters
- `rvmodel_macros.h` implementing pass/fail and optional console behavior
- linker script matching the M32 simulation memory map
- Sail reference model configuration
- `soc/scripts/elf_to_hex.sh` to convert generated ELFs into the current
  `$readmemh` format

ACT4 generates `rvtest_config.h`, `rvtest_config.svh`, and other derived files
inside the work directory from the UDB YAML. The M32 platform directory must not
carry local files with those names because it appears earlier in the compiler
include path and would shadow the generated ACT4 configuration.

Installed local reference tool:

```bash
/home/jones/tools/riscv/bin/sail_riscv_sim --version
```

Expected version for the pinned submodule README is `0.12`.

Bundler for the ACT4 UDB dependency is installed in the user gem path:

```bash
/home/jones/.local/share/gem/ruby/3.0.0/bin/bundle --version
```

The preferred ACT4 tool manager is mise, installed at:

```bash
/home/jones/.local/bin/mise --version
```

The pinned `riscv-arch-test` `.mise.toml` has been trusted and installed. It
provides Ruby 3.4.9, uv 0.11.25, and Bundler 4.0.15 for ACT4.

ACT4 also requires GCC 15 or later. The project Makefile prefers:

```bash
/home/jones/tools/riscv/xpack-riscv-none-elf-gcc-15.2.0-1/bin/riscv-none-elf-gcc --version
```

`generate-arch-tests` copies the official submodule to
`soc/build/riscv-arch-test-src` before running ACT4. This keeps
`soc/third_party/riscv-arch-test` clean even if the generator updates files in
its working tree.

Once ELFs exist under `soc/build/riscv-arch-test/m32-rv32i/elfs`, run:

```bash
make -C soc list-arch-test-elfs
make -C soc test-arch-generated
```

`test-arch-generated` converts each ELF to a hex image and loads the same image
into instruction and data memory. This is necessary because official tests may
contain initialized data sections.

## M32 Constraints To Model

Current core constraints:

- RV32IM_Zicsr_Zifencei_Zca plus no-op `FENCE` / `FENCE.I`
- machine-mode CSR instruction support for the current local test envelope
- trap entry/return support for local CSR tests
- IALIGN=16 when RVC is enabled
- local simulation pass/fail magic address: `0x10001010`
- reset PC: `0x80000000`

Official privileged tests that depend on a fuller machine-mode certification
model, PMP/HPM behavior, timer interrupts, or console I/O remain excluded.

## Next Bring-Up Path

1. Keep refining the out-of-tree M32 ACT4 config under
   `soc/tests/arch/m32-rv32i/`.
2. Keep generated RV32IMC/Zicsr/Zifencei instruction ELFs passing in both
   Icarus and Verilator.
3. Add PMP/HPM/timer modeling before enabling `Sm` or privileged ACT4 tests on
   RTL.
4. Add Spike/Sail comparison artifacts only after the core exposes enough state
   for actionable debug.
