#!/usr/bin/env python3
"""Timing diagram from the GHDL VCD (sim/build_display/tb_seg_display.vcd) for value = 12.
Writes docs/img/display_timing.{svg,png}.  Run sim/run_display.sh first."""
import pathlib, re
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt

ROOT = pathlib.Path(__file__).resolve().parents[2]
VCD = ROOT / "sim/build_display/tb_seg_display.vcd"
VALUE = 12
DIG = {"1000000": "0", "1111001": "1", "0100100": "2", "0110000": "3", "0011001": "4",
       "0010010": "5", "0000010": "6", "1111000": "7", "0000000": "8", "0010000": "9"}

ids, scope, in_dut = {}, [], False
ev = []  # (time, id, value)
t = 0
with open(VCD) as f:
    for line in f:
        line = line.strip()
        if line.startswith("$scope"): scope.append(line.split()[2])
        elif line.startswith("$upscope"): scope.pop()
        elif line.startswith("$var"):
            p = line.split()
            if scope[-2:] == ["tb_seg_display"] or scope == ["tb_seg_display"] or scope[-1] == "tb_seg_display":
                ids[p[3]] = re.sub(r"\[.*", "", p[4])
        elif line.startswith("#"): t = int(line[1:])
        elif line and line[0] in "01" and len(line) > 1 and line[1:] in ids: ev.append((t, ids[line[1:]], line[0]))
        elif line.startswith("b"):
            v, i = line[1:].split()
            if i in ids: ev.append((t, ids[i], v))
# reconstruct state at each time
state, timeline = {}, []
for tm, n, v in ev:
    state[n] = v; timeline.append((tm, dict(state)))
# window where value == 12
sel = [(tm, s) for tm, s in timeline if s.get("value") == format(VALUE, "04b")]
t0, t1 = sel[0][0], sel[-1][0]
def at(tm):
    last = {}
    for a, s in timeline:
        if a > tm: break
        last = s
    return last
tt = list(range(t0, t1, 1000))  # sample every 1 ns (fs resolution in VCD)
tt = sorted({t0 + i * 5000 for i in range((t1 - t0) // 5000)})
clk = [int(at(x)["clk"]) for x in tt]
an0 = [int(at(x)["an"][-1]) for x in tt]
an4 = [int(at(x)["an"][-5]) for x in tt]
seg = [at(x)["seg"] for x in tt]
x = [(a - t0) / 1e6 for a in tt]
fig, ax = plt.subplots(4, 1, figsize=(11, 5.2), sharex=True)
for a, d, n in zip(ax[:3], (clk, an0, an4), ("clk", "AN0 (= s, active low)", "AN4 (= s', active low)")):
    a.step(x, d, where="post", color="#1f4e79"); a.set_ylabel(n, rotation=0, ha="right", va="center")
    a.set_ylim(-.3, 1.3); a.set_yticks([0, 1])
a = ax[3]; a.set_ylim(0, 1); a.set_yticks([])
a.set_ylabel("CA..CG\n(digit shown)", rotation=0, ha="right", va="center")
start = 0
for i in range(1, len(tt) + 1):
    if i == len(tt) or seg[i] != seg[start]:
        a.axvspan(x[start], x[min(i, len(x) - 1)], color="#cfe8cf" if start % 2 else "#e8d9cf", alpha=.8)
        a.text((x[start] + x[min(i, len(x) - 1)]) / 2, .5, DIG.get(seg[start], "?"), ha="center", va="center", fontsize=16)
        start = i
ax[3].set_xlabel("time (ns), simulation with REFRESH_BIT = 2  (s toggles every 4 clk; on the board every 2^16 clk = 655 us)")
fig.suptitle(f"seg_display timing, value = {VALUE}: AN0 shows ones (2), AN4 shows tens (1)")
fig.tight_layout(); 
for ext in ("svg", "png"): fig.savefig(ROOT / f"docs/img/display_timing.{ext}", dpi=170)
print("timing ok", t0, t1)
