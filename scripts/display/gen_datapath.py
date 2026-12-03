#!/usr/bin/env python3
"""Block diagram of seg_display (graphviz). Writes docs/img/display_datapath.{svg,png}."""
import subprocess, pathlib
out = pathlib.Path(__file__).resolve().parents[2] / "docs/img"
dot = r'''
digraph G {
  rankdir=LR; nodesep=0.5; ranksep=0.6; fontname="Helvetica";
  node [shape=box, style="rounded,filled", fillcolor="#e8f0fe", fontname="Helvetica", fontsize=13, margin="0.2,0.12"];
  edge [fontname="Helvetica", fontsize=11];
  clk   [shape=plaintext, style="", label="clk (100 MHz)"];
  value [shape=plaintext, style="", label="value[3:0]\n(counter 0..15)"];
  ref   [label="refresh counter\ncounterN, N = 17\n(en=1, clr=0, inc=1)"];
  inv_s [label="inv", shape=triangle, fillcolor="#fff3cd"];
  b2b   [label="bin2bcd4"];
  mux   [label="mux2_4\n(s=0: ones, s=1: tens)", fillcolor="#e6f4ea"];
  dec   [label="seg7_dec"];
  an0   [shape=plaintext, style="", label="AN0 = s   (active low)"];
  an4   [shape=plaintext, style="", label="AN4 = s'  (active low)"];
  anx   [shape=plaintext, style="", label="AN1-3, AN5-7 = '1'"];
  cath  [shape=plaintext, style="", label="seg[6:0] = CA..CG\n(active low)"];
  bcd1  [shape=plaintext, style="", label="bcd1[3:0]"];
  bcd2  [shape=plaintext, style="", label="bcd2[3:0]"];
  clk -> ref;
  ref -> inv_s [label="s = q(16)"];
  ref -> mux   [label="s = q(16)"];
  ref -> an0   [label="s"];
  inv_s -> an4 [label="s'"];
  value -> b2b [label="4"];
  b2b -> mux [label="ones[3:0]  (a)"];
  b2b -> mux [label="000 & tens  (b)"];
  b2b -> bcd1 [style=dashed, label="ones"];
  b2b -> bcd2 [style=dashed, label="000 & tens"];
  mux -> dec [label="digit[3:0]"];
  dec -> cath [label="7"];
  {rank=same; an0; an4; anx}
}
'''
for fmt, extra in (("svg", []), ("png", ["-Gdpi=170"])):
    subprocess.run(["dot", f"-T{fmt}", *extra, "-o", str(out / f"display_datapath.{fmt}")],
                   input=dot.encode(), check=True)
