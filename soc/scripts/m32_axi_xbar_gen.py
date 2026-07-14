#!/usr/bin/env python3
"""Generate a partial-crossbar AXI-lite interconnect from a YAML topology spec.

The spec describes an M-master by N-slave sparse crossbar: which masters reach
which slaves, each slave's address decode (base/mask), and per-master / per-slave
read-only flags. The generated Verilog is a self-contained file holding one top
module plus one demux submodule per master and one arbiter submodule per slave,
each isomorphic to the hand-written m32_axi_interconnect_3x1 / m32_axi_arbiter_2x1
so it obeys the same single-beat AXI4-lite subset (32-bit addr/data, 4-bit wstrb,
2-bit resp, single outstanding, round-robin per slave).
"""

from __future__ import annotations

import argparse
import math
import sys
from dataclasses import dataclass, field
from pathlib import Path


# --- AXI4-lite (single beat) channel signal tables --------------------------
# Direction is given as seen on a *master* port (one that drives a slave). A
# slave-facing port (one a master drives into) flips every direction.
WRITE_SIGNALS = [
    ("awaddr", 32, "out"),
    ("awvalid", 1, "out"),
    ("awready", 1, "in"),
    ("wdata", 32, "out"),
    ("wstrb", 4, "out"),
    ("wvalid", 1, "out"),
    ("wready", 1, "in"),
    ("bresp", 2, "in"),
    ("bvalid", 1, "in"),
    ("bready", 1, "out"),
]
READ_SIGNALS = [
    ("araddr", 32, "out"),
    ("arvalid", 1, "out"),
    ("arready", 1, "in"),
    ("rdata", 32, "in"),
    ("rresp", 2, "in"),
    ("rvalid", 1, "in"),
    ("rready", 1, "out"),
]


@dataclass
class Master:
    name: str
    read_only: bool = False


@dataclass
class Slave:
    name: str
    base: int = 0
    mask: int = 0
    read_only: bool = False


@dataclass
class Xbar:
    module: str
    masters: list[Master]
    slaves: list[Slave]
    conn: dict[str, list[str]] = field(default_factory=dict)
    data_width: int = 32
    addr_width: int = 32

    def slave(self, name: str) -> Slave:
        for s in self.slaves:
            if s.name == name:
                return s
        raise KeyError(name)


class SpecError(Exception):
    """Raised for any invalid YAML topology; carries a precise message."""


# --- helpers ----------------------------------------------------------------
def hex32(value: int) -> str:
    return f"32'h{(value >> 16) & 0xFFFF:04x}_{value & 0xFFFF:04x}"


def idx_width(count: int) -> int:
    return max(1, math.ceil(math.log2(count))) if count > 1 else 1


def channels_for(read_only: bool) -> str:
    return "r" if read_only else "wr"


def flip(direction: str) -> str:
    return "in" if direction == "out" else "out"


def port_lines(prefix: str, drives_slave: bool, channels: str) -> list[str]:
    """Port declaration lines (no trailing comma) for one AXI bundle."""
    sigs: list[tuple[str, int, str]] = []
    if "w" in channels:
        sigs += WRITE_SIGNALS
    if "r" in channels:
        sigs += READ_SIGNALS
    out: list[str] = []
    for name, width, mdir in sigs:
        direction = mdir if drives_slave else flip(mdir)
        keyword = "output" if direction == "out" else "input"
        wstr = f"[{width - 1}:0]" if width > 1 else ""
        out.append(f"    {keyword:<6} wire {wstr:<7}{prefix}_{name}")
    return out


def inst_conns(port_prefix: str, wire_prefix: str, channels: str) -> list[str]:
    """`.port(wire)` connection lines for one AXI bundle instantiation."""
    sigs: list[tuple[str, int, str]] = []
    if "w" in channels:
        sigs += WRITE_SIGNALS
    if "r" in channels:
        sigs += READ_SIGNALS
    return [f"        .{port_prefix}_{name}({wire_prefix}_{name})" for name, _, _ in sigs]


def wire_decls(prefix: str, channels: str) -> list[str]:
    sigs: list[tuple[str, int, str]] = []
    if "w" in channels:
        sigs += WRITE_SIGNALS
    if "r" in channels:
        sigs += READ_SIGNALS
    out: list[str] = []
    for name, width, _ in sigs:
        wstr = f"[{width - 1}:0] " if width > 1 else ""
        out.append(f"    wire {wstr}{prefix}_{name};")
    return out


def onehot_to_idx(oh: str, count: int, idxw: int) -> str:
    if count <= 1:
        return f"{idxw}'d0"
    terms = " : ".join(f"{oh}[{i}] ? {idxw}'d{i}" for i in range(1, count))
    return f"({terms} : {idxw}'d0)"


# --- arbiter (N masters -> 1 slave) -----------------------------------------
def emit_arbiter(mod: str, n: int, read_only: bool) -> str:
    """N-to-1 round-robin arbiter, generalizing m32_axi_arbiter_2x1.

    Rotating-pointer round-robin (the 2-way last_grant idiom does not extend):
    grant the lowest-index requester at-or-after rr_ptr, else wrap; rr_ptr then
    advances past the grant. Single outstanding, payload held in *_q.
    """
    idxw = idx_width(n)
    has_w = not read_only
    ch = channels_for(read_only)
    L: list[str] = []
    L.append(f"module {mod} (")
    L.append("    input  wire        clk,")
    L.append("    input  wire        rst_n,")
    L.append("")
    body_ports: list[str] = []
    for i in range(n):
        body_ports += port_lines(f"s{i}_axi", drives_slave=False, channels=ch)
    body_ports += port_lines("m_axi", drives_slave=True, channels=ch)
    L.append(",\n".join(body_ports))
    L.append(");")

    # -- read path (always present) --
    L.append("    reg rd_busy;")
    L.append(f"    reg [{idxw - 1}:0] rd_sel;")
    L.append(f"    reg [{idxw - 1}:0] rd_ptr;")
    L.append("    reg [31:0] rd_addr_q;")
    L.append("")
    L.append(f"    wire [{n - 1}:0] rd_req;")
    for i in range(n):
        L.append(f"    assign rd_req[{i}] = s{i}_axi_arvalid;")
    L.append(f"    wire [{n - 1}:0] rd_ge_ptr = {{{n}{{1'b1}}}} << rd_ptr;")
    L.append(f"    wire [{n - 1}:0] rd_hi = rd_req & rd_ge_ptr;")
    L.append(f"    wire [{n - 1}:0] rd_grant_hi = rd_hi & (~rd_hi + 1'b1);")
    L.append(f"    wire [{n - 1}:0] rd_grant_lo = rd_req & (~rd_req + 1'b1);")
    L.append(f"    wire [{n - 1}:0] rd_grant = (|rd_hi) ? rd_grant_hi : rd_grant_lo;")
    L.append(f"    wire [{idxw - 1}:0] rd_grant_idx = {onehot_to_idx('rd_grant', n, idxw)};")
    L.append("    wire rd_start = !rd_busy && (|rd_req) && m_axi_arready;")
    L.append("    wire rd_resp_done = rd_busy && m_axi_rvalid && m_axi_rready;")
    # selected araddr mux
    araddr_mux = " : ".join(f"rd_grant[{i}] ? s{i}_axi_araddr" for i in range(n - 1))
    if araddr_mux:
        araddr_mux = f"({araddr_mux} : s{n - 1}_axi_araddr)"
    else:
        araddr_mux = "s0_axi_araddr"
    L.append(f"    wire [31:0] rd_sel_araddr = {araddr_mux};")
    sel_rready = " : ".join(f"(rd_sel == {idxw}'d{i}) ? s{i}_axi_rready" for i in range(n - 1))
    sel_rready = f"({sel_rready} : s{n - 1}_axi_rready)" if sel_rready else "s0_axi_rready"
    L.append(f"    wire rd_sel_rready = {sel_rready};")
    L.append("")
    L.append("    assign m_axi_araddr = rd_busy ? rd_addr_q : rd_sel_araddr;")
    L.append("    assign m_axi_arvalid = !rd_busy && (|rd_req);")
    L.append("    assign m_axi_rready = rd_busy && rd_sel_rready;")
    for i in range(n):
        L.append(f"    assign s{i}_axi_arready = !rd_busy && rd_grant[{i}] && m_axi_arready;")
        L.append(f"    assign s{i}_axi_rvalid = rd_busy && (rd_sel == {idxw}'d{i}) && m_axi_rvalid;")
        L.append(f"    assign s{i}_axi_rdata = m_axi_rdata;")
        L.append(f"    assign s{i}_axi_rresp = m_axi_rresp;")
    L.append("")

    # -- write path --
    if has_w:
        L.append("    reg wr_busy;")
        L.append(f"    reg [{idxw - 1}:0] wr_sel;")
        L.append(f"    reg [{idxw - 1}:0] wr_ptr;")
        L.append("    reg wr_aw_sent;")
        L.append("    reg wr_w_sent;")
        L.append("    reg [31:0] wr_addr_q;")
        L.append("    reg [31:0] wr_data_q;")
        L.append("    reg [3:0]  wr_strb_q;")
        L.append("")
        L.append(f"    wire [{n - 1}:0] wr_req;")
        for i in range(n):
            L.append(f"    assign wr_req[{i}] = s{i}_axi_awvalid && s{i}_axi_wvalid;")
        L.append(f"    wire [{n - 1}:0] wr_ge_ptr = {{{n}{{1'b1}}}} << wr_ptr;")
        L.append(f"    wire [{n - 1}:0] wr_hi = wr_req & wr_ge_ptr;")
        L.append(f"    wire [{n - 1}:0] wr_grant_hi = wr_hi & (~wr_hi + 1'b1);")
        L.append(f"    wire [{n - 1}:0] wr_grant_lo = wr_req & (~wr_req + 1'b1);")
        L.append(f"    wire [{n - 1}:0] wr_grant = (|wr_hi) ? wr_grant_hi : wr_grant_lo;")
        L.append(f"    wire [{idxw - 1}:0] wr_grant_idx = {onehot_to_idx('wr_grant', n, idxw)};")
        L.append("    wire wr_start = !wr_busy && (|wr_req);")
        L.append("    wire wr_resp_done = wr_busy && m_axi_bvalid && m_axi_bready;")

        def sel_mux(sig: str, per_input: str) -> str:
            terms = " : ".join(
                f"wr_grant[{i}] ? s{i}_axi_{per_input}" for i in range(n - 1)
            )
            return f"({terms} : s{n - 1}_axi_{per_input})" if terms else f"s0_axi_{per_input}"

        L.append(f"    wire [31:0] wr_sel_awaddr = {sel_mux('awaddr', 'awaddr')};")
        L.append(f"    wire [31:0] wr_sel_wdata = {sel_mux('wdata', 'wdata')};")
        L.append(f"    wire [3:0]  wr_sel_wstrb = {sel_mux('wstrb', 'wstrb')};")
        sel_bready = " : ".join(
            f"(wr_sel == {idxw}'d{i}) ? s{i}_axi_bready" for i in range(n - 1)
        )
        sel_bready = (
            f"({sel_bready} : s{n - 1}_axi_bready)" if sel_bready else "s0_axi_bready"
        )
        L.append(f"    wire wr_sel_bready = {sel_bready};")
        L.append("")
        L.append("    assign m_axi_awaddr = wr_addr_q;")
        L.append("    assign m_axi_awvalid = wr_busy && !wr_aw_sent;")
        L.append("    assign m_axi_wdata = wr_data_q;")
        L.append("    assign m_axi_wstrb = wr_strb_q;")
        L.append("    assign m_axi_wvalid = wr_busy && !wr_w_sent;")
        L.append("    assign m_axi_bready = wr_busy && wr_sel_bready;")
        for i in range(n):
            L.append(f"    assign s{i}_axi_awready = !wr_busy && wr_grant[{i}];")
            L.append(f"    assign s{i}_axi_wready = !wr_busy && wr_grant[{i}];")
            L.append(f"    assign s{i}_axi_bvalid = wr_busy && (wr_sel == {idxw}'d{i}) && m_axi_bvalid;")
            L.append(f"    assign s{i}_axi_bresp = m_axi_bresp;")
        L.append("")

    # -- sequential --
    L.append("    always @(posedge clk) begin")
    L.append("        if (!rst_n) begin")
    L.append("            rd_busy <= 1'b0;")
    L.append(f"            rd_sel <= {idxw}'d0;")
    L.append(f"            rd_ptr <= {idxw}'d0;")
    L.append("            rd_addr_q <= 32'b0;")
    if has_w:
        L.append("            wr_busy <= 1'b0;")
        L.append(f"            wr_sel <= {idxw}'d0;")
        L.append(f"            wr_ptr <= {idxw}'d0;")
        L.append("            wr_aw_sent <= 1'b0;")
        L.append("            wr_w_sent <= 1'b0;")
        L.append("            wr_addr_q <= 32'b0;")
        L.append("            wr_data_q <= 32'b0;")
        L.append("            wr_strb_q <= 4'b0000;")
    L.append("        end else begin")
    L.append("            if (rd_resp_done) begin")
    L.append("                rd_busy <= 1'b0;")
    L.append("            end")
    L.append("            if (rd_start) begin")
    L.append("                rd_busy <= 1'b1;")
    L.append("                rd_sel <= rd_grant_idx;")
    L.append(f"                rd_ptr <= (rd_grant_idx == {idxw}'d{n - 1}) ? {idxw}'d0 : (rd_grant_idx + {idxw}'d1);")
    L.append("                rd_addr_q <= rd_sel_araddr;")
    L.append("            end")
    if has_w:
        L.append("")
        L.append("            if (wr_resp_done) begin")
        L.append("                wr_busy <= 1'b0;")
        L.append("            end")
        L.append("            if (wr_busy && !wr_aw_sent && m_axi_awready) begin")
        L.append("                wr_aw_sent <= 1'b1;")
        L.append("            end")
        L.append("            if (wr_busy && !wr_w_sent && m_axi_wready) begin")
        L.append("                wr_w_sent <= 1'b1;")
        L.append("            end")
        L.append("            if (wr_start) begin")
        L.append("                wr_busy <= 1'b1;")
        L.append("                wr_sel <= wr_grant_idx;")
        L.append(f"                wr_ptr <= (wr_grant_idx == {idxw}'d{n - 1}) ? {idxw}'d0 : (wr_grant_idx + {idxw}'d1);")
        L.append("                wr_aw_sent <= 1'b0;")
        L.append("                wr_w_sent <= 1'b0;")
        L.append("                wr_addr_q <= wr_sel_awaddr;")
        L.append("                wr_data_q <= wr_sel_wdata;")
        L.append("                wr_strb_q <= wr_sel_wstrb;")
        L.append("            end")
    L.append("        end")
    L.append("    end")
    L.append("endmodule")
    L.append("")
    return "\n".join(L)


# --- demux (1 master -> M slaves) -------------------------------------------
def emit_demux(mod: str, master: Master, targets: list[Slave]) -> str:
    """1-to-M address demux, generalizing m32_axi_interconnect_3x1.

    Reads forward to any matched target; writes forward only to writable
    targets, return SLVERR for a write that hits a read-only target, and DECERR
    when unmapped. A read-only master omits the whole write path.
    """
    m = len(targets)
    rsel_w = idx_width(m)
    has_w = not master.read_only
    rw_targets = [k for k, s in enumerate(targets) if not s.read_only]
    wsel_w = idx_width(len(rw_targets)) if rw_targets else 1

    L: list[str] = []
    params = []
    for k, s in enumerate(targets):
        params.append(f"    parameter [31:0] SLAVE{k}_BASE = {hex32(s.base)}")
        params.append(f"    parameter [31:0] SLAVE{k}_MASK = {hex32(s.mask)}")
    L.append(f"module {mod} #(")
    L.append(",\n".join(params))
    L.append(") (")
    L.append("    input  wire        clk,")
    L.append("    input  wire        rst_n,")
    L.append("")
    body_ports = port_lines("s_axi", drives_slave=False, channels=channels_for(master.read_only))
    for k, s in enumerate(targets):
        # m-side write channels track the slave (a read-only master ties them 0)
        body_ports += port_lines(f"m{k}_axi", drives_slave=True, channels=channels_for(s.read_only))
    L.append(",\n".join(body_ports))
    L.append(");")
    if has_w:
        L.append("    localparam [1:0] AXI_RESP_SLVERR = 2'b10;")
    L.append("    localparam [1:0] AXI_RESP_DECERR = 2'b11;")
    L.append("    localparam [1:0] RD_IDLE = 2'd0;")
    L.append("    localparam [1:0] RD_RESP = 2'd1;")
    L.append("    localparam [1:0] RD_ERR = 2'd2;")
    if has_w:
        L.append("    localparam [1:0] WR_IDLE = 2'd0;")
        L.append("    localparam [1:0] WR_SEND = 2'd1;")
        L.append("    localparam [1:0] WR_RESP = 2'd2;")
        L.append("    localparam [1:0] WR_ERR = 2'd3;")
    L.append("")

    # ---- read path ----
    L.append("    reg [1:0] rd_state;")
    L.append(f"    reg [{rsel_w - 1}:0] rd_sel;")
    L.append("")
    for k in range(m):
        prev = [f"read_match_{j}" for j in range(k)]
        guard = ("!(" + " || ".join(prev) + ") && ") if prev else ""
        L.append(f"    wire read_match_{k} = ((s_axi_araddr & SLAVE{k}_MASK) == SLAVE{k}_BASE);")
    for k in range(m):
        prev = [f"read_match_{j}" for j in range(k)]
        guard = ("!(" + " || ".join(prev) + ") && ") if prev else ""
        L.append(f"    wire read_to_{k} = {guard}read_match_{k};")
    L.append("    wire read_mapped = " + " || ".join(f"read_to_{k}" for k in range(m)) + ";")
    rsel_expr = " : ".join(f"read_to_{k} ? {rsel_w}'d{k}" for k in range(m - 1))
    rsel_expr = f"{rsel_expr} : {rsel_w}'d{m - 1}" if rsel_expr else f"{rsel_w}'d0"
    L.append(f"    wire [{rsel_w - 1}:0] read_sel = {rsel_expr};")
    tgt_arready = " : ".join(f"read_to_{k} ? m{k}_axi_arready" for k in range(m - 1))
    tgt_arready = f"{tgt_arready} : m{m - 1}_axi_arready" if tgt_arready else "m0_axi_arready"
    L.append(f"    wire read_target_arready = {tgt_arready};")
    L.append("    wire read_done = s_axi_rvalid && s_axi_rready;")
    L.append("    wire read_can_accept = (rd_state == RD_IDLE) || read_done;")
    L.append("    wire ar_accept = s_axi_arvalid && s_axi_arready;")
    rd_rvalid = " : ".join(f"(rd_sel == {rsel_w}'d{k}) ? m{k}_axi_rvalid" for k in range(m - 1))
    rd_rvalid = f"({rd_rvalid} : m{m - 1}_axi_rvalid)" if rd_rvalid else "m0_axi_rvalid"
    L.append(f"    wire rd_target_rvalid = {rd_rvalid};")
    rd_rresp = " : ".join(f"(rd_sel == {rsel_w}'d{k}) ? m{k}_axi_rresp" for k in range(m - 1))
    rd_rresp = f"({rd_rresp} : m{m - 1}_axi_rresp)" if rd_rresp else "m0_axi_rresp"
    L.append(f"    wire [1:0] rd_target_rresp = {rd_rresp};")
    rd_rdata = " : ".join(f"(rd_sel == {rsel_w}'d{k}) ? m{k}_axi_rdata" for k in range(m - 1))
    rd_rdata = f"({rd_rdata} : m{m - 1}_axi_rdata)" if rd_rdata else "m0_axi_rdata"
    L.append(f"    wire [31:0] rd_target_rdata = {rd_rdata};")
    L.append("")
    L.append("    assign s_axi_arready = read_can_accept && (!read_mapped || read_target_arready);")
    L.append("    assign s_axi_rvalid = (rd_state == RD_ERR) || ((rd_state == RD_RESP) && rd_target_rvalid);")
    L.append("    assign s_axi_rresp = (rd_state == RD_ERR) ? AXI_RESP_DECERR : rd_target_rresp;")
    L.append("    assign s_axi_rdata = (rd_state == RD_ERR) ? 32'b0 : rd_target_rdata;")
    for k in range(m):
        L.append(f"    assign m{k}_axi_araddr = s_axi_araddr;")
        L.append(f"    assign m{k}_axi_arvalid = read_can_accept && s_axi_arvalid && read_to_{k};")
        L.append(f"    assign m{k}_axi_rready = (rd_state == RD_RESP) && (rd_sel == {rsel_w}'d{k}) && s_axi_rready;")
    L.append("")

    # ---- write path ----
    if not has_w:
        # read-only master: tie off the write outputs of every writable target
        for k, s in enumerate(targets):
            if s.read_only:
                continue
            L.append(f"    assign m{k}_axi_awaddr = 32'b0;")
            L.append(f"    assign m{k}_axi_awvalid = 1'b0;")
            L.append(f"    assign m{k}_axi_wdata = 32'b0;")
            L.append(f"    assign m{k}_axi_wstrb = 4'b0000;")
            L.append(f"    assign m{k}_axi_wvalid = 1'b0;")
            L.append(f"    assign m{k}_axi_bready = 1'b1;")
        L.append("")
    if has_w:
        L.append("    reg [1:0] wr_state;")
        L.append(f"    reg [{wsel_w - 1}:0] wr_sel;")
        L.append("    reg [1:0] wr_err_resp;")
        L.append("    reg aw_hold_valid;")
        L.append("    reg [31:0] aw_hold_addr;")
        L.append("    reg w_hold_valid;")
        L.append("    reg [31:0] w_hold_data;")
        L.append("    reg [3:0]  w_hold_strb;")
        L.append("    reg wr_aw_sent;")
        L.append("    reg wr_w_sent;")
        L.append("")
        L.append("    wire aw_accept = s_axi_awvalid && s_axi_awready;")
        L.append("    wire w_accept = s_axi_wvalid && s_axi_wready;")
        L.append("    wire have_aw = aw_hold_valid || aw_accept;")
        L.append("    wire have_w = w_hold_valid || w_accept;")
        L.append("    wire [31:0] write_addr = aw_hold_valid ? aw_hold_addr : s_axi_awaddr;")
        L.append("    wire [31:0] write_data = w_hold_valid ? w_hold_data : s_axi_wdata;")
        L.append("    wire [3:0] write_strb = w_hold_valid ? w_hold_strb : s_axi_wstrb;")
        for k in range(m):
            L.append(f"    wire write_match_{k} = ((write_addr & SLAVE{k}_MASK) == SLAVE{k}_BASE);")
        for k in range(m):
            prev = [f"write_match_{j}" for j in range(k)]
            guard = ("!(" + " || ".join(prev) + ") && ") if prev else ""
            L.append(f"    wire write_hit_{k} = {guard}write_match_{k};")
        # forwardable writes (writable targets)
        fwd_terms = [f"write_hit_{k}" for k in rw_targets]
        L.append("    wire write_mapped = " + (" || ".join(fwd_terms) if fwd_terms else "1'b0") + ";")
        ro_terms = [f"write_hit_{k}" for k, s in enumerate(targets) if s.read_only]
        L.append("    wire write_slverr = " + (" || ".join(ro_terms) if ro_terms else "1'b0") + ";")
        # write select among rw targets -> wsel index j (0..len(rw)-1)
        if rw_targets:
            wsel_expr = " : ".join(
                f"write_hit_{k} ? {wsel_w}'d{j}" for j, k in enumerate(rw_targets[:-1])
            )
            last_j = len(rw_targets) - 1
            wsel_expr = (
                f"{wsel_expr} : {wsel_w}'d{last_j}" if wsel_expr else f"{wsel_w}'d0"
            )
            L.append(f"    wire [{wsel_w - 1}:0] write_sel = {wsel_expr};")
        L.append("    wire write_done = s_axi_bvalid && s_axi_bready;")
        L.append("    wire write_can_accept = (wr_state == WR_IDLE) || write_done;")
        L.append("    wire write_start = write_can_accept && have_aw && have_w;")
        if rw_targets:
            aw_rdy = " : ".join(
                f"(wr_sel == {wsel_w}'d{j}) ? m{k}_axi_awready"
                for j, k in enumerate(rw_targets[:-1])
            )
            aw_rdy = f"({aw_rdy} : m{rw_targets[-1]}_axi_awready)" if aw_rdy else f"m{rw_targets[0]}_axi_awready"
            L.append(f"    wire wr_target_awready = {aw_rdy};")
            w_rdy = " : ".join(
                f"(wr_sel == {wsel_w}'d{j}) ? m{k}_axi_wready"
                for j, k in enumerate(rw_targets[:-1])
            )
            w_rdy = f"({w_rdy} : m{rw_targets[-1]}_axi_wready)" if w_rdy else f"m{rw_targets[0]}_axi_wready"
            L.append(f"    wire wr_target_wready = {w_rdy};")
            b_val = " : ".join(
                f"(wr_sel == {wsel_w}'d{j}) ? m{k}_axi_bvalid"
                for j, k in enumerate(rw_targets[:-1])
            )
            b_val = f"({b_val} : m{rw_targets[-1]}_axi_bvalid)" if b_val else f"m{rw_targets[0]}_axi_bvalid"
            L.append(f"    wire wr_target_bvalid = {b_val};")
            b_rsp = " : ".join(
                f"(wr_sel == {wsel_w}'d{j}) ? m{k}_axi_bresp"
                for j, k in enumerate(rw_targets[:-1])
            )
            b_rsp = f"({b_rsp} : m{rw_targets[-1]}_axi_bresp)" if b_rsp else f"m{rw_targets[0]}_axi_bresp"
            L.append(f"    wire [1:0] wr_target_bresp = {b_rsp};")
        else:
            L.append("    wire wr_target_bvalid = 1'b0;")
            L.append("    wire [1:0] wr_target_bresp = 2'b00;")
        L.append("")
        L.append("    assign s_axi_awready = write_can_accept && !aw_hold_valid;")
        L.append("    assign s_axi_wready = write_can_accept && !w_hold_valid;")
        L.append("    assign s_axi_bvalid = (wr_state == WR_ERR) || ((wr_state == WR_RESP) && wr_target_bvalid);")
        L.append("    assign s_axi_bresp = (wr_state == WR_ERR) ? wr_err_resp : wr_target_bresp;")
        for j, k in enumerate(rw_targets):
            L.append(f"    assign m{k}_axi_awaddr = aw_hold_addr;")
            L.append(f"    assign m{k}_axi_awvalid = (wr_state == WR_SEND) && (wr_sel == {wsel_w}'d{j}) && !wr_aw_sent;")
            L.append(f"    assign m{k}_axi_wdata = w_hold_data;")
            L.append(f"    assign m{k}_axi_wstrb = w_hold_strb;")
            L.append(f"    assign m{k}_axi_wvalid = (wr_state == WR_SEND) && (wr_sel == {wsel_w}'d{j}) && !wr_w_sent;")
            L.append(f"    assign m{k}_axi_bready = (wr_state == WR_RESP) && (wr_sel == {wsel_w}'d{j}) && s_axi_bready;")
        L.append("")

    # ---- sequential ----
    L.append("    always @(posedge clk) begin")
    L.append("        if (!rst_n) begin")
    L.append("            rd_state <= RD_IDLE;")
    L.append(f"            rd_sel <= {rsel_w}'d0;")
    if has_w:
        L.append("            wr_state <= WR_IDLE;")
        L.append(f"            wr_sel <= {wsel_w}'d0;")
        L.append("            wr_err_resp <= AXI_RESP_DECERR;")
        L.append("            aw_hold_valid <= 1'b0;")
        L.append("            aw_hold_addr <= 32'b0;")
        L.append("            w_hold_valid <= 1'b0;")
        L.append("            w_hold_data <= 32'b0;")
        L.append("            w_hold_strb <= 4'b0000;")
        L.append("            wr_aw_sent <= 1'b0;")
        L.append("            wr_w_sent <= 1'b0;")
    L.append("        end else begin")
    # read fsm
    L.append("            case (rd_state)")
    L.append("                RD_IDLE: begin")
    L.append("                    if (ar_accept) begin")
    L.append("                        rd_sel <= read_sel;")
    L.append("                        rd_state <= read_mapped ? RD_RESP : RD_ERR;")
    L.append("                    end")
    L.append("                end")
    L.append("                RD_RESP: begin")
    L.append("                    if (read_done) begin")
    L.append("                        if (ar_accept) begin")
    L.append("                            rd_sel <= read_sel;")
    L.append("                            rd_state <= read_mapped ? RD_RESP : RD_ERR;")
    L.append("                        end else begin")
    L.append("                            rd_state <= RD_IDLE;")
    L.append("                        end")
    L.append("                    end")
    L.append("                end")
    L.append("                default: begin")
    L.append("                    if (read_done) begin")
    L.append("                        if (ar_accept) begin")
    L.append("                            rd_sel <= read_sel;")
    L.append("                            rd_state <= read_mapped ? RD_RESP : RD_ERR;")
    L.append("                        end else begin")
    L.append("                            rd_state <= RD_IDLE;")
    L.append("                        end")
    L.append("                    end")
    L.append("                end")
    L.append("            endcase")
    if has_w:
        L.append("")
        L.append("            if (aw_accept) begin")
        L.append("                aw_hold_valid <= 1'b1;")
        L.append("                aw_hold_addr <= s_axi_awaddr;")
        L.append("            end")
        L.append("            if (w_accept) begin")
        L.append("                w_hold_valid <= 1'b1;")
        L.append("                w_hold_data <= s_axi_wdata;")
        L.append("                w_hold_strb <= s_axi_wstrb;")
        L.append("            end")
        L.append("")
        # write fsm: shared "accept" block used by IDLE / WR_RESP-done / WR_ERR-done
        accept_lines = [
            "                    aw_hold_valid <= write_mapped;",
            "                    aw_hold_addr <= write_addr;",
            "                    w_hold_valid <= write_mapped;",
            "                    w_hold_data <= write_data;",
            "                    w_hold_strb <= write_strb;",
        ]
        if rw_targets:
            accept_lines.append("                    wr_sel <= write_sel;")
        accept_lines += [
            "                    wr_err_resp <= write_slverr ? AXI_RESP_SLVERR : AXI_RESP_DECERR;",
            "                    wr_aw_sent <= 1'b0;",
            "                    wr_w_sent <= 1'b0;",
            "                    wr_state <= write_mapped ? WR_SEND : WR_ERR;",
        ]
        accept_block = "\n".join(accept_lines)
        L.append("            case (wr_state)")
        L.append("                WR_IDLE: begin")
        L.append("                    if (write_start) begin")
        L.append("\n".join("    " + x if x.strip() else x for x in accept_block.split("\n")))
        L.append("                    end")
        L.append("                end")
        L.append("                WR_SEND: begin")
        L.append("                    if (!wr_aw_sent && wr_target_awready) begin")
        L.append("                        wr_aw_sent <= 1'b1;")
        L.append("                    end")
        L.append("                    if (!wr_w_sent && wr_target_wready) begin")
        L.append("                        wr_w_sent <= 1'b1;")
        L.append("                    end")
        L.append("                    if ((wr_aw_sent || wr_target_awready) && (wr_w_sent || wr_target_wready)) begin")
        L.append("                        wr_state <= WR_RESP;")
        L.append("                        aw_hold_valid <= 1'b0;")
        L.append("                        w_hold_valid <= 1'b0;")
        L.append("                    end")
        L.append("                end")
        for state in ("WR_RESP", "default"):
            L.append(f"                {state}: begin")
            L.append("                    if (write_done) begin")
            L.append("                        if (write_start) begin")
            L.append("\n".join("        " + x if x.strip() else x for x in accept_block.split("\n")))
            L.append("                        end else begin")
            L.append("                            wr_state <= WR_IDLE;")
            L.append("                        end")
            L.append("                    end")
            L.append("                end")
        L.append("            endcase")
    L.append("        end")
    L.append("    end")
    L.append("endmodule")
    L.append("")
    return "\n".join(L)


# --- top --------------------------------------------------------------------
def emit_top(xbar: Xbar) -> str:
    L: list[str] = []
    L.append(f"module {xbar.module} (")
    L.append("    input  wire        clk,")
    L.append("    input  wire        rst_n,")
    L.append("")
    ports: list[str] = []
    for mst in xbar.masters:
        ports += port_lines(f"s_{mst.name}_axi", drives_slave=False,
                            channels=channels_for(mst.read_only))
    for slv in xbar.slaves:
        ports += port_lines(f"m_{slv.name}_axi", drives_slave=True,
                            channels=channels_for(slv.read_only))
    L.append(",\n".join(ports))
    L.append(");")
    L.append("")

    demux_targets: dict[str, list[Slave]] = {}
    for mst in xbar.masters:
        demux_targets[mst.name] = [xbar.slave(n) for n in xbar.conn.get(mst.name, [])]

    # slave inputs, in master order: list of (master_name, demux_port_index k)
    slave_inputs: dict[str, list[tuple[str, int]]] = {s.name: [] for s in xbar.slaves}
    for mst in xbar.masters:
        for k, slv in enumerate(demux_targets[mst.name]):
            slave_inputs[slv.name].append((mst.name, k))

    def net_for(mst_name: str, slv: Slave) -> str:
        """Net a demux m-port and the slave sink share.

        When the slave has a single master (passthrough) the demux drives the
        top slave port directly; otherwise it drives a per-edge intermediate
        bundle that the slave's arbiter consumes.
        """
        if len(slave_inputs[slv.name]) == 1:
            return f"m_{slv.name}_axi"
        return f"x_{mst_name}_{slv.name}"

    # intermediate wires only for arbitrated (N>=2) slaves
    for mst in xbar.masters:
        for slv in demux_targets[mst.name]:
            if len(slave_inputs[slv.name]) >= 2:
                L += wire_decls(f"x_{mst.name}_{slv.name}", channels_for(slv.read_only))
    L.append("")

    # tie off slaves with no master
    for slv in xbar.slaves:
        if len(slave_inputs[slv.name]) == 0:
            ch = channels_for(slv.read_only)
            L.append(f"    // slave '{slv.name}' has no master; tie off")
            for name, width, mdir in (WRITE_SIGNALS if "w" in ch else []) + READ_SIGNALS:
                if mdir == "out":
                    val = f"{width}'b0" if width > 1 else "1'b0"
                    L.append(f"    assign m_{slv.name}_axi_{name} = {val};")
            L.append("")

    # instantiate demuxes
    for mst in xbar.masters:
        targets = demux_targets[mst.name]
        if not targets:
            continue
        mod = f"{xbar.module}_demux_{mst.name}"
        L.append(f"    {mod} u_demux_{mst.name} (")
        conns: list[str] = ["        .clk(clk)", "        .rst_n(rst_n)"]
        conns += inst_conns("s_axi", f"s_{mst.name}_axi", channels_for(mst.read_only))
        for k, slv in enumerate(targets):
            conns += inst_conns(f"m{k}_axi", net_for(mst.name, slv), channels_for(slv.read_only))
        L.append(",\n".join(conns))
        L.append("    );")
        L.append("")

    # instantiate per-slave arbiters (N>=2 only)
    for slv in xbar.slaves:
        inputs = slave_inputs[slv.name]
        if len(inputs) < 2:
            continue
        ch = channels_for(slv.read_only)
        mod = f"{xbar.module}_arb_{slv.name}"
        L.append(f"    {mod} u_arb_{slv.name} (")
        conns = ["        .clk(clk)", "        .rst_n(rst_n)"]
        for p, (mst_name, _k) in enumerate(inputs):
            conns += inst_conns(f"s{p}_axi", f"x_{mst_name}_{slv.name}", ch)
        conns += inst_conns("m_axi", f"m_{slv.name}_axi", ch)
        L.append(",\n".join(conns))
        L.append("    );")
        L.append("")

    L.append("endmodule")
    L.append("")
    return "\n".join(L)


def emit_module(xbar: Xbar) -> str:
    parts: list[str] = []
    parts.append(emit_top(xbar))
    demux_targets = {
        m.name: [xbar.slave(n) for n in xbar.conn.get(m.name, [])] for m in xbar.masters
    }
    slave_input_count = {s.name: 0 for s in xbar.slaves}
    for m in xbar.masters:
        for slv in demux_targets[m.name]:
            slave_input_count[slv.name] += 1
    for mst in xbar.masters:
        targets = demux_targets[mst.name]
        if targets:
            parts.append(emit_demux(f"{xbar.module}_demux_{mst.name}", mst, targets))
    for slv in xbar.slaves:
        if slave_input_count[slv.name] >= 2:
            parts.append(emit_arbiter(f"{xbar.module}_arb_{slv.name}", slave_input_count[slv.name], slv.read_only))
    header = (
        "`default_nettype none\n"
        "// GENERATED by scripts/m32_axi_xbar_gen.py -- do not edit; edit the YAML spec.\n"
        "/* verilator lint_off DECLFILENAME */\n\n"
    )
    body = "\n".join(parts)
    return header + body + "\n`default_nettype wire\n"


# --- spec loading and validation --------------------------------------------
def _mask_from_size(size: int) -> int:
    if size <= 0 or (size & (size - 1)) != 0:
        raise SpecError(f"size 0x{size:x} must be a positive power of two")
    return (~(size - 1)) & 0xFFFFFFFF


def load_spec(path: Path) -> Xbar:
    try:
        import yaml  # noqa: PLC0415
    except ImportError as exc:  # pragma: no cover
        raise SpecError(
            "PyYAML is required (pip install pyyaml) to read crossbar specs"
        ) from exc

    raw = yaml.safe_load(path.read_text())
    if not isinstance(raw, dict):
        raise SpecError("spec must be a YAML mapping")

    module = raw.get("module")
    if not module or not isinstance(module, str):
        raise SpecError("spec is missing a string 'module' name")

    data_width = int(raw.get("data_width", 32))
    addr_width = int(raw.get("addr_width", 32))
    if data_width != 32 or addr_width != 32:
        raise SpecError("v1 supports only data_width=32 and addr_width=32")

    masters: list[Master] = []
    for entry in raw.get("masters", []) or []:
        if not isinstance(entry, dict) or "name" not in entry:
            raise SpecError(f"master entry missing 'name': {entry!r}")
        masters.append(Master(name=str(entry["name"]), read_only=bool(entry.get("read_only", False))))
    if not masters:
        raise SpecError("spec has no masters")

    slaves: list[Slave] = []
    for entry in raw.get("slaves", []) or []:
        if not isinstance(entry, dict) or "name" not in entry:
            raise SpecError(f"slave entry missing 'name': {entry!r}")
        base = int(entry.get("base", 0))
        if "mask" in entry and "size" in entry:
            raise SpecError(f"slave '{entry['name']}' gives both mask and size")
        if "size" in entry:
            mask = _mask_from_size(int(entry["size"]))
        elif "mask" in entry:
            mask = int(entry["mask"]) & 0xFFFFFFFF
        else:
            raise SpecError(f"slave '{entry['name']}' needs mask or size")
        slaves.append(Slave(name=str(entry["name"]), base=base & 0xFFFFFFFF,
                            mask=mask, read_only=bool(entry.get("read_only", False))))
    if not slaves:
        raise SpecError("spec has no slaves")

    conn = raw.get("connections", {}) or {}
    if not isinstance(conn, dict):
        raise SpecError("'connections' must be a mapping of master -> [slaves]")
    conn = {str(k): [str(x) for x in (v or [])] for k, v in conn.items()}

    xbar = Xbar(module=module, masters=masters, slaves=slaves, conn=conn,
                data_width=data_width, addr_width=addr_width)
    validate(xbar)
    return xbar


def validate(xbar: Xbar) -> None:
    m_names = [m.name for m in xbar.masters]
    s_names = [s.name for s in xbar.slaves]
    if len(set(m_names)) != len(m_names):
        raise SpecError("duplicate master names")
    if len(set(s_names)) != len(s_names):
        raise SpecError("duplicate slave names")
    s_by_name = {s.name: s for s in xbar.slaves}

    for m in xbar.masters:
        if m.name not in xbar.conn:
            raise SpecError(f"master '{m.name}' has no 'connections' entry")
    for key in xbar.conn:
        if key not in m_names:
            raise SpecError(f"connections references unknown master '{key}'")

    for m in xbar.masters:
        targets = xbar.conn.get(m.name, [])
        if not targets:
            print(f"warning: master '{m.name}' connects to no slaves", file=sys.stderr)
        seen = set()
        for sn in targets:
            if sn not in s_by_name:
                raise SpecError(f"master '{m.name}' connects to unknown slave '{sn}'")
            if sn in seen:
                raise SpecError(f"master '{m.name}' lists slave '{sn}' twice")
            seen.add(sn)
        # per-master decode sanity: base within mask, and no ambiguous overlap
        for sn in targets:
            s = s_by_name[sn]
            if s.base & ~s.mask & 0xFFFFFFFF:
                raise SpecError(
                    f"slave '{sn}' base {hex32(s.base)} has bits outside mask {hex32(s.mask)}"
                )
        for i in range(len(targets)):
            for j in range(i + 1, len(targets)):
                a = s_by_name[targets[i]]
                b = s_by_name[targets[j]]
                cm = a.mask & b.mask
                if (a.base & cm) == (b.base & cm):
                    print(
                        f"warning: master '{m.name}' targets '{a.name}' and '{b.name}' "
                        f"overlap in decode; earlier one wins by priority",
                        file=sys.stderr,
                    )

    for s in xbar.slaves:
        reached = any(s.name in xbar.conn.get(m.name, []) for m in xbar.masters)
        if not reached:
            print(f"warning: slave '{s.name}' is not reached by any master", file=sys.stderr)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("spec", type=Path, help="YAML topology spec")
    parser.add_argument("output", type=Path, nargs="?", help="output .v path")
    parser.add_argument("--stdout", action="store_true", help="write to stdout")
    parser.add_argument("--check", action="store_true", help="validate only; no emit")
    args = parser.parse_args()

    try:
        xbar = load_spec(args.spec)
    except SpecError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1

    if args.check:
        print(f"ok: {args.spec} ({len(xbar.masters)} masters x {len(xbar.slaves)} slaves)")
        return 0

    text = emit_module(xbar)
    if args.stdout or args.output is None:
        sys.stdout.write(text)
    else:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(text)
        print(f"wrote {args.output} ({xbar.module})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
