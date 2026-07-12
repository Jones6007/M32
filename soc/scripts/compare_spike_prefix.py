#!/usr/bin/env python3
import argparse
import re
import sys

from compare_retire_traces import parse_trace


SPIKE_INSTR_RE = re.compile(
    r"^core\s+\d+:\s+0x(?P<pc>[0-9a-fA-F]+)\s+\(0x(?P<instr>[0-9a-fA-F]{8})\)"
)


def parse_spike_log(path):
    records = []
    with open(path, "r", encoding="ascii") as log_file:
        for raw_line in log_file:
            line = raw_line.rstrip("\n")
            match = SPIKE_INSTR_RE.match(line)
            if match is None:
                continue
            records.append(
                {
                    "pc": int(match.group("pc"), 16),
                    "instr": int(match.group("instr"), 16),
                }
            )
    if not records:
        raise ValueError(f"{path}: no Spike instruction records found")
    return records


def main():
    parser = argparse.ArgumentParser(
        description="Compare an M32 retire trace prefix against Spike instruction commits."
    )
    parser.add_argument("--m32-trace", required=True, help="M32 retire trace")
    parser.add_argument("--spike-log", required=True, help="Spike -l commit log")
    parser.add_argument("--spike-pc-base", type=lambda value: int(value, 0), default=0)
    parser.add_argument("--m32-pc-base", type=lambda value: int(value, 0), default=0)
    parser.add_argument("--count", type=int, required=True, help="number of records to compare")
    args = parser.parse_args()

    try:
        m32_records = parse_trace(args.m32_trace)
        spike_records = parse_spike_log(args.spike_log)
    except ValueError as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1

    if len(m32_records) < args.count:
        print(
            f"FAIL: M32 trace has {len(m32_records)} records, need {args.count}",
            file=sys.stderr,
        )
        return 1
    if len(spike_records) < args.count:
        print(
            f"FAIL: Spike log has {len(spike_records)} records, need {args.count}",
            file=sys.stderr,
        )
        return 1

    for idx in range(args.count):
        m32_pc = m32_records[idx]["pc"] - args.m32_pc_base
        spike_pc = spike_records[idx]["pc"] - args.spike_pc_base
        m32_instr = m32_records[idx]["instr"]
        spike_instr = spike_records[idx]["instr"]
        if (m32_pc != spike_pc) or (m32_instr != spike_instr):
            print(f"FAIL: Spike prefix mismatch at record {idx}", file=sys.stderr)
            print(f"  M32:   pc={m32_pc:08x} instr={m32_instr:08x}", file=sys.stderr)
            print(f"  Spike: pc={spike_pc:08x} instr={spike_instr:08x}", file=sys.stderr)
            return 1

    print(f"PASS: Spike prefix matches M32 retire trace ({args.count} records)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
