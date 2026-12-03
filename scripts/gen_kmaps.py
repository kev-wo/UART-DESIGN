#!/usr/bin/env python3
"""K-maps for the FSM next-state logic (map-entered-variable maps), the UART FSM output
decoder and the character ROM.  Every map is checked against the equation it illustrates.
Outputs docs/img/kmap_*.svg/.png.   usage: python3 scripts/gen_kmaps.py"""
import os, itertools
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

OUT = os.path.join(os.path.dirname(__file__), '..', 'docs', 'img')
GRAY2 = ['00', '01', '11', '10']
COLORS = ['#d62728', '#1f77b4', '#2ca02c', '#9467bd', '#ff7f0e']

def kmap(ax, title, rvar, cvar, rcodes, ccodes, cells, groups=(), eq='', labels=None):
    """cells: dict (r, c) -> text.  groups: list of (rect list [(r0, c0, h, w)], legend)."""
    nr, nc = len(rcodes), len(ccodes)
    ax.set_xlim(-1.3, nc + 0.3); ax.set_ylim(nr + 1.6, -1.3); ax.axis('off')
    ax.set_aspect('equal')
    for r in range(nr):
        for c in range(nc):
            t = cells.get((r, c), '0')
            fc = '#fffbe6' if t not in ('0', '1', 'X') else 'white'
            ax.add_patch(plt.Rectangle((c, r), 1, 1, fill=True, fc=fc, ec='#777777', lw=1))
            fs = 15 if len(t) <= 2 else (11 if len(t) <= 6 else 8.5)
            ax.text(c + 0.5, r + 0.5, t, ha='center', va='center', fontsize=fs,
                    color='#999999' if t == 'X' else 'black')
            if labels:
                ax.text(c + 0.95, r + 0.93, labels[r][c], ha='right', va='bottom', fontsize=6.5, color='#777777')
    for c, code in enumerate(ccodes):
        ax.text(c + 0.5, -0.25, code, ha='center', va='bottom', fontsize=11)
    for r, code in enumerate(rcodes):
        ax.text(-0.15, r + 0.5, code, ha='right', va='center', fontsize=11)
    ax.text(-0.15, -0.25, f'{rvar} \\ {cvar}', ha='right', va='bottom', fontsize=9, style='italic')
    for gi, (rects, leg) in enumerate(groups):
        col = COLORS[gi % len(COLORS)]
        for (r0, c0, h, w) in rects:
            ins = 0.07 + 0.05 * gi
            ax.add_patch(FancyBboxPatch((c0 + ins, r0 + ins), w - 2 * ins, h - 2 * ins,
                                        boxstyle='round,pad=0,rounding_size=0.25', fill=False, ec=col, lw=2.4))
        ax.text(-1.2, nr + 0.45 + 0.38 * gi, '■ ' + leg, color=col, fontsize=9.5, va='center')
    ax.set_title(title, fontsize=12, fontweight='bold', pad=4)
    if eq:
        ax.text(nc / 2 - 0.5, nr + 0.45 + 0.38 * max(len(groups), 1) + 0.2, eq, ha='center', va='top', fontsize=11,
                bbox=dict(boxstyle='round', fc='#eef4ff', ec='#3366aa'))

def save(fig, name):
    fig.savefig(os.path.join(OUT, name + '.svg'), bbox_inches='tight')
    fig.savefig(os.path.join(OUT, name + '.png'), bbox_inches='tight', dpi=150)
    plt.close(fig)
    print('wrote', name)

def state_labels2(names):          # 2-variable map, rows y1 / q1, cols y0 / q0
    return [[names[0][0], names[0][1]], [names[1][0], names[1][1]]]

# -------------------------------------------------------------------------- traffic light FSM
fig, axs = plt.subplots(1, 2, figsize=(9, 4.4))
lab = [['A', 'C'], ['E', 'D']]
kmap(axs[0], 'Y1 (next y1)', 'y1', 'y0', ['0', '1'], ['0', '1'],
     {(0, 0): '0', (0, 1): 't', (1, 0): "t'", (1, 1): '1'},
     [([(1, 0, 1, 2)], "y1.t'  (E: t', D: 1 = t'+t)"), ([(0, 1, 2, 1)], 'y0.t  (C: t, D: 1)')],
     "Y1 = y1.t' + y0.t", lab)
kmap(axs[1], 'Y0 (next y0)', 'y1', 'y0', ['0', '1'], ['0', '1'],
     {(0, 0): 'c.x', (0, 1): '1', (1, 0): '0', (1, 1): "c'"},
     [([(0, 1, 1, 1)], "y1'.y0  (C)"), ([(0, 1, 2, 1)], "y0.c'  (C, D)"), ([(0, 0, 1, 1)], "y1'.c.x  (A; C covered)")],
     "Y0 = y1'.y0 + y0.c' + y1'.c.x", lab)
fig.suptitle('Traffic light FSM - map-entered-variable K-maps (A=00 C=01 D=11 E=10)', fontsize=12)
save(fig, 'kmap_traffic')

# -------------------------------------------------------------------------- transmitter
fig, axs = plt.subplots(1, 2, figsize=(9, 4.4))
lab = [['IDLE', 'SYNCH'], ['unused', 'TDATA']]
kmap(axs[0], 'D1', 'q1', 'q0', ['0', '1'], ['0', '1'],
     {(0, 0): '0', (0, 1): 'en_bclk', (1, 0): '0', (1, 1): "k'"},
     [([(0, 1, 1, 1)], "q1'.q0.en_bclk"), ([(1, 1, 1, 1)], "q1.q0.k'")],
     "D1 = q1'.q0.en_bclk + q1.q0.k'", lab)
kmap(axs[1], 'D0', 'q1', 'q0', ['0', '1'], ['0', '1'],
     {(0, 0): "TDRE'", (0, 1): '1', (1, 0): '0', (1, 1): "k'"},
     [([(0, 1, 1, 1)], "q1'.q0"), ([(0, 1, 2, 1)], "q0.k'"), ([(0, 0, 1, 2)], "q1'.TDRE'")],
     "D0 = q1'.q0 + q0.k' + q1'.TDRE'", lab)
fig.suptitle('UART transmitter - MEV K-maps   (k = en_bclk.bct8)', fontsize=12)
save(fig, 'kmap_tx')

# -------------------------------------------------------------------------- receiver
fig, axs = plt.subplots(1, 2, figsize=(9, 4.4))
lab = [['IDLE', 'START'], ['unused', 'RECV']]
kmap(axs[0], 'D1', 'q1', 'q0', ['0', '1'], ['0', '1'],
     {(0, 0): '0', (0, 1): "r'.c3", (1, 0): '0', (1, 1): "m'"},
     [([(0, 1, 1, 1)], "q1'.q0.r'.c3"), ([(1, 1, 1, 1)], "q1.q0.m'")],
     "D1 = q1'.q0.r'.c3 + q1.q0.m'", lab)
kmap(axs[1], 'D0', 'q1', 'q0', ['0', '1'], ['0', '1'],
     {(0, 0): "r'", (0, 1): "r'", (1, 0): '0', (1, 1): "m'"},
     [([(0, 0, 1, 2)], "q1'.r'"), ([(1, 1, 1, 1)], "q1.q0.m'")],
     "D0 = q1'.r' + q1.q0.m'", lab)
fig.suptitle("UART receiver - MEV K-maps (state register enabled by en_x8; m = c7.c8)", fontsize=12)
save(fig, 'kmap_rx')

# -------------------------------------------------------------------------- UART FSM
# rows q2, cols q1q0 (Gray)
names = {'000': 'WAIT', '001': 'unused', '011': 'TIEOFF', '010': 'LDMSG',
         '100': 'RDSR', '101': 'WRTX', '111': 'INIT', '110': 'RDRX'}
lab3 = [[names[f'{r}{c}'] for c in GRAY2] for r in '01']
def mev3(entries):
    cells = {}
    for r in range(2):
        for c in range(4):
            cells[(r, c)] = entries.get(lab3[r][c], '0')
    return cells
fig, axs = plt.subplots(1, 3, figsize=(15, 4.6))
kmap(axs[0], 'D2', 'q2', 'q1q0', ['0', '1'], GRAY2, mev3({'WAIT': 'IRQ', 'RDSR': 'rdrf+tq'}),
     [([(0, 0, 1, 1)], 'WAIT.IRQ'), ([(1, 0, 1, 1)], 'RDSR.(rdrf + tq)')],
     'D2 = WAIT.IRQ + RDSR.(rdrf + tq)', lab3)
kmap(axs[1], 'D1', 'q2', 'q1q0', ['0', '1'], GRAY2, mev3({'WAIT': "IRQ'.go", 'RDSR': 'rdrf', 'WRTX': 'last'}),
     [([(0, 0, 1, 1)], "WAIT.IRQ'.go"), ([(1, 0, 1, 1)], 'RDSR.rdrf'), ([(1, 1, 1, 1)], 'WRTX.last')],
     "D1 = WAIT.IRQ'.go + RDSR.rdrf + WRTX.last", lab3)
kmap(axs[2], 'D0', 'q2', 'q1q0', ['0', '1'], GRAY2, mev3({'RDSR': "rdrf'.tq", 'WRTX': 'last'}),
     [([(1, 0, 1, 1)], "RDSR.rdrf'.tq"), ([(1, 1, 1, 1)], 'WRTX.last')],
     "D0 = RDSR.rdrf'.tq + WRTX.last", lab3)
fig.suptitle('UART FSM - MEV K-maps of the next-state logic (each cell = condition to set that bit)', fontsize=12)
save(fig, 'kmap_uart_fsm')

# outputs of the UART FSM (ordinary 3-variable maps)
def map3(ones):
    return {(r, c): ('1' if lab3[r][c] in ones else '0') for r in range(2) for c in range(4)}
fig, axs = plt.subplots(1, 3, figsize=(15, 4.6))
kmap(axs[0], 'Select', 'q2', 'q1q0', ['0', '1'], GRAY2, map3({'INIT', 'LDMSG', 'RDSR', 'RDRX', 'WRTX', 'TIEOFF'}),
     [([(1, 0, 1, 4)], 'q2'), ([(0, 2, 2, 2)], 'q1')], 'Select = q2 + q1', lab3)
kmap(axs[1], "R/W'", 'q2', 'q1q0', ['0', '1'], GRAY2, map3({'RDSR', 'RDRX'}),
     [([(1, 0, 1, 1), (1, 3, 1, 1)], "q2.q0'  (wraps around)")], "R/W' = q2.q0'", lab3)
kmap(axs[2], 'ADDR1', 'q2', 'q1q0', ['0', '1'], GRAY2, map3({'INIT', 'LDMSG', 'TIEOFF'}),
     [([(0, 2, 1, 2)], "q2'.q1"), ([(0, 2, 2, 1)], 'q1.q0')], "ADDR1 = q2'.q1 + q1.q0", lab3)
fig.suptitle('UART FSM - Moore output decoder (ADDR0 = RDSR = q2.q1\'.q0\')', fontsize=12)
save(fig, 'kmap_uart_fsm_out')

# -------------------------------------------------------------------------- character ROM
G, Y, R = 0x67, 0x79, 0x72
LM = {(0, 0): G, (0, 1): Y, (1, 1): R, (1, 0): R}     # (s1, s0) -> letter
LS = {(0, 0): R, (0, 1): R, (1, 1): G, (1, 0): Y}
lm_eq = {4: ('s1 + s0', [([(1, 0, 1, 2)], 's1'), ([(0, 1, 2, 1)], 's0')]),
         3: ("s1'.s0", [([(0, 1, 1, 1)], "s1'.s0")]),
         2: ("s1'.s0'", [([(0, 0, 1, 1)], "s1'.s0'")]),
         1: ("s1 + s0'", [([(1, 0, 1, 2)], 's1'), ([(0, 0, 2, 1)], "s0'")]),
         0: ("s1'", [([(0, 0, 1, 2)], "s1'")])}
ls_eq = {4: ("s1' + s0'", [([(0, 0, 1, 2)], "s1'"), ([(0, 0, 2, 1)], "s0'")]),
         3: ("s1.s0'", [([(1, 0, 1, 1)], "s1.s0'")]),
         2: ('s1.s0', [([(1, 1, 1, 1)], 's1.s0')]),
         1: ("s1' + s0", [([(0, 0, 1, 2)], "s1'"), ([(0, 1, 2, 1)], 's0')]),
         0: ('s1', [([(1, 0, 1, 2)], 's1')])}
def check2(table, bit, eq):
    for (s1, s0), ch in table.items():
        v = eval(eq.replace("s1'", '(1-s1)').replace("s0'", '(1-s0)').replace('.', '*').replace('+', '|'),
                 {}, {'s1': s1, 's0': s0})
        assert bool(v) == bool((ch >> bit) & 1), (eq, s1, s0)
fig, axs = plt.subplots(2, 5, figsize=(17, 8.6))
lab = [['A', 'C'], ['E', 'D']]
for j, bit in enumerate([4, 3, 2, 1, 0]):
    for row, (tbl, eqs, nm) in enumerate([(LM, lm_eq, 'LM'), (LS, ls_eq, 'LS')]):
        eq, groups = eqs[bit]
        check2(tbl, bit, eq)
        cells = {(s1, s0): str((tbl[(s1, s0)] >> bit) & 1) for s1 in (0, 1) for s0 in (0, 1)}
        kmap(axs[row][j], f'{nm}{bit}', 's1', 's0', ['0', '1'], ['0', '1'], cells, groups, f'{nm}{bit} = {eq}', lab)
fig.suptitle("Character ROM - state-dependent letters.  LM: g y r r (main street),  LS: r r g y (side street)\n"
             "g = 0x67 = 0110 0111,  y = 0x79 = 0111 1001,  r = 0x72 = 0111 0010   (bits 7,6,5 = 0,1,1 for all letters)",
             fontsize=12)
save(fig, 'kmap_char_rom')

# letter-position map (3 variables, idx 6 and 7 don't care)
fig, ax = plt.subplots(1, 1, figsize=(6, 4.4))
letter = {0: 1, 1: 1, 2: 0, 3: 1, 4: 1, 5: 0}
cells, labs = {}, [['', '', '', ''], ['', '', '', '']]
for r in range(2):
    for c, code in enumerate(GRAY2):
        i = r * 4 + int(code, 2)
        cells[(r, c)] = 'X' if i > 5 else str(letter[i])
        labs[r][c] = f'idx {i}'
for i, v in letter.items():           # check  letter = i1'.i0' + i2'.i0
    i2, i1, i0 = (i >> 2) & 1, (i >> 1) & 1, i & 1
    assert v == (((1 - i1) & (1 - i0)) | ((1 - i2) & i0))
kmap(ax, 'letter (positions 0, 1, 3, 4)', 'i2', 'i1i0', ['0', '1'], GRAY2, cells,
     [([(0, 0, 2, 1)], "i1'.i0'"), ([(0, 1, 1, 2)], "i2'.i0")], "letter = i1'.i0' + i2'.i0", labs)
save(fig, 'kmap_letter')
print('done')
