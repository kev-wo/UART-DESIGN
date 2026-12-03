#!/usr/bin/env python3
"""K-maps for bin2bcd4 and seg7_dec (as implemented in src/).  Writes docs/img/display_kmap_*.{svg,png}.
Inputs b3 b2 b1 b0; rows = b3b2, cols = b1b0, both in Gray order.  Every equation is first
verified against the truth table, so the drawn groups are exactly the implemented product terms."""
import pathlib
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle

OUT = pathlib.Path(__file__).resolve().parents[2] / "docs/img"
GRAY = [0, 1, 3, 2]
COLORS = ["#d62728", "#1f77b4", "#2ca02c", "#ff7f0e", "#9467bd", "#8c564b"]

# product term: dict var-index -> required value (3=b3 ... 0=b0)
def T(s):  # "b3 b2' b0" style
    t = {}
    for lit in s.split():
        t[int(lit[1])] = 0 if lit.endswith("'") else 1
    return t

def covers(t, n):
    return all(((n >> v) & 1) == val for v, val in t.items())

def name(t):
    return ".".join(f"b{v}" + ("'" if val == 0 else "") for v, val in sorted(t.items(), reverse=True))

SEG = {"a": (lambda n: 1 if n in (1, 4) else 0, ["b2 b0' b1'", "b0 b1' b2' b3'"]),
       "b": (lambda n: 1 if n in (5, 6) else 0, ["b0 b2 b1'", "b1 b2 b0'"]),
       "c": (lambda n: 1 if n == 2 else 0, ["b1 b0' b2'"]),
       "d": (lambda n: 1 if n in (1, 4, 7) else 0, ["b0 b1 b2", "b2 b0' b1'", "b0 b1' b2' b3'"]),
       "e": (lambda n: 1 if n in (1, 3, 4, 5, 7, 9) else 0, ["b0", "b2 b1'"]),
       "f": (lambda n: 1 if n in (1, 2, 3, 7) else 0, ["b0 b1", "b1 b2'", "b0 b2' b3'"]),
       "g": (lambda n: 1 if n in (0, 1, 7) else 0, ["b0 b1 b2", "b1' b2' b3'"])}
# y = 1 means segment OFF (active low outputs).  Inputs 10..15 are don't-care.

B2B = {"tens": (lambda n: int(n >= 10), ["b3 b2", "b3 b1"]),
       "ones1": (lambda n: ((n % 10) >> 1) & 1, ["b3' b1", "b3 b2 b1'"]),
       "ones2": (lambda n: ((n % 10) >> 2) & 1, ["b2 b3'", "b2 b1"]),
       "ones3": (lambda n: ((n % 10) >> 3) & 1, ["b3 b2' b1'"])}

def check(fn, terms, dc):
    ts = [T(s) for s in terms]
    for n in range(16):
        f = any(covers(t, n) for t in ts)
        if n in dc:
            continue
        assert f == bool(fn(n)), (terms, n)
    return ts

def runs(pos):
    """split sorted cyclic positions into linear runs"""
    pos = sorted(pos); r = [[pos[0]]]
    for p in pos[1:]:
        (r[-1].append(p) if p == r[-1][-1] + 1 else r.append([p]))
    return r

def draw_map(ax, title, fn, terms, dc):
    ts = check(fn, terms, dc)
    ax.set_xlim(-1.3, 4.1); ax.set_ylim(-2.6, 4.9); ax.set_aspect("equal"); ax.axis("off")
    ax.text(1.9, 4.55, title, ha="center", fontsize=12, fontweight="bold")
    ax.text(-0.95, 3.85, "b3b2 \\ b1b0", fontsize=8, ha="left")
    for c, g in enumerate(GRAY):
        ax.text(c + .5, 3.2 + .35, f"{g>>1}{g&1}", ha="center", fontsize=10)
    for r, g in enumerate(GRAY):
        ax.text(-.2, 2.5 - r, f"{g>>1}{g&1}", ha="right", va="center", fontsize=10)
        for c, h in enumerate(GRAY):
            n = g * 4 + h
            ax.add_patch(Rectangle((c, 3 - r - 1), 1, 1, fill=False, ec="#888", lw=.8))
            v = "X" if n in dc else str(fn(n))
            ax.text(c + .5, 2.5 - r, v, ha="center", va="center", fontsize=13,
                    color="#999" if v == "X" else "k")
            ax.text(c + .93, 3 - r - .93, str(n), ha="right", va="bottom", fontsize=6, color="#aaa")
    for i, t in enumerate(ts):
        cells = [(r, c) for r, g in enumerate(GRAY) for c, h in enumerate(GRAY) if covers(t, g * 4 + h)]
        rr = runs({r for r, _ in cells}); cc = runs({c for _, c in cells})
        col = COLORS[i % len(COLORS)]; m = .07 + .06 * i
        for ra in rr:
            for ca in cc:
                ax.add_patch(Rectangle((ca[0] + m, 3 - ra[-1] - 1 + m), len(ca) - 2 * m, len(ra) - 2 * m,
                                       fill=False, ec=col, lw=2.2, joinstyle="round"))
        ax.text(-1.2, -1.0 - 0.38 * i, "■", color=col, fontsize=11, va="center")
        ax.text(-0.9, -1.0 - 0.38 * i, name(t), fontsize=9, va="center")
    lhs = title.split()[0]
    ax.text(-1.2, -0.35 - .38 * len(ts) - .15, "", fontsize=9)

def sheet(items, dc, fname, ncols, suptitle):
    nrows = -(-len(items) // ncols)
    fig, axs = plt.subplots(nrows, ncols, figsize=(4.3 * ncols, 4.6 * nrows))
    axs = axs.ravel() if hasattr(axs, "ravel") else [axs]
    for ax in axs: ax.axis("off")
    for ax, (t, (fn, terms)) in zip(axs, items):
        draw_map(ax, t, fn, terms, dc)
    fig.suptitle(suptitle, fontsize=14)
    fig.tight_layout()
    for ext in ("svg", "png"):
        fig.savefig(OUT / f"{fname}.{ext}", dpi=170)
    plt.close(fig)

sheet([(f"tens = b3.b2 + b3.b1" if k == "tens" else
        {"ones1": "ones1 = b3'.b1 + b3.b2.b1'", "ones2": "ones2 = b2.b3' + b2.b1",
         "ones3": "ones3 = b3.b2'.b1'"}[k], v) for k, v in B2B.items()],
      set(), "display_kmap_bin2bcd4", 2, "bin2bcd4 K-maps (ones0 = b0 is plain wiring)")
sheet([(f"y_{k}  (seg {k.upper()}, 1 = off)", v)
       for k, v in SEG.items()],
      set(range(10, 16)), "display_kmap_seg7", 4,
      "seg7_dec K-maps (active-low outputs, X = inputs 10..15 don't care)")
print("kmaps ok")
