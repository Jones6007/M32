#!/usr/bin/env python3
import argparse
import re
import sys


TRACE_RE = re.compile(
    r"^pc=(?P<pc>[0-9a-fA-F]{8}) "
    r"instr=(?P<instr>[0-9a-fA-F]{8}) "
    r"wb=(?P<wb>[01]) "
    r"rd=(?P<rd>[0-9]+) "
    r"wbdata=(?P<wbdata>[0-9a-fA-F]{8}) "
    r"mem=(?P<mem>[01]) "
    r"mem_we=(?P<mem_we>[01]) "
    r"mem_addr=(?P<mem_addr>[0-9a-fA-F]{8}) "
    r"mem_wdata=(?P<mem_wdata>[0-9a-fA-F]{8}) "
    r"mem_wstrb=(?P<mem_wstrb>[0-9a-fA-F]) "
    r"trap=(?P<trap>[01]) "
    r"cause=(?P<cause>[0-9a-fA-F]{8})$"
)


def parse_trace(path):
    records = []
    with open(path, "r", encoding="ascii") as trace_file:
        for line_no, raw_line in enumerate(trace_file, start=1):
            line = raw_line.rstrip("\n")
            match = TRACE_RE.match(line)
            if match is None:
                raise ValueError(f"{path}:{line_no}: malformed retire trace line: {line}")
            item = match.groupdict()
            record = {
                "pc": int(item["pc"], 16),
                "instr": int(item["instr"], 16),
                "wb": int(item["wb"], 10),
                "rd": int(item["rd"], 10),
                "wbdata": int(item["wbdata"], 16),
                "mem": int(item["mem"], 10),
                "mem_we": int(item["mem_we"], 10),
                "mem_addr": int(item["mem_addr"], 16),
                "mem_wdata": int(item["mem_wdata"], 16),
                "mem_wstrb": int(item["mem_wstrb"], 16),
                "trap": int(item["trap"], 10),
                "cause": int(item["cause"], 16),
            }
            if record["rd"] > 31:
                raise ValueError(f"{path}:{line_no}: rd out of range: {record['rd']}")
            if record["mem"] == 0 and (record["mem_we"] != 0 or record["mem_wstrb"] != 0):
                raise ValueError(f"{path}:{line_no}: inactive memory record has write metadata")
            if record["trap"] == 0 and record["cause"] != 0:
                raise ValueError(f"{path}:{line_no}: non-trap record has non-zero cause")
            records.append(record)
    if not records:
        raise ValueError(f"{path}: retire trace is empty")
    return records


def format_record(record):
    return (
        f"pc={record['pc']:08x} instr={record['instr']:08x} "
        f"wb={record['wb']} rd={record['rd']} wbdata={record['wbdata']:08x} "
        f"mem={record['mem']} mem_we={record['mem_we']} "
        f"mem_addr={record['mem_addr']:08x} mem_wdata={record['mem_wdata']:08x} "
        f"mem_wstrb={record['mem_wstrb']:x} trap={record['trap']} "
        f"cause={record['cause']:08x}"
    )


def main():
    parser = argparse.ArgumentParser(description="Compare two M32 retire traces.")
    parser.add_argument("expected", help="first retire trace")
    parser.add_argument("actual", help="second retire trace")
    args = parser.parse_args()

    try:
        expected = parse_trace(args.expected)
        actual = parse_trace(args.actual)
    except ValueError as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1

    if len(expected) != len(actual):
        print(
            f"FAIL: retire trace length mismatch: {args.expected} has {len(expected)} "
            f"records, {args.actual} has {len(actual)} records",
            file=sys.stderr,
        )
        return 1

    for idx, (exp_record, act_record) in enumerate(zip(expected, actual)):
        if exp_record != act_record:
            print(f"FAIL: retire trace mismatch at record {idx}", file=sys.stderr)
            print(f"  {args.expected}: {format_record(exp_record)}", file=sys.stderr)
            print(f"  {args.actual}: {format_record(act_record)}", file=sys.stderr)
            return 1

    print(f"PASS: retire traces match ({len(expected)} records)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
