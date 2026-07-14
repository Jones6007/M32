# M32 Compliance-Style Tests

This directory contains local compliance-style assembly tests for the current
RV32IMC/Zicsr/Zifencei core baseline. They are not a replacement for the official
riscv-arch-test suite, but they use a shared test environment and make target so
the SoC can run a compliance-style flow now.

Current pass/fail ABI:

- pass: store `0x00000001` to `0x10001010`
- fail: store any other value to `0x10001010`

Run:

```bash
make -C soc list-compliance-tests
make -C soc test-compliance
```

The tests run with both Icarus Verilog and Verilator. Add new tests under one
of the extension directories listed by `COMPLIANCE_EXTS` in `soc/Makefile`;
the Makefile discovers them automatically and emits hex files under
`soc/build/compliance/<extension>/`.

Current coverage:

- ALU register/immediate behavior
- conditional branches
- JAL/JALR link and target behavior
- load/store byte-lane behavior
- LUI/AUIPC behavior
- RV32M multiply/divide/remainder behavior
- RV32C compressed arithmetic/control/load/store smoke behavior
- Zicsr CSR read/write/set/clear behavior
- Zifencei `fence.i` decode/execute behavior
