#!/usr/bin/env python3
import argparse
import re
import sys

from compare_retire_traces import format_record, parse_trace


SPIKE_INSTR_RE = re.compile(
    r"^core\s+\d+:\s+0x(?P<pc>[0-9a-fA-F]+)\s+\(0x(?P<instr>[0-9a-fA-F]{8})\)"
)
SPIKE_COMMIT_RE = re.compile(
    r"^core\s+\d+:\s+\d+\s+0x(?P<pc>[0-9a-fA-F]+)\s+"
    r"\(0x(?P<instr>[0-9a-fA-F]{4,8})\)(?P<meta>.*)$"
)
SPIKE_CSR_META = r"(?:\s+c[0-9]+_[A-Za-z0-9_]+\s+0x[0-9a-fA-F]+)?"
SPIKE_WB_RE = re.compile(
    r"\s+x(?P<rd>[0-9]+)\s+0x(?P<data>[0-9a-fA-F]+)" + SPIKE_CSR_META + r"\s*$"
)
SPIKE_LOAD_RE = re.compile(
    r"\s+x(?P<rd>[0-9]+)\s+0x(?P<data>[0-9a-fA-F]+)"
    r"\s+mem\s+0x(?P<addr>[0-9a-fA-F]+)\s*$"
)
SPIKE_MEM_RE = re.compile(
    r"\s+mem\s+0x(?P<addr>[0-9a-fA-F]+)\s+0x(?P<data>[0-9a-fA-F]+)\s*$"
)
SPIKE_CSR_RE = re.compile(
    r"\s+c(?P<csr>[0-9]+)_[A-Za-z0-9_]+\s+0x(?P<data>[0-9a-fA-F]+)\s*$"
)
SPIKE_MULTI_WB_RE = re.compile(r"(?:\s+x[0-9]+\s+0x[0-9a-fA-F]+)+\s*$")
SPIKE_MULTI_WB_ITEM_RE = re.compile(r"\s+x(?P<rd>[0-9]+)\s+0x(?P<data>[0-9a-fA-F]+)")
SPIKE_EXCEPTION_RE = re.compile(
    r"^core\s+\d+:\s+exception\s+(?P<name>[a-zA-Z0-9_]+),\s+"
    r"epc\s+0x(?P<pc>[0-9a-fA-F]+)"
)

CAUSE_BY_SPIKE_EXCEPTION = {
    "trap_instruction_address_misaligned": 0,
    "trap_illegal_instruction": 2,
    "trap_breakpoint": 3,
    "trap_load_address_misaligned": 4,
    "trap_store_address_misaligned": 6,
    "trap_machine_ecall": 11,
}


def store_value(record):
    addr_low = record["mem_addr"] & 0x3
    if record["mem_wstrb"] == 0xF:
        return record["mem_wdata"] & 0xFFFFFFFF
    if record["mem_wstrb"] in (0x1, 0x2, 0x4, 0x8):
        return (record["mem_wdata"] >> (addr_low * 8)) & 0xFF
    if record["mem_wstrb"] == 0x3:
        return record["mem_wdata"] & 0xFFFF
    if record["mem_wstrb"] == 0xC:
        return (record["mem_wdata"] >> 16) & 0xFFFF
    raise ValueError(f"unsupported store strobe 0x{record['mem_wstrb']:x}")


def is_zcmt_table_jump(instr):
    instr16 = instr & 0xFFFF
    return (
        (instr16 & 0x3) == 0x2
        and ((instr16 >> 13) & 0x7) == 0x5
        and ((instr16 >> 10) & 0x7) == 0x0
    )


def zcmt_table_addr(instr, jvt):
    instr16 = instr & 0xFFFF
    index = (instr16 >> 2) & 0xFF
    return ((jvt & 0xFFFFFFC0) + (index << 2)) & 0xFFFFFFFF


def parse_spike_meta_records(path, line, pending, meta, jvt):
    tokens = meta.split()
    if not tokens:
        records = [pending]
        if is_zcmt_table_jump(pending["instr"]):
            records[0]["mem"] = 1
            records[0]["mem_we"] = 0
            records[0]["mem_addr"] = zcmt_table_addr(pending["instr"], jvt)
        return records, jvt

    instr16 = pending["instr"] & 0xFFFF
    next_jvt = jvt
    zcmp_subop = (instr16 >> 8) & 0x1F
    if (
        (instr16 & 0x3) == 0x2
        and ((instr16 >> 13) & 0x7) == 0x5
        and zcmp_subop in (0x18, 0x1A, 0x1C, 0x1E)
    ):
        wbs = []
        stores = []
        loads = []
        idx = 0
        while idx < len(tokens):
            token = tokens[idx]
            if token.startswith("x") and token[1:].isdigit():
                if idx + 1 >= len(tokens):
                    raise ValueError(f"{path}: malformed Spike Zcmp writeback metadata: {line}")
                wbs.append((int(token[1:], 10), int(tokens[idx + 1], 16) & 0xFFFFFFFF))
                idx += 2
            elif token == "mem":
                if idx + 1 >= len(tokens):
                    raise ValueError(f"{path}: malformed Spike Zcmp memory metadata: {line}")
                addr = int(tokens[idx + 1], 16) & 0xFFFFFFFF
                if idx + 2 < len(tokens) and tokens[idx + 2].startswith("0x"):
                    stores.append((addr, int(tokens[idx + 2], 16) & 0xFFFFFFFF))
                    idx += 3
                else:
                    loads.append(addr)
                    idx += 2
            else:
                raise ValueError(f"{path}: unknown Spike commit metadata: {line}")

        records = []
        if zcmp_subop == 0x18:
            for addr, data in sorted(stores):
                record = pending.copy()
                record["mem"] = 1
                record["mem_we"] = 1
                record["mem_addr"] = addr
                record["mem_wdata"] = data
                records.append(record)
            for rd, data in wbs:
                record = pending.copy()
                record["wb"] = 1
                record["rd"] = rd
                record["wbdata"] = data
                records.append(record)
        else:
            load_wbs = [(rd, data) for rd, data in wbs if rd not in (2, 10)]
            tail_wbs = [(rd, data) for rd, data in wbs if rd in (2, 10)]
            if len(load_wbs) != len(loads):
                raise ValueError(f"{path}: malformed Spike Zcmp pop metadata: {line}")
            for (rd, data), addr in zip(load_wbs, sorted(loads)):
                record = pending.copy()
                record["wb"] = 1
                record["rd"] = rd
                record["wbdata"] = data
                record["mem"] = 1
                record["mem_we"] = 0
                record["mem_addr"] = addr
                records.append(record)
            for rd, data in tail_wbs:
                record = pending.copy()
                record["wb"] = 1
                record["rd"] = rd
                record["wbdata"] = data
                records.append(record)
        return records, next_jvt

    records = []
    idx = 0
    while idx < len(tokens):
        token = tokens[idx]
        record = pending.copy()
        if token.startswith("x") and token[1:].isdigit():
            if idx + 1 >= len(tokens):
                raise ValueError(f"{path}: malformed Spike writeback metadata: {line}")
            record["wb"] = 1
            record["rd"] = int(token[1:], 10)
            record["wbdata"] = int(tokens[idx + 1], 16) & 0xFFFFFFFF
            idx += 2
            if idx < len(tokens) and tokens[idx] == "mem":
                if idx + 1 >= len(tokens):
                    raise ValueError(f"{path}: malformed Spike load metadata: {line}")
                if idx + 2 < len(tokens) and tokens[idx + 2].startswith("0x"):
                    records.append(record)
                    continue
                else:
                    record["mem"] = 1
                    record["mem_we"] = 0
                    record["mem_addr"] = int(tokens[idx + 1], 16) & 0xFFFFFFFF
                    idx += 2
            records.append(record)
        elif token == "mem":
            if idx + 1 >= len(tokens):
                raise ValueError(f"{path}: malformed Spike memory metadata: {line}")
            record["mem"] = 1
            record["mem_addr"] = int(tokens[idx + 1], 16) & 0xFFFFFFFF
            if idx + 2 < len(tokens) and tokens[idx + 2].startswith("0x"):
                record["mem_we"] = 1
                record["mem_wdata"] = int(tokens[idx + 2], 16) & 0xFFFFFFFF
                idx += 3
            else:
                record["mem_we"] = 0
                idx += 2
            records.append(record)
        elif token.startswith("c"):
            if idx + 1 >= len(tokens):
                raise ValueError(f"{path}: malformed Spike CSR metadata: {line}")
            if token == "c23_jvt":
                next_jvt = int(tokens[idx + 1], 16) & 0xFFFFFFFF
            idx += 2
        else:
            raise ValueError(f"{path}: unknown Spike commit metadata: {line}")

    if not records:
        records.append(pending)
    if is_zcmt_table_jump(pending["instr"]) and not any(record["mem"] for record in records):
        records[0]["mem"] = 1
        records[0]["mem_we"] = 0
        records[0]["mem_addr"] = zcmt_table_addr(pending["instr"], jvt)
    return records, next_jvt


def parse_spike_log(path, instr_by_pc=None):
    records = []
    pending = None
    jvt = 0
    with open(path, "r", encoding="ascii") as log_file:
        for raw_line in log_file:
            line = raw_line.rstrip("\n")
            instr_match = SPIKE_INSTR_RE.match(line)
            if instr_match is not None:
                pending = {
                    "pc": int(instr_match.group("pc"), 16) & 0xFFFFFFFF,
                    "instr": int(instr_match.group("instr"), 16) & 0xFFFFFFFF,
                    "wb": 0,
                    "rd": 0,
                    "wbdata": 0,
                    "mem": 0,
                    "mem_we": 0,
                    "mem_addr": 0,
                    "mem_wdata": 0,
                    "mem_wstrb": 0,
                    "trap": 0,
                    "cause": 0,
                }
                continue

            commit_match = SPIKE_COMMIT_RE.match(line)
            if commit_match is not None:
                if pending is None:
                    pc = int(commit_match.group("pc"), 16) & 0xFFFFFFFF
                    instr_text = commit_match.group("instr")
                    instr = int(instr_text, 16) & 0xFFFFFFFF
                    if instr_by_pc is not None and pc in instr_by_pc:
                        instr = instr_by_pc[pc]
                    pending = {
                        "pc": pc,
                        "instr": instr,
                        "wb": 0,
                        "rd": 0,
                        "wbdata": 0,
                        "mem": 0,
                        "mem_we": 0,
                        "mem_addr": 0,
                        "mem_wdata": 0,
                        "mem_wstrb": 0,
                        "trap": 0,
                        "cause": 0,
                    }
                pc = int(commit_match.group("pc"), 16) & 0xFFFFFFFF
                instr_text = commit_match.group("instr")
                instr = int(instr_text, 16) & 0xFFFFFFFF
                pending_instr = pending["instr"]
                if len(instr_text) <= 4:
                    pending_instr &= 0xFFFF
                if (pc != pending["pc"]) or (instr != pending_instr):
                    raise ValueError(f"{path}: Spike commit does not match pending instruction: {line}")
                meta = commit_match.group("meta")
                parsed_records, jvt = parse_spike_meta_records(path, line, pending, meta, jvt)
                records.extend(parsed_records)
                pending = None
                continue

            exception_match = SPIKE_EXCEPTION_RE.match(line)
            if exception_match is not None:
                name = exception_match.group("name")
                if name not in CAUSE_BY_SPIKE_EXCEPTION:
                    raise ValueError(f"{path}: unsupported Spike exception {name}")
                epc = int(exception_match.group("pc"), 16) & 0xFFFFFFFF
                if pending is None:
                    if instr_by_pc is None or epc not in instr_by_pc:
                        raise ValueError(f"{path}: Spike exception without instruction: {line}")
                    pending = {
                        "pc": epc,
                        "instr": instr_by_pc[epc],
                        "wb": 0,
                        "rd": 0,
                        "wbdata": 0,
                        "mem": 0,
                        "mem_we": 0,
                        "mem_addr": 0,
                        "mem_wdata": 0,
                        "mem_wstrb": 0,
                        "trap": 0,
                        "cause": 0,
                    }
                if epc != pending["pc"]:
                    raise ValueError(f"{path}: Spike exception EPC does not match pending instruction: {line}")
                pending["trap"] = 1
                pending["cause"] = CAUSE_BY_SPIKE_EXCEPTION[name]
                records.append(pending)
                pending = None

    if not records:
        raise ValueError(f"{path}: no Spike records found")
    return records


def compare_record(idx, m32, spike):
    for key in ("pc", "instr", "trap", "cause"):
        if m32[key] != spike[key]:
            return f"{key} mismatch"

    if m32["trap"]:
        return None

    if m32["wb"] != spike["wb"]:
        return "writeback valid mismatch"
    if m32["wb"]:
        for key in ("rd", "wbdata"):
            if m32[key] != spike[key]:
                return f"{key} mismatch"

    if m32["mem"] != spike["mem"]:
        return "memory valid mismatch"
    if m32["mem"]:
        if m32["mem_we"] != spike["mem_we"]:
            return "memory write-enable mismatch"
        if m32["mem_addr"] != spike["mem_addr"]:
            return "memory address mismatch"
        if m32["mem_we"] and (store_value(m32) != spike["mem_wdata"]):
            return "memory write data mismatch"
    return None


def main():
    parser = argparse.ArgumentParser(description="Compare M32 retire trace against Spike commits.")
    parser.add_argument("--m32-trace", required=True, help="M32 retire trace")
    parser.add_argument("--spike-log", required=True, help="Spike commit log")
    parser.add_argument("--stop-at-store", type=lambda value: int(value, 0), default=None)
    args = parser.parse_args()

    try:
        m32_records = parse_trace(args.m32_trace)
        instr_by_pc = {record["pc"]: record["instr"] for record in m32_records}
        spike_records = parse_spike_log(args.spike_log, instr_by_pc)
    except ValueError as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1

    if args.stop_at_store is not None:
        stop_addr = args.stop_at_store & 0xFFFFFFFF
        m32_records = truncate_at_store(m32_records, stop_addr)
        spike_records = truncate_at_store(spike_records, stop_addr)

    if len(m32_records) != len(spike_records):
        print(
            f"FAIL: lockstep length mismatch: M32 has {len(m32_records)} records, "
            f"Spike has {len(spike_records)} records",
            file=sys.stderr,
        )
        return 1

    for idx, (m32_record, spike_record) in enumerate(zip(m32_records, spike_records)):
        reason = compare_record(idx, m32_record, spike_record)
        if reason is not None:
            print(f"FAIL: Spike lockstep {reason} at record {idx}", file=sys.stderr)
            print(f"  M32:   {format_record(m32_record)}", file=sys.stderr)
            print(f"  Spike: {format_record(spike_record)}", file=sys.stderr)
            return 1

    print(f"PASS: Spike lockstep matches M32 retire trace ({len(m32_records)} records)")
    return 0


def truncate_at_store(records, addr):
    truncated = []
    for record in records:
        truncated.append(record)
        if record["mem"] and record["mem_we"] and record["mem_addr"] == addr:
            break
    return truncated


if __name__ == "__main__":
    sys.exit(main())
