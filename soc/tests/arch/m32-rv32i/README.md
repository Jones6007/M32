# M32 RV32IMC ACT4 Config Draft

This directory contains the first out-of-tree DUT configuration draft for the
official `riscv-arch-test` ACT4 flow.

It is intentionally not part of the `soc/third_party/riscv-arch-test`
submodule. Keeping M32-specific configuration outside the submodule makes the
official test source easier to update.

Current status:

- Draft only; not a certification result.
- Matches the Milestone 4 RV32IMC/Zicsr/Zifencei core as closely as possible.
- Privileged `Sm` tests remain excluded until M32 has a fuller machine-mode
  certification model.
- The existing `make -C soc test-compliance` target runs the local
  `sw/compliance` bring-up tests; `make -C soc test-arch-generated` runs the
  official ACT4 ELFs generated from `soc/third_party/riscv-arch-test`.

Intended ACT4 command, once dependencies are installed:

```bash
cd soc/third_party/riscv-arch-test
CONFIG_FILES=/home/jones/codex_projects/M32/soc/tests/arch/m32-rv32i/test_config.yaml \
WORKDIR=/home/jones/codex_projects/M32/soc/build/riscv-arch-test \
EXTENSIONS=I,M,Zicsr,Zifencei,Zca \
EXCLUDE_EXTENSIONS=Sm \
make --jobs
```

ACT4 generates `rvtest_config.h` and related derived files in the work
directory. Do not add local files with those names here; the platform include
directory is searched before the generated work directory, so local copies can
shadow ACT4 output.

The generated ELFs can be run through:

```bash
make -C soc test-arch-generated
```
