#!/usr/bin/env python3
"""Generate the block diagrams, ASM charts, datapath and control-path diagrams (Graphviz).
Outputs docs/img/<name>.svg and .png.   usage: python3 scripts/gen_diagrams.py"""
import os, subprocess, textwrap

OUT = os.path.join(os.path.dirname(__file__), '..', 'docs', 'img')
os.makedirs(OUT, exist_ok=True)

FONT = 'fontname="Helvetica"'
HDR = f'''  graph [{FONT}, fontsize=12, nodesep=0.35, ranksep=0.45, pad=0.3];
  node  [{FONT}, fontsize=11];
  edge  [{FONT}, fontsize=10];
'''

def render(name, body, engine='dot'):
    src = body if body.lstrip().startswith(('digraph', 'graph')) else f'digraph G {{\n{HDR}{body}\n}}'
    path = os.path.join(OUT, name)
    with open(path + '.dot', 'w') as f:
        f.write(src)
    for fmt in ('svg', 'png'):
        args = [engine, f'-T{fmt}', path + '.dot', '-o', f'{path}.{fmt}']
        if fmt == 'png':
            args.insert(1, '-Gdpi=150')
        subprocess.run(args, check=True)
    os.remove(path + '.dot')
    print('wrote', name)

def esc(s):
    return s.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')

# ------------------------------------------------------------------------------------------
# ASM chart helpers: state box (rectangle, name + code on top, Moore outputs inside),
# decision box (diamond), conditional output box (rounded rectangle / oval)
# ------------------------------------------------------------------------------------------
class ASM:
    def __init__(self, title):
        self.lines = [f'  labelloc="t"; label=<<b>{esc(title)}</b>>; fontsize=15;',
                      '  node [margin="0.12,0.06"];', '  edge [arrowsize=0.7];']
        self.n = 0
        self.names = {}

    def state(self, sid, name, code, outputs=()):
        self.names[sid] = name.split(':')[0].strip().split('_')[0] if ':' in name else name.split('_')[0]
        rows = ''.join(f'<tr><td align="left">{esc(o)}</td></tr>' for o in outputs) \
            or '<tr><td> </td></tr>'
        lab = (f'<<table border="0" cellborder="0" cellspacing="0">'
               f'<tr><td align="left"><b>{esc(name)}</b></td><td align="right"><font color="#555555">{esc(code)}</font></td></tr>'
               f'<tr><td colspan="2"><table border="1" cellborder="0" cellspacing="0" cellpadding="4" bgcolor="#eaf2ff">{rows}</table></td></tr></table>>')
        self.lines.append(f'  {sid} [shape=plaintext, label={lab}];')

    def dec(self, cond):
        self.n += 1
        d = f'd{self.n}'
        self.lines.append(f'  {d} [shape=diamond, style=filled, fillcolor="#fff6d5", label="{cond}", margin="0.02,0.02"];')
        return d

    def cond(self, outputs):
        self.n += 1
        c = f'c{self.n}'
        lab = '\\n'.join(outputs)
        self.lines.append(f'  {c} [shape=box, style="rounded,filled", fillcolor="#e6f5e6", label="{lab}"];')
        return c

    def edge(self, a, b, label='', **kw):
        # a return path (back up the chart) is drawn as a connector circle naming the
        # target state, the usual ASM-chart convention, instead of a long crossing arrow
        if kw.get('constraint') == 'false':
            kw.pop('constraint')
            self.n += 1
            k = f'k{self.n}'
            self.lines.append(f'  {k} [shape=circle, width=0.5, fixedsize=false, style=filled, '
                              f'fillcolor="#ffffff", fontsize=9, margin="0.02,0.02", label="{self.names.get(b, b)}"];')
            b = k
        attrs = [f'label="{label}"'] if label else []
        attrs += [f'{k}="{v}"' for k, v in kw.items()]
        self.lines.append(f'  {a} -> {b} [{", ".join(attrs)}];')

    def same(self, *ids):
        self.lines.append('  {rank=same; ' + '; '.join(ids) + ';}')

    def render(self, name):
        render(name, '\n'.join(self.lines))

# ------------------------------------------------------------------------------------------
# 1. System block diagram (figure 9 equivalent)
# ------------------------------------------------------------------------------------------
render('system_block', r'''
  rankdir=LR; compound=true;
  labelloc="t"; label=<<b>debuggable_tlc - system block diagram (all blocks on GClock = 100 MHz, one active-high reset)</b>>;
  node [shape=box, style="rounded,filled", fillcolor="#eaf2ff"];
  subgraph cluster_in { label="Nexys A7 inputs"; style=dashed; color="#888888";
    clk [label="CLK100MHZ\n(GClock)", shape=plaintext, style=""];
    rst [label="CPU_RESETN\n(GReset, active low)", shape=plaintext, style=""];
    btn [label="BTNC\n(SSCS car sensor)", shape=plaintext, style=""];
    sw1 [label="SW[3:0]\nSW1 green time", shape=plaintext, style=""];
    sw2 [label="SW[7:4]\nSW2 yellow time", shape=plaintext, style=""];
    rx  [label="UART_TXD_IN\n(RxD, from PC)", shape=plaintext, style=""];
  }
  subgraph cluster_fpga { label="Artix-7 FPGA  (top_level -> debuggable_tlc)"; color="#3366aa"; penwidth=2;
    inv  [label="inv\nreset = GReset'", fillcolor="#fff6d5"];
    div  [label="clk_div\n(en_1hz, en_100hz)"];
    tl   [label="traffic_light\n(Lab 3 FSM, 4 states:\nMg_Sr  My_Sr  Mr_Sg  Mr_Sy)", fillcolor="#e6f5e6"];
    cpu  [label="uart_fsm\n(simulated microcontroller,\ninterrupt mode)", fillcolor="#ffe8e0"];
    uart [label="uart\n(RDR TDR SCCR SCSR, TX, RX,\nbaud generator, addr. decoder,\ninterrupt generator)", fillcolor="#f0e6ff"];
    disp [label="seg_display\n(bin2bcd4, refresh mux,\nseg7_dec)"];
  }
  subgraph cluster_out { label="Nexys A7 outputs"; style=dashed; color="#888888";
    leds [label="LED16 RGB (MSTL)\nLED17 RGB (SSTL)", shape=plaintext, style=""];
    seg  [label="CA..CG, AN[7:0]\n(AN0 = ones, AN4 = tens)", shape=plaintext, style=""];
    tx   [label="UART_RXD_OUT\n(TxD, to PC)", shape=plaintext, style=""];
  }
  pc [label="PC serial terminal\n38400 8N1\n(PuTTY / Tera Term)", shape=box3d, fillcolor="#ffffff"];
  rst -> inv;
  clk -> div;
  div -> tl [label="en_1hz,\nen_100hz"];
  btn -> tl; sw1 -> tl; sw2 -> tl;
  tl -> leds [label="MSTL[2:0]\nSSTL[2:0]"];
  tl -> cpu  [label="state info\n[1:0]", penwidth=2];
  tl -> disp [label="count[3:0]", penwidth=2];
  disp -> seg [label="SEG[6:0], AN[7:0]\n(BCD1, BCD2)"];
  cpu -> uart [label="Select, R/W',\nADDR[1:0],\nDATA[7:0] (din)", penwidth=2];
  uart -> cpu [label="DATA[7:0] (dout),\nIRQ", penwidth=2, color="#aa3333", fontcolor="#aa3333"];
  rx -> uart; uart -> tx;
  tx -> pc [label="debug messages\n\"Mg_Sr\\r\" ..."];
  pc -> rx [label="key press\n(toggles case)"];
  inv -> div [style=dotted, label="reset (to all blocks)", arrowhead=none];
''')

# ------------------------------------------------------------------------------------------
# 2. UART block diagram (figure 3 equivalent)
# ------------------------------------------------------------------------------------------
render('uart_block', r'''
  rankdir=LR;
  labelloc="t"; label=<<b>uart - internal organisation (figure 3)</b>>;
  node [shape=box, style="filled", fillcolor="#eaf2ff"];
  din  [label="din[7:0]\n(CPU -> UART)", shape=plaintext, style=""];
  ctl  [label="Select, R/W',\nADDR[1:0]", shape=plaintext, style=""];
  rxd  [label="RxD", shape=plaintext, style=""];
  dec  [label="addr_decoder\nrd_rdr  wr_tdr\nrd_scsr rd_sccr wr_sccr", fillcolor="#fff6d5"];
  sccr [label="{SCCR|TIE|RIE|-|-|-|SEL2|SEL1|SEL0}", shape=record];
  baud [label="baud_gen\nDIV(SEL): 163 .. 20833\nen_x8, en_bclk", fillcolor="#e6f5e6"];
  subgraph cluster_tx { label="uart_tx"; color="#3366aa";
    tdr  [label="TDR[7:0]", shape=record];
    tsr  [label="{TSR[8:1] = data|TSR[0] = TxD}", shape=record];
    txc  [label="TX control FSM\nIDLE SYNCH TDATA\n+ bct[3:0]", fillcolor="#ffe8e0"];
  }
  subgraph cluster_rx { label="uart_rx"; color="#3366aa";
    sync [label="2-FF\nsynchroniser"];
    rsr  [label="RSR[7:0]", shape=record];
    rdr  [label="RDR[7:0]", shape=record];
    rxc  [label="RX control FSM\nIDLE START RECV\n+ ct1[2:0], ct2[3:0]", fillcolor="#ffe8e0"];
  }
  scsr [label="{SCSR|TDRE|RDRF|0|0|0|0|OE|FE}", shape=record];
  irq  [label="irq_gen\nIRQ = TIE.TDRE + RIE.(RDRF+OE)", fillcolor="#fff6d5"];
  mux  [label="read mux\n00: RDR  01: SCSR  1d: SCCR\n(gated by Select.R/W')", shape=trapezium, orientation=270, fillcolor="#f0e6ff"];
  dout [label="dout[7:0]\n(UART -> CPU)", shape=plaintext, style=""];
  txd  [label="TxD", shape=plaintext, style=""];
  irqo [label="IRQ", shape=plaintext, style=""];
  ctl -> dec;
  din -> sccr [label="wr_sccr"]; din -> tdr [label="wr_tdr"];
  sccr -> baud [label="SEL[2:0]"];
  baud -> txc [label="en_bclk"]; baud -> rxc [label="en_x8"];
  tdr -> tsr [label="loadTSR"]; txc -> tsr [label="load/start/shift", style=dashed];
  tsr -> txd;
  rxd -> sync -> rsr [label="shift"]; sync -> rxc [label="r"];
  rsr -> rdr [label="loadRDR"]; rxc -> rsr [style=dashed];
  txc -> scsr [label="TDRE"]; rxc -> scsr [label="RDRF OE FE"];
  sccr -> irq [label="TIE RIE"]; scsr -> irq;
  rdr -> mux; scsr -> mux; sccr -> mux;
  mux -> dout; irq -> irqo;
  dec -> mux [style=dashed, label="Select.R/W'"];
''')

# ------------------------------------------------------------------------------------------
# 3. ASM charts
# ------------------------------------------------------------------------------------------
# 3a. traffic light (Lab 3 FSM, 4 states). All transitions on the 1 Hz enable.
a = ASM('ASM chart - traffic light controller (4 states, Moore lights; state register enabled by en_1hz)')
a.state('A', 'A : Mg_Sr', 'y1y0 = 00', ['MSTL = G, SSTL = R', 'state = 00', 'sel_ss = 0, tm_clr', 'ss_clr'])
a.state('C', 'C : My_Sr', 'y1y0 = 01', ['MSTL = Y, SSTL = R', 'state = 01', 'sel_ss = 0, ms_clr', 'ss_clr'])
a.state('D', 'D : Mr_Sg', 'y1y0 = 11', ['MSTL = R, SSTL = G', 'state = 11', 'sel_ss = 1, ms_clr', 'tm_clr'])
a.state('E', 'E : Mr_Sy', 'y1y0 = 10', ['MSTL = R, SSTL = Y', 'state = 10', 'sel_ss = 1, ms_clr', 'ss_clr'])
dA1 = a.dec('c\\n(ms_cnt >= SW1)'); cA = a.cond(['ms_inc']); dA2 = a.dec('x\\n(car)')
a.edge('A', dA1); a.edge(dA1, cA, '0'); a.edge(cA, 'A', constraint='false'); a.edge(dA1, dA2, '1')
a.edge(dA2, 'A', '0', constraint='false'); a.edge(dA2, 'C', '1')
dC = a.dec('t\\n(tm_cnt >= SW2)'); cC = a.cond(['tm_inc'])
a.edge('C', dC); a.edge(dC, cC, '0'); a.edge(cC, 'C', constraint='false'); a.edge(dC, 'D', '1')
dD = a.dec('c\\n(ss_cnt >= SW1)'); cD = a.cond(['ss_inc'])
a.edge('D', dD); a.edge(dD, cD, '0'); a.edge(cD, 'D', constraint='false'); a.edge(dD, 'E', '1')
dE = a.dec('t\\n(tm_cnt >= SW2)'); cE = a.cond(['tm_inc'])
a.edge('E', dE); a.edge(dE, cE, '0'); a.edge(cE, 'E', constraint='false'); a.edge(dE, 'A', '1', constraint='false')
a.render('asm_traffic')

# 3b. UART FSM (simulated microcontroller, interrupt mode)
a = ASM('ASM chart - UART FSM (simulated microcontroller, interrupt mode)   state q2 q1 q0')
a.state('INIT', 'INIT', '111 (reset)', ['Select=1, R/W\'=0, ADDR=10', 'SCCR <- 0x40  (TIE=0, RIE=1, SEL=000)'])
a.state('WAIT', 'WAIT', '000', ['Select = 0'])
a.state('LDMSG', 'LDMSG', '010', ['Select=1, R/W\'=0, ADDR=10', 'SCCR <- 0xC0  (TIE=1, RIE=1)',
                                   'prev <- tl_state, idx <- 0', 'busy <- 1, rq <- 0'])
a.state('RDSR', 'RDSR', '100', ['Select=1, R/W\'=1, ADDR=01', 'read SCSR'])
a.state('RDRX', 'RDRX', '110', ['Select=1, R/W\'=1, ADDR=00', 'read RDR (clears RDRF)', 'inv <- inv\', rq <- 1'])
a.state('WRTX', 'WRTX', '101', ['Select=1, R/W\'=0, ADDR=00', 'TDR <- char(prev, idx)', 'idx <- idx + 1'])
a.state('TIEOFF', 'TIEOFF', '011', ['Select=1, R/W\'=0, ADDR=10', 'SCCR <- 0x40  (TIE=0)', 'busy <- 0'])
a.edge('INIT', 'WAIT')
d1 = a.dec('IRQ'); d2 = a.dec('go = chg.busy\'\\nchg = (prev /= tl_state) + rq')
a.edge('WAIT', d1); a.edge(d1, d2, '0'); a.edge(d2, 'WAIT', '0', constraint='false'); a.edge(d2, 'LDMSG', '1')
a.edge(d1, 'RDSR', '1')
a.edge('LDMSG', 'WAIT', constraint='false')
d3 = a.dec('RDRF\\n(SCSR bit 6)'); d4 = a.dec('TDRE.busy\\n(SCSR bit 7)')
a.edge('RDSR', d3); a.edge(d3, 'RDRX', '1'); a.edge(d3, d4, '0')
a.edge(d4, 'WRTX', '1'); a.edge(d4, 'WAIT', '0', constraint='false')
a.edge('RDRX', 'WAIT', constraint='false')
d5 = a.dec('last\\n(idx = 5)')
a.edge('WRTX', d5); a.edge(d5, 'TIEOFF', '1'); a.edge(d5, 'WAIT', '0', constraint='false')
a.edge('TIEOFF', 'WAIT', constraint='false')
a.render('asm_uart_fsm')

# 3c. transmitter
a = ASM('ASM chart - UART transmitter control   (state q1 q0, GClock, qualified by en_bclk)')
a.state('IDLE', 'IDLE', '00', ['clrBct', 'TxD = TSR(0) = 1'])
a.state('SYNCH', 'SYNCH', '01', ['wait for a baud strobe'])
a.state('TDATA', 'TDATA', '11', ['TxD = TSR(0)'])
d1 = a.dec('TDRE'); c1 = a.cond(['loadTSR: TSR <- TDR & 1', 'setTDRE (TDR empty again)'])
a.edge('IDLE', d1); a.edge(d1, 'IDLE', '1', constraint='false'); a.edge(d1, c1, '0'); a.edge(c1, 'SYNCH')
d2 = a.dec('en_bclk'); c2 = a.cond(['start: TSR(0) <- 0', '(start bit)'])
a.edge('SYNCH', d2); a.edge(d2, 'SYNCH', '0', constraint='false'); a.edge(d2, c2, '1'); a.edge(c2, 'TDATA')
d3 = a.dec('en_bclk'); c3 = a.cond(['shift: TSR <- 1 & TSR(8:1)', 'incBct']); d4 = a.dec('bct = 8')
a.edge('TDATA', d3); a.edge(d3, 'TDATA', '0', constraint='false'); a.edge(d3, c3, '1'); a.edge(c3, d4)
a.edge(d4, 'TDATA', '0', constraint='false'); a.edge(d4, 'IDLE', '1', constraint='false')
a.render('asm_tx')

# 3d. receiver
a = ASM('ASM chart - UART receiver control   (state q1 q0, every box evaluated on an en_x8 strobe)')
a.state('IDLE', 'IDLE', '00', ['clr ct1, clr ct2'])
a.state('START', 'START_DETECTED', '01', [' '])
a.state('RECV', 'RECV_DATA', '11', ['inc ct1 (mod 8)'])
d1 = a.dec('RxD')
a.edge('IDLE', d1); a.edge(d1, 'IDLE', '1', constraint='false'); a.edge(d1, 'START', '0')
d2 = a.dec('RxD'); c2 = a.cond(['clr ct1', '(false start)']); d3 = a.dec('ct1 = 3')
c3 = a.cond(['clr ct1', '(middle of start bit)']); c4 = a.cond(['inc ct1'])
a.edge('START', d2); a.edge(d2, c2, '1'); a.edge(c2, 'IDLE', constraint='false'); a.edge(d2, d3, '0')
a.edge(d3, c4, '0'); a.edge(c4, 'START', constraint='false'); a.edge(d3, c3, '1'); a.edge(c3, 'RECV')
d4 = a.dec('ct1 = 7\\n(middle of a bit)'); d5 = a.dec('ct2 = 8\\n(stop bit)')
c5 = a.cond(['shift RSR: RSR <- RxD & RSR(7:1)', 'inc ct2'])
d6 = a.dec('RDRF'); c6 = a.cond(['setOE']); d7 = a.dec('RxD')
c7 = a.cond(['setFE']); c8 = a.cond(['loadRDR: RDR <- RSR', 'setRDRF'])
a.edge('RECV', d4); a.edge(d4, 'RECV', '0', constraint='false'); a.edge(d4, d5, '1')
a.edge(d5, c5, '0'); a.edge(c5, 'RECV', constraint='false'); a.edge(d5, d6, '1')
a.edge(d6, c6, '1'); a.edge(d6, d7, '0'); a.edge(d7, c7, '0'); a.edge(d7, c8, '1')
for c in (c6, c7, c8):
    a.edge(c, 'IDLE', constraint='false')
a.render('asm_rx')

# ------------------------------------------------------------------------------------------
# 4. Datapaths
# ------------------------------------------------------------------------------------------
render('dp_tx', r'''
  rankdir=LR;
  labelloc="t"; label=<<b>Datapath - UART transmitter</b>>;
  node [shape=box, style=filled, fillcolor="#eaf2ff"];
  din  [label="DATA_BUS din[7:0]", shape=plaintext, style=""];
  tdr  [label="TDR\nregN(8)\nen = wr_tdr", shape=box3d];
  mux  [label="8 x mux2_1\ns = loadTSR\na: TSR(i+1) (shift)\nb: TDR(i-1) (load)", shape=trapezium, orientation=270, fillcolor="#f0e6ff"];
  tsr  [label="{TSR(8)|TSR(7)|...|TSR(1)|TSR(0)}|dff_en_p x 9 (preset '1')\nen(8..1) = loadTSR + shift\nen(0) = loadTSR + start + shift\nd(0) = loadTSR + shift.TSR(1)", shape=record];
  one  [label="'1'\n(fill / stop bit)", shape=plaintext, style=""];
  txd  [label="TxD", shape=plaintext, style=""];
  bct  [label="bct\ncounter4\nclr = IDLE\ninc = shift", fillcolor="#e6f5e6"];
  b8   [label="bct8 = bct(3)", shape=ellipse, fillcolor="#fff6d5"];
  tdre [label="TDRE flip-flop (preset 1)\nTDRE+ = wr_tdr'.(loadTSR + TDRE)", fillcolor="#ffe8e0"];
  ctl  [label="TX control\n(control path)", shape=doubleoctagon, fillcolor="#ffffff"];
  din -> tdr -> mux -> tsr; one -> mux; tsr -> txd [label="TSR(0)"];
  tsr -> mux [label="TSR(i+1)", style=dashed];
  bct -> b8 -> ctl [label="bct8"];
  tdre -> ctl [label="TDRE"];
  ctl -> mux [label="loadTSR", color="#aa3333", fontcolor="#aa3333"];
  ctl -> tsr [label="start, shift", color="#aa3333", fontcolor="#aa3333"];
  ctl -> bct [label="clrBct, incBct", color="#aa3333", fontcolor="#aa3333"];
  ctl -> tdre [label="setTDRE", color="#aa3333", fontcolor="#aa3333"];
''')

render('dp_rx', r'''
  rankdir=LR;
  labelloc="t"; label=<<b>Datapath - UART receiver</b>>;
  node [shape=box, style=filled, fillcolor="#eaf2ff"];
  rxd  [label="RxD\n(asynchronous)", shape=plaintext, style=""];
  sync [label="2 x dff_en_p\nsynchroniser", fillcolor="#fff6d5"];
  rsr  [label="{RSR(7)|RSR(6)|...|RSR(0)}|regN(8), shift right\nen = en_x8.shift", shape=record];
  rdr  [label="RDR\nregN(8)\nen = loadRDR", shape=box3d];
  dout [label="to read mux\n(DATA_BUS)", shape=plaintext, style=""];
  ct1  [label="ct1\ncounterN(3), en = en_x8\nclr = IDLE + START.(r + c3)\ninc = 1", fillcolor="#e6f5e6"];
  ct2  [label="ct2\ncounter4, en = en_x8\nclr = IDLE, inc = shift", fillcolor="#e6f5e6"];
  cmp  [label="c3 = ct1(2)'.ct1(1).ct1(0)\nc7 = ct1(2).ct1(1).ct1(0)\nc8 = ct2(3)", shape=ellipse, fillcolor="#fff6d5"];
  flg  [label="flags (every GClock)\nRDRF+ = loadRDR + RDRF.rd_rdr'\nOE+ = setOE + OE.rd_scsr'\nFE+ = setFE + FE.rd_scsr'", fillcolor="#ffe8e0"];
  ctl  [label="RX control\n(control path)", shape=doubleoctagon, fillcolor="#ffffff"];
  rxd -> sync -> rsr [label="r -> RSR(7)"]; rsr -> rdr -> dout;
  sync -> ctl [label="r"];
  ct1 -> cmp; ct2 -> cmp; cmp -> ctl [label="c3, c7, c8"];
  flg -> ctl [label="RDRF"];
  ctl -> rsr [label="shift", color="#aa3333", fontcolor="#aa3333"];
  ctl -> rdr [label="loadRDR", color="#aa3333", fontcolor="#aa3333"];
  ctl -> ct1 [label="clr ct1", color="#aa3333", fontcolor="#aa3333"];
  ctl -> ct2 [label="clr/inc ct2", color="#aa3333", fontcolor="#aa3333"];
  ctl -> flg [label="setOE setFE setRDRF", color="#aa3333", fontcolor="#aa3333"];
''')

render('dp_baud', r'''
  rankdir=LR;
  labelloc="t"; label=<<b>Datapath - baud rate generator (single integer divisor per rate)</b>>;
  node [shape=box, style=filled, fillcolor="#eaf2ff"];
  sel  [label="SEL[2:0]\n(SCCR)", shape=plaintext, style=""];
  rom  [label="15 x mux8_1\nconstants DIV-1:\n162 324 650 1301\n2603 5207 10416 20832", shape=trapezium, orientation=270, fillcolor="#f0e6ff"];
  cnt  [label="counterN(15)\nen = 1, inc = 1\nclr = tc", fillcolor="#e6f5e6"];
  eq   [label="compeqN(15)\ntc = (cnt = DIV-1)", fillcolor="#fff6d5"];
  tff  [label="BClkx8 toggle FF\nd = BClkx8 xor tc"];
  ex8  [label="en_x8 = tc.BClkx8'", shape=ellipse, fillcolor="#ffe8e0"];
  c3   [label="counterN(3)\nen = en_x8, inc = 1", fillcolor="#e6f5e6"];
  eb   [label="en_bclk = en_x8.c3(2).c3(1).c3(0)\nBClk = c3(2)", shape=ellipse, fillcolor="#ffe8e0"];
  sel -> rom -> eq [label="DIV-1"]; cnt -> eq [label="cnt"]; eq -> cnt [label="tc (clear)"];
  eq -> tff [label="tc"]; tff -> ex8 [label="BClkx8"]; eq -> ex8;
  ex8 -> c3; c3 -> eb; ex8 -> eb;
  f [label=<f<sub>BClkx8</sub> = 100 MHz / (2 &times; DIV),   f<sub>BClk</sub> = f<sub>BClkx8</sub> / 8>, shape=note, fillcolor="#ffffff"];
''')

render('dp_uart_fsm', r'''
  rankdir=LR;
  labelloc="t"; label=<<b>Datapath - UART FSM (simulated microcontroller)</b>>;
  node [shape=box, style=filled, fillcolor="#eaf2ff"];
  st   [label="tl_state[1:0]\n(traffic light)", shape=plaintext, style=""];
  prev [label="prev\nregN(2)\nen = LDMSG", shape=box3d];
  chg  [label="chg = (prev1 xor s1) +\n(prev0 xor s0) + rq", shape=ellipse, fillcolor="#fff6d5"];
  idx  [label="idx\ncounterN(3)\nclr = LDMSG, inc = WRTX", fillcolor="#e6f5e6"];
  last [label="last = idx(2).idx(0)", shape=ellipse, fillcolor="#fff6d5"];
  rom  [label="char_rom\n8 x mux8_1 (idx)\nLM / LS letters (state)\ncase flip: bit5 xor (inv.letter)", fillcolor="#f0e6ff"];
  mux  [label="8 x mux2_1\ns = WRTX\na: SCCR word\nb: char", shape=trapezium, orientation=270, fillcolor="#f0e6ff"];
  sccr [label="SCCR word =\nLDMSG & 1 & 000 & SEL\n(0xC0 / 0x40)", shape=plaintext, style=""];
  dout [label="data_out[7:0]\n(to UART din)", shape=plaintext, style=""];
  busy [label="busy FF\nbusy+ = LDMSG + busy.TIEOFF'", fillcolor="#ffe8e0"];
  rq   [label="rq FF (preset 1)\nrq+ = RDRX + rq.LDMSG'", fillcolor="#ffe8e0"];
  inv  [label="inv T-FF\ninv+ = inv xor RDRX", fillcolor="#ffe8e0"];
  tq   [label="tq = data_in(7).busy\nrdrf = data_in(6)", shape=ellipse, fillcolor="#fff6d5"];
  din  [label="data_in[7:0]\n(UART dout)", shape=plaintext, style=""];
  ctl  [label="UART FSM control\n(control path)", shape=doubleoctagon, fillcolor="#ffffff"];
  st -> prev -> chg; st -> chg; rq -> chg;
  chg -> ctl [label="go = chg.busy'"]; busy -> ctl;
  prev -> rom [label="st"]; idx -> rom [label="idx"]; inv -> rom [label="invert"];
  idx -> last -> ctl [label="last"];
  rom -> mux [label="char[7:0]"]; sccr -> mux; mux -> dout;
  din -> tq -> ctl [label="rdrf, tq"]; busy -> tq;
  ctl -> prev [label="LDMSG", color="#aa3333", fontcolor="#aa3333"];
  ctl -> idx  [label="LDMSG, WRTX", color="#aa3333", fontcolor="#aa3333"];
  ctl -> busy [label="LDMSG, TIEOFF", color="#aa3333", fontcolor="#aa3333"];
  ctl -> rq   [label="RDRX, LDMSG", color="#aa3333", fontcolor="#aa3333"];
  ctl -> inv  [label="RDRX", color="#aa3333", fontcolor="#aa3333"];
  ctl -> mux  [label="WRTX", color="#aa3333", fontcolor="#aa3333"];
''')

render('dp_traffic', r'''
  rankdir=LR;
  labelloc="t"; label=<<b>Datapath - traffic light controller (Lab 3, modified)</b>>;
  node [shape=box, style=filled, fillcolor="#eaf2ff"];
  sscs [label="SSCS (BTNC)", shape=plaintext, style=""];
  deb  [label="debouncer\n2-FF sync + 4 samples\n@ en_100hz", fillcolor="#fff6d5"];
  msc  [label="Counter MS\ncounter4, en = en_1hz", fillcolor="#e6f5e6"];
  ssc  [label="Counter SS\ncounter4, en = en_1hz", fillcolor="#e6f5e6"];
  tmr  [label="Yellow timer\ncounter4, en = en_1hz", fillcolor="#e6f5e6"];
  m1   [label="mux2_4\ns = sel_ss", shape=trapezium, orientation=270, fillcolor="#f0e6ff"];
  cgr  [label="comp_ge4\nc = cnt >= SW1", fillcolor="#fff6d5"];
  cyl  [label="comp_ge4\nt = tm >= SW2", fillcolor="#fff6d5"];
  m2   [label="mux2_4\ns = tm_clr\n(green: counter,\nyellow: timer)", shape=trapezium, orientation=270, fillcolor="#f0e6ff"];
  sw1  [label="SW1[3:0]\ngreen time", shape=plaintext, style=""];
  sw2  [label="SW2[3:0]\nyellow time", shape=plaintext, style=""];
  fsm  [label="FSM controller\n(4 states, control path)", shape=doubleoctagon, fillcolor="#ffffff"];
  cnt  [label="count[3:0]\n-> seg_display", shape=plaintext, style=""];
  out  [label="MSTL, SSTL\nstate[1:0] -> UART FSM", shape=plaintext, style=""];
  sscs -> deb -> fsm [label="x"];
  msc -> m1; ssc -> m1; m1 -> cgr [label="cnt_sel"]; sw1 -> cgr; cgr -> fsm [label="c"];
  tmr -> cyl; sw2 -> cyl; cyl -> fsm [label="t"];
  m1 -> m2; tmr -> m2; m2 -> cnt;
  fsm -> out;
  fsm -> msc [label="ms_clr, ms_inc", color="#aa3333", fontcolor="#aa3333"];
  fsm -> ssc [label="ss_clr, ss_inc", color="#aa3333", fontcolor="#aa3333"];
  fsm -> tmr [label="tm_clr, tm_inc", color="#aa3333", fontcolor="#aa3333"];
  fsm -> m1  [label="sel_ss", color="#aa3333", fontcolor="#aa3333"];
''')

# ------------------------------------------------------------------------------------------
# 5. Control paths: next-state logic -> state register -> decoder / output logic
# ------------------------------------------------------------------------------------------
def control_path(name, title, inputs, ns_eqs, reg, dec_eqs, outs, extra=''):
    ins = '\\l'.join(inputs) + '\\l'
    ns = '\\l'.join(ns_eqs) + '\\l'
    de = '\\l'.join(dec_eqs) + '\\l'
    ou = '\\l'.join(outs) + '\\l'
    render(name, f'''
  rankdir=LR; labelloc="t"; label=<<b>{esc(title)}</b>>;
  node [shape=box, style=filled, fontname="Courier", fontsize=10];
  inp [label="{ins}", shape=plaintext, style="", fontname="Helvetica"];
  ns  [label="Next-state logic\\n(AND-OR, from K-maps)\\n\\n{ns}", fillcolor="#fff6d5"];
  reg [label="{reg}", fillcolor="#ffe8e0", shape=box3d, fontname="Helvetica"];
  dec [label="State decoder +\\noutput logic\\n\\n{de}", fillcolor="#eaf2ff"];
  out [label="{ou}", shape=plaintext, style="", fontname="Helvetica"];
  clk [label="GClock, reset", shape=plaintext, style="", fontname="Helvetica"];
  inp -> ns [label="status inputs", fontname="Helvetica"];
  ns -> reg [label="D", fontname="Helvetica"];
  reg -> dec [label="Q", fontname="Helvetica"];
  reg -> ns [label="present state", constraint=false, style=dashed, fontname="Helvetica"];
  dec -> out [label="control signals", fontname="Helvetica"];
  clk -> reg;
  {extra}
''')

control_path('cp_traffic', 'Control path - traffic light FSM (Gray code A=00 C=01 D=11 E=10)',
             ['x  (debounced car sensor)', 'c  (green counter expired)', 't  (yellow timer expired)'],
             ["Y1 = y1.t' + y0.t", "Y0 = y1'.y0 + y0.c' + y1'.c.x"],
             'State register\\n2 x dff_en\\nen = en_1hz\\nreset -> A (00)',
             ["MSTL = (y1, y1'.y0, y1'.y0')", "SSTL = (y1', y1.y0', y1.y0)", "sel_ss = y1",
              "ms_clr = A'   ms_inc = A.c'", "ss_clr = D'   ss_inc = D.c'",
              "tm_clr = (y1 xor y0)'", "tm_inc = (y1 xor y0).t'", "state = y1 y0"],
             ['MSTL[2:0], SSTL[2:0]', 'state[1:0] -> UART FSM', 'counter controls -> datapath'])

control_path('cp_tx', 'Control path - UART transmitter (IDLE=00 SYNCH=01 TDATA=11)',
             ['TDRE', 'en_bclk', 'bct8 = bct(3)', 'k = en_bclk.bct8'],
             ["D1 = q1'.q0.en_bclk + q1.q0.k'", "D0 = q1'.q0 + q0.k' + q1'.TDRE'"],
             'State register\\n2 x dff_en\\nen = 1\\nreset -> IDLE (00)',
             ["IDLE  = q1'.q0'", "SYNCH = q1'.q0", "TDATA = q1.q0", "loadTSR = setTDRE = IDLE.TDRE'",
              "start = SYNCH.en_bclk", "shift = incBct = TDATA.en_bclk", "clrBct = IDLE"],
             ['loadTSR, start, shift', 'setTDRE', 'clrBct, incBct'])

control_path('cp_rx', 'Control path - UART receiver (IDLE=00 START=01 RECV=11)',
             ['r  (synchronised RxD)', 'c3 (ct1 = 3)', 'c7 (ct1 = 7)', 'c8 (ct2 = 8)', 'm = c7.c8', 'RDRF', 'en_x8'],
             ["D1 = q1'.q0.r'.c3 + q1.q0.m'", "D0 = q1'.r' + q1.q0.m'"],
             'State register\\n2 x dff_en\\nen = en_x8\\nreset -> IDLE (00)',
             ["IDLE = q1'.q0'  START = q1'.q0  RECV = q1.q0", "clr ct1 = IDLE + START.(r + c3)",
              "clr ct2 = IDLE", "shift = inc ct2 = RECV.c7.c8'", "stop = RECV.c7.c8",
              "setOE = en_x8.stop.RDRF", "setFE = en_x8.stop.RDRF'.r'", "loadRDR = setRDRF = en_x8.stop.RDRF'.r"],
             ['clr/inc ct1, ct2', 'shift RSR, loadRDR', 'setRDRF, setOE, setFE'])

control_path('cp_uart_fsm', 'Control path - UART FSM (WAIT=000 RDSR=100 LDMSG=010 RDRX=110 WRTX=101 TIEOFF=011 INIT=111)',
             ['IRQ', "go = chg.busy'", 'rdrf = data_in(6)', 'tq = data_in(7).busy', 'last = (idx = 5)'],
             ["D2 = WAIT.IRQ + RDSR.(rdrf + tq)", "D1 = WAIT.IRQ'.go + RDSR.rdrf + WRTX.last",
              "D0 = RDSR.rdrf'.tq + WRTX.last"],
             'State register\\n3 x dff_en_p\\nen = 1\\nreset -> INIT (111)',
             ["3-to-8 decoder: WAIT RDSR LDMSG", "  RDRX WRTX TIEOFF (and3 gates)",
              "Select = q2 + q1", "R/W' = q2.q0'", "ADDR1 = q2'.q1 + q1.q0", "ADDR0 = RDSR",
              "LDMSG, RDRX, WRTX, TIEOFF -> datapath"],
             ['Select, R/W\', ADDR[1:0] -> UART', 'LDMSG, RDRX, WRTX, TIEOFF', '-> datapath registers'])
print('done')
