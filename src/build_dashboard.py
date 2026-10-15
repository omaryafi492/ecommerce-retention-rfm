"""Build the offline interactive dashboard (dashboard/olist_retention_dashboard.html).

The dashboard mirrors the three pages of the Power BI report and reads only the
CSV outputs in data/processed/ (run src/run_analysis.py first). plotly.js is
embedded in the file, so it opens in any browser without a network connection.

Design: a light analytics app with a teal identity. Teal is the single data colour;
orange marks late deliveries and the revenue side of a comparison. Both colours were
checked for colour-vision-deficiency separation and contrast on white.

Usage (from the project folder):
    python src/build_dashboard.py
"""

from __future__ import annotations

import html
import json
import sys
from pathlib import Path

import pandas as pd
import plotly.graph_objects as go
from plotly.offline import get_plotlyjs

sys.path.insert(0, str(Path(__file__).resolve().parent))

from db import PROCESSED_DIR, PROJECT_DIR  # noqa: E402

OUTPUT_PATH = PROJECT_DIR / "dashboard" / "olist_retention_dashboard.html"
SEGMENT_ORDER = [
    "Loyal Repeat Buyers", "At-Risk Repeat Buyers", "Recent High Spenders",
    "Recent Low Spenders", "Lapsed High Spenders", "Lapsed Low Spenders",
]
PAYMENT_NAMES = {"credit_card": "Credit card", "boleto": "Boleto", "voucher": "Voucher",
                 "debit_card": "Debit card", "not_defined": "Not defined"}

# ---------------------------------------------------------------------------
# Styling
# ---------------------------------------------------------------------------
TEAL = "#0f8b75"
ORANGE = "#eb6834"
QUIET = "#c9d2cf"
INK = "#0f1a17"
INK_2 = "#4f5b58"
MUTED = "#87918e"
GRID = "#e9eeec"
AXIS = "#cfd8d5"
TEAL_SCALE = [
    [0.0, "#f1f8f6"], [0.12, "#d3ede6"], [0.28, "#a6dccd"], [0.45, "#74c5b0"],
    [0.62, "#45a991"], [0.78, "#218c75"], [0.9, "#0f6f5c"], [1.0, "#085345"],
]
FONT = '-apple-system, BlinkMacSystemFont, "Segoe UI", system-ui, sans-serif'
PLOT_CONFIG = {"displayModeBar": False, "responsive": True}

CSS = """
:root { --canvas:#f3f6f5; --surface:#ffffff; --ink:#0f1a17; --ink2:#4f5b58; --muted:#87918e;
        --hair:#e3e9e7; --teal:#0f8b75; --teal-track:#dcefe9; --orange:#eb6834; --quiet:#c9d2cf;
        --sans:-apple-system, BlinkMacSystemFont, "Segoe UI", system-ui, sans-serif; }
* { box-sizing:border-box; }
i, em { font-style:normal; }
html, body { margin:0; background:var(--canvas); color:var(--ink); font-family:var(--sans);
             -webkit-font-smoothing:antialiased; }
.bar { position:sticky; top:0; z-index:10; background:rgba(255,255,255,0.92); backdrop-filter:saturate(1.4) blur(8px);
       border-bottom:1px solid var(--hair); }
.bar-inner { max-width:1320px; margin:0 auto; padding:14px 32px; display:flex; align-items:center;
             justify-content:space-between; gap:24px; }
.brand { display:flex; align-items:baseline; gap:12px; }
.brand b { font-size:16px; font-weight:650; letter-spacing:-0.01em; }
.brand span { font-size:13px; color:var(--ink2); }
.switch { display:flex; background:#eef2f1; border-radius:10px; padding:3px; }
.switch button { border:0; background:none; font:500 14px var(--sans); color:var(--ink2); padding:7px 16px;
                 border-radius:8px; cursor:pointer; }
.switch button:hover { color:var(--ink); }
.switch button.active { background:var(--surface); color:var(--ink); font-weight:600;
                        box-shadow:0 1px 2px rgba(15,26,23,0.08); }
main { max-width:1320px; margin:0 auto; padding:36px 32px 56px; }
.page { display:none; }
.page.active { display:block; }
.head h1 { font-size:30px; font-weight:650; letter-spacing:-0.025em; margin:0; }
.head p { font-size:16px; color:var(--ink2); margin:8px 0 0; max-width:820px; line-height:1.5; }
.stats { display:grid; grid-template-columns:repeat(var(--n), minmax(0,1fr)); gap:28px; margin:30px 0 30px; }
.stat .l { font-size:13px; color:var(--ink2); white-space:nowrap; }
.stat .v { font-size:30px; font-weight:650; letter-spacing:-0.025em; margin-top:6px; line-height:1.1; }
.stat .v small { font-size:15px; font-weight:500; color:var(--ink2); letter-spacing:0; margin-left:3px; }
.stat svg { display:block; margin-top:10px; }
.stat .n { font-size:12px; color:var(--muted); margin-top:8px; }
.grid { display:grid; grid-template-columns:repeat(12, minmax(0,1fr)); gap:20px; }
.panel { background:var(--surface); border-radius:16px; padding:22px 24px 14px; min-width:0; }
.s4 { grid-column:span 4; } .s5 { grid-column:span 5; } .s6 { grid-column:span 6; }
.s7 { grid-column:span 7; } .s8 { grid-column:span 8; } .s12 { grid-column:span 12; }
.panel h2 { font-size:16px; font-weight:600; letter-spacing:-0.01em; margin:0; }
.panel .d { font-size:13.5px; color:var(--ink2); margin:5px 0 8px; line-height:1.5; }
.big { font-size:54px; font-weight:650; letter-spacing:-0.04em; margin:18px 0 4px; line-height:1; }
.meters { margin-top:18px; }
.meter-row { display:grid; grid-template-columns:minmax(0,1fr) auto; row-gap:7px; column-gap:12px; margin:0 0 16px; }
.meter-row .name { font-size:14px; color:var(--ink); }
.meter-row .val { font-size:14px; font-weight:600; font-variant-numeric:tabular-nums; text-align:right; }
.meter-row .track { grid-column:1 / -1; height:8px; border-radius:4px; background:var(--teal-track); overflow:hidden; }
.meter-row .track i { display:block; height:100%; border-radius:4px; background:var(--teal); }
.meter-row .track.quiet i { background:var(--quiet); }
.cmp { width:100%; border-collapse:collapse; margin-top:10px; font-size:14px; }
.cmp th { font-weight:500; color:var(--ink2); text-align:right; padding:0 0 10px; font-size:13px; }
.cmp th:first-child { text-align:left; }
.cmp td { padding:13px 0; border-top:1px solid var(--hair); vertical-align:middle; }
.cmp td.num { text-align:right; font-variant-numeric:tabular-nums; font-weight:600; width:88px; }
.key { display:inline-flex; align-items:center; gap:6px; }
.key i { width:9px; height:9px; border-radius:50%; display:inline-block; }
.pair { display:flex; flex-direction:column; gap:4px; margin-top:7px; }
.pair span { display:block; height:5px; border-radius:3px; }
table.data { width:100%; border-collapse:collapse; font-size:13.5px; margin-top:10px; }
table.data th { text-align:right; font-weight:500; color:var(--ink2); padding:10px 12px; font-size:13px;
                border-bottom:1px solid var(--hair); white-space:nowrap; }
table.data td { text-align:right; padding:12px; border-bottom:1px solid var(--hair);
                font-variant-numeric:tabular-nums; white-space:nowrap; }
table.data th:nth-child(-n+2), table.data td:nth-child(-n+2) { text-align:left; }
table.data td:first-child { font-weight:600; }
table.data td:nth-child(2) { color:var(--ink2); }
table.data tr:last-child td { border-bottom:0; }
.inline { display:inline-block; vertical-align:middle; height:6px; border-radius:3px; margin-right:10px; }
.picker { display:flex; align-items:center; gap:10px; margin:14px 0 6px; font-size:14px; color:var(--ink2); }
.picker select { font:600 14px var(--sans); color:var(--ink); padding:8px 30px 8px 12px; border:1px solid var(--hair);
                 border-radius:9px; background:#f7faf9; appearance:none; cursor:pointer;
                 background-image:linear-gradient(45deg, transparent 50%, #4f5b58 50%), linear-gradient(135deg, #4f5b58 50%, transparent 50%);
                 background-position:calc(100% - 15px) 52%, calc(100% - 10px) 52%; background-size:5px 5px; background-repeat:no-repeat; }
dl.detail { margin:8px 0 6px; }
dl.detail div { display:flex; justify-content:space-between; gap:16px; padding:11px 0; border-top:1px solid var(--hair); }
dl.detail dt { color:var(--ink2); font-size:14px; }
dl.detail dd { margin:0; font-weight:600; font-size:14px; font-variant-numeric:tabular-nums; }
.table-wrap { overflow-x:auto; }
@media (max-width: 1000px) {
  .grid { grid-template-columns:1fr; }
  .s4, .s5, .s6, .s7, .s8, .s12 { grid-column:1 / -1; }
  .stats { grid-template-columns:repeat(2, minmax(0,1fr)); }
  .bar-inner { flex-direction:column; align-items:flex-start; padding:12px 18px; }
  main { padding:26px 18px 44px; }
}
"""


def style(fig: go.Figure, height: int = 320, xtitle: str | None = None, ytitle: str | None = None, **layout) -> go.Figure:
    """Apply the dashboard's chart styling. Titles live in the panel, not the chart."""
    params = {
        "font": {"family": FONT, "size": 12, "color": INK_2},
        "paper_bgcolor": "#ffffff",
        "plot_bgcolor": "#ffffff",
        "height": height,
        "margin": {"l": 56, "r": 16, "t": 12, "b": 44},
        "hoverlabel": {"bgcolor": "#ffffff", "bordercolor": AXIS, "font": {"family": FONT, "size": 13, "color": INK}},
        "showlegend": False,
        "bargap": 0.45,
    }
    params.update(layout)
    fig.update_layout(**params)
    axis = {"zeroline": False, "ticks": "", "tickfont": {"color": INK_2, "size": 12},
            "title_font": {"color": MUTED, "size": 12}, "automargin": True}
    fig.update_xaxes(showgrid=False, linecolor=AXIS, title_text=xtitle, tickangle=0, **axis)
    fig.update_yaxes(gridcolor=GRID, showline=False, title_text=ytitle, **axis)
    return fig


def bars_h(names, values, labels, colors, hover, customdata=None, height=None):
    """Ranked horizontal bars with slim marks, rounded data ends and labels at the tips."""
    n = len(names)
    height = height or max(220, 34 * n + 60)
    slot = (height - 56) / n
    fig = go.Figure(go.Bar(
        x=values, y=names, orientation="h", marker={"color": colors, "cornerradius": 4},
        text=labels, textposition="outside", cliponaxis=False, textfont={"color": INK, "size": 12},
        customdata=customdata, hovertemplate=hover,
    ))
    style(fig, height, bargap=max(0.15, 1 - 18 / slot), margin={"l": 8, "r": 70, "t": 8, "b": 36})
    fig.update_yaxes(autorange="reversed", showgrid=False, linecolor="rgba(0,0,0,0)", tickfont={"color": INK, "size": 12.5})
    fig.update_xaxes(showgrid=True, gridcolor=GRID, showticklabels=False, linecolor="rgba(0,0,0,0)")
    return fig


def wrap(label: str, width: int = 11) -> str:
    """Break a category label onto two lines so axis text never needs rotating."""
    words, lines, line = str(label).split(), [], ""
    for w in words:
        if line and len(line) + 1 + len(w) > width:
            lines.append(line)
            line = w
        else:
            line = f"{line} {w}".strip()
    lines.append(line)
    return "<br>".join(lines)


def sparkline(values, width=140, height=34) -> str:
    v = [float(x) for x in values]
    lo, hi = min(v), max(v)
    span = (hi - lo) or 1.0
    pts = [(2 + i * (width - 6) / (len(v) - 1), height - 3 - (y - lo) / span * (height - 8)) for i, y in enumerate(v)]
    path = " ".join(f"{x:.1f},{y:.1f}" for x, y in pts)
    x_end, y_end = pts[-1]
    return (f'<svg width="{width}" height="{height}" viewBox="0 0 {width} {height}" role="img" aria-label="Monthly trend">'
            f'<polyline points="{path}" fill="none" stroke="{TEAL}" stroke-width="1.6" stroke-linejoin="round" stroke-linecap="round"/>'
            f'<circle cx="{x_end:.1f}" cy="{y_end:.1f}" r="3.5" fill="{TEAL}" stroke="#ffffff" stroke-width="2"/></svg>')


# ---------------------------------------------------------------------------
# Data helpers
# ---------------------------------------------------------------------------
def load(name: str) -> pd.DataFrame:
    return pd.read_csv(PROCESSED_DIR / f"{name}.csv")


def month_labels(series: pd.Series) -> list[str]:
    return pd.to_datetime(series).dt.strftime("%b %Y").tolist()


def brl(v: float) -> str:
    if v >= 1e6:
        return f"BRL {v / 1e6:,.2f}M"
    if v >= 1e3:
        return f"BRL {v / 1e3:,.0f}K"
    return f"BRL {v:,.2f}"


def stats_html(items) -> str:
    out = []
    for item in items:
        label, value = item[0], item[1]
        extra = item[2] if len(item) > 2 else ""
        out.append(f"<div class='stat'><div class='l'>{html.escape(label)}</div><div class='v'>{value}</div>{extra}</div>")
    return f"<div class='stats' style='--n:{len(items)}'>" + "".join(out) + "</div>"


def fig_div(fig: go.Figure, div_id: str) -> str:
    return fig.to_html(full_html=False, include_plotlyjs=False, div_id=div_id, config=PLOT_CONFIG)


def panel(span: int, title: str, desc: str, body: str) -> str:
    d = f"<p class='d'>{desc}</p>" if desc else ""
    return f"<section class='panel s{span}'><h2>{html.escape(title)}</h2>{d}{body}</section>"


# ---------------------------------------------------------------------------
# Page 1: Executive overview
# ---------------------------------------------------------------------------
def page_overview() -> str:
    k = load("39_headline_kpis").iloc[0]
    kpis = load("04_monthly_kpis")
    x = month_labels(kpis["purchase_month"])
    n_months = len(kpis)
    stats = stats_html([
        ("Gross merchandise value", f"{k.gmv / 1e6:,.2f}M<small>BRL</small>", sparkline(kpis["gmv"])),
        ("Delivered orders", f"{k.delivered_orders:,.0f}", sparkline(kpis["delivered_orders"])),
        ("Average order value", f"{k.aov:,.2f}<small>BRL</small>", sparkline(kpis["aov"])),
        ("Customers served", f"{k.customers_with_delivered_order:,.0f}", sparkline(kpis["active_customers"])),
        ("Average review score", f"{k.avg_review_score:.2f}<small>of 5</small>",
         f"<div class='n'>{k.reviewed_pct:.1f}% of orders reviewed</div>"),
    ])

    gmv = go.Figure(go.Scatter(
        x=x, y=kpis["gmv"], mode="lines", line={"color": TEAL, "width": 2}, fill="tozeroy",
        fillcolor="rgba(15,139,117,0.10)", hovertemplate="%{x}<br>GMV BRL %{y:,.0f}<extra></extra>",
    ))
    style(gmv, 300, None, "GMV (BRL)")
    gmv.update_yaxes(tickformat="~s")
    gmv.update_xaxes(nticks=10)

    orders = go.Figure(go.Bar(
        x=x, y=kpis["delivered_orders"], marker={"color": TEAL, "cornerradius": 3},
        customdata=kpis[["active_customers", "aov"]],
        hovertemplate="%{x}<br>Delivered orders %{y:,}<br>Active customers %{customdata[0]:,}"
                      "<br>AOV BRL %{customdata[1]:.2f}<extra></extra>",
    ))
    style(orders, 300, None, "Delivered orders", bargap=0.35)
    orders.update_yaxes(tickformat="~s")
    orders.update_xaxes(nticks=10)

    g = load("06_year_to_date_comparison").set_index("year")
    growth = g.loc[2018, "gmv_growth_pct"]
    top = max(g.loc[2017, "gmv"], g.loc[2018, "gmv"])
    yoy = (f"<div class='big'>+{growth:.0f}%</div><p class='d'>GMV growth, January to August 2018 against the same months of 2017.</p>"
           "<div class='meters'>"
           f"<div class='meter-row'><span class='name'>Jan to Aug 2018</span><span class='val'>{brl(g.loc[2018, 'gmv'])}</span>"
           f"<div class='track'><i style='width:{g.loc[2018, 'gmv'] / top * 100:.1f}%'></i></div></div>"
           f"<div class='meter-row'><span class='name'>Jan to Aug 2017</span><span class='val'>{brl(g.loc[2017, 'gmv'])}</span>"
           f"<div class='track quiet'><i style='width:{g.loc[2017, 'gmv'] / top * 100:.1f}%'></i></div></div>"
           f"<div class='meter-row'><span class='name'>Orders, 2018 against 2017</span><span class='val'>+{g.loc[2018, 'orders_growth_pct']:.0f}%</span></div>"
           "</div>")

    states = load("38_state_summary").head(10)
    state_fig = bars_h(
        states["state"].tolist(), states["gmv"], [f"{brl(v)}  {p:.1f}%" for v, p in zip(states["gmv"], states["pct_of_gmv"])],
        TEAL, "%{y}<br>GMV BRL %{x:,.0f}<br>Share %{customdata[0]:.1f}%<br>AOV BRL %{customdata[1]:.2f}"
              "<br>Customers %{customdata[2]:,}<extra></extra>",
        customdata=states[["pct_of_gmv", "aov", "customers"]], height=400)
    state_fig.update_layout(margin={"l": 8, "r": 120, "t": 8, "b": 20})

    cats = load("32_category_performance").head(10)
    cat_names = [c.replace("_", " ").capitalize() for c in cats["category_name"]]
    cat_fig = bars_h(
        cat_names, cats["revenue"], [brl(v) for v in cats["revenue"]], TEAL,
        "%{y}<br>Item revenue BRL %{x:,.0f}<br>Share %{customdata[0]:.1f}%<br>Avg review %{customdata[1]:.2f}"
        "<br>Late rate %{customdata[2]:.1f}%<extra></extra>",
        customdata=cats[["pct_of_revenue", "avg_review_score", "late_rate_pct"]], height=400)
    cat_fig.update_layout(margin={"l": 8, "r": 90, "t": 8, "b": 20})

    pay = load("36_payment_mix").sort_values("pct_of_value", ascending=False)
    pay_rows = "".join(
        f"<div class='meter-row'><span class='name'>{PAYMENT_NAMES.get(r.payment_type, r.payment_type)}</span>"
        f"<span class='val'>{r.pct_of_value:.1f}%</span><div class='track'><i style='width:{max(r.pct_of_value, 0.6):.1f}%'></i></div></div>"
        for r in pay.itertuples() if r.pct_of_value >= 0.05
    )
    cc = pay.set_index("payment_type").loc["credit_card"]

    first, last = pd.Timestamp(k.first_order_date), pd.Timestamp(k.last_order_date)
    head = (f"<div class='head'><h1>Executive overview</h1><p>{k.orders_placed:,.0f} orders from {k.unique_customers:,.0f} "
            f"customers between {first:%B %Y} and {last:%B %Y}. Revenue more than doubled year on year, "
            f"but almost every customer bought only once.</p></div>")
    body = (
        "<div class='grid'>"
        + panel(8, "Monthly gross merchandise value", f"Delivered orders only, {n_months} full months from "
                f"{pd.Timestamp(kpis['purchase_month'].iloc[0]):%B %Y} to {pd.Timestamp(kpis['purchase_month'].iloc[-1]):%B %Y}.",
                fig_div(gmv, "p1-gmv"))
        + panel(4, "Year on year growth", "", yoy)
        + panel(6, "GMV by customer state", "Top 10 states by gross merchandise value, with share of total.",
                fig_div(state_fig, "p1-state"))
        + panel(6, "Item revenue by product category", "Top 10 categories by item revenue.", fig_div(cat_fig, "p1-category"))
        + panel(8, "Monthly delivered orders", "Hover for active customers and average order value.", fig_div(orders, "p1-orders"))
        + panel(4, "Payment mix", f"Share of payment value by method. Credit card orders average {cc.avg_installments:.1f} instalments.",
                f"<div class='meters'>{pay_rows}</div>")
        + "</div>"
    )
    return head + stats + body


# ---------------------------------------------------------------------------
# Page 2: Customer retention and RFM segments
# ---------------------------------------------------------------------------
def page_retention() -> str:
    rep = load("09_repeat_purchase_rate").iloc[0]
    curve = load("14_average_retention_curve")
    m1 = curve.loc[curve["months_since_first"] == 1, "weighted_retention_pct"].iloc[0]
    gap = load("11_time_to_second_order_summary").set_index("population")
    stats = stats_html([
        ("Customers served", f"{rep.customers_delivered:,.0f}"),
        ("Bought only once", f"{rep.single_order_pct:.2f}%"),
        ("Repeat customer rate", f"{rep.repeat_customer_pct:.2f}%"),
        ("GMV from repeat customers", f"{rep.gmv_from_repeat_pct:.2f}%"),
        ("Month 1 retention", f"{m1:.2f}%"),
        ("Median days to second order", f"{gap.loc['All repeat customers', 'median_days']:.0f}"),
    ])

    matrix = load("13_cohort_retention_matrix")
    m = matrix[(matrix["months_since_first"] >= 1) & (matrix["months_since_first"] <= 12)].copy()
    m["cohort"] = pd.to_datetime(m["cohort_month"]).dt.strftime("%b %Y")
    order = pd.to_datetime(m["cohort_month"]).drop_duplicates().sort_values().dt.strftime("%b %Y").tolist()
    pivot = m.pivot(index="cohort", columns="months_since_first", values="retention_pct").reindex(order)
    sizes = m.drop_duplicates("cohort").set_index("cohort")["cohort_customers"].reindex(order)
    heat = go.Figure(go.Heatmap(
        z=pivot.values, x=[f"M{c}" for c in pivot.columns], y=[f"{c}  ({sizes[c]:,})" for c in pivot.index],
        colorscale=TEAL_SCALE, zmin=0, zmax=float(pivot.max().max()), xgap=2, ygap=2,
        text=[[("" if pd.isna(v) else f"{v:.2f}") for v in row] for row in pivot.values],
        texttemplate="%{text}", textfont={"size": 10.5},
        colorbar={"title": {"text": "% of cohort", "font": {"size": 12, "color": INK_2}}, "thickness": 10,
                  "outlinewidth": 0, "tickfont": {"size": 11, "color": INK_2}, "len": 0.8},
        hovertemplate="Cohort %{y}<br>Month %{x}: %{z:.2f}% bought again<extra></extra>",
    ))
    style(heat, 560, "Months since first delivered order", None, margin={"l": 8, "r": 8, "t": 8, "b": 44})
    heat.update_yaxes(autorange="reversed", showgrid=False, tickfont={"color": INK, "size": 12})
    heat.update_xaxes(side="bottom", linecolor="rgba(0,0,0,0)")

    curve_fig = go.Figure(go.Scatter(
        x=curve["months_since_first"], y=curve["weighted_retention_pct"], mode="lines+markers",
        line={"color": TEAL, "width": 2}, marker={"size": 8, "color": TEAL, "line": {"color": "#ffffff", "width": 2}},
        customdata=curve[["cohorts_observed", "active_customers"]],
        hovertemplate="Month %{x}<br>Retention %{y:.3f}%<br>Cohorts observed %{customdata[0]}"
                      "<br>Customers active %{customdata[1]:,}<extra></extra>",
    ))
    style(curve_fig, 300, "Months since first delivered order", "Customers active (% of cohort)")
    curve_fig.update_yaxes(rangemode="tozero", ticksuffix="%")
    curve_fig.update_xaxes(dtick=1)

    t2 = load("10_time_to_second_order")
    t2_fig = go.Figure(go.Bar(
        x=[wrap(v, 9) for v in t2["days_to_second_order"]], y=t2["pct_of_repeat_customers"], marker={"color": TEAL, "cornerradius": 4},
        text=[f"{v:.1f}%" for v in t2["pct_of_repeat_customers"]], textposition="outside", cliponaxis=False,
        textfont={"color": INK, "size": 12}, customdata=t2["customers"],
        hovertemplate="%{x}<br>%{y:.1f}% of repeat customers (%{customdata:,})<extra></extra>",
    ))
    style(t2_fig, 300, None, "Share of repeat customers (%)", bargap=0.42)
    t2_fig.update_yaxes(range=[0, t2["pct_of_repeat_customers"].max() * 1.22], ticksuffix="%")

    seg = load("19_rfm_segment_summary").set_index("segment").reindex(SEGMENT_ORDER).reset_index()
    dumb = go.Figure()
    for r in seg.itertuples():
        dumb.add_shape(type="line", x0=r.pct_of_customers, x1=r.pct_of_revenue, y0=r.segment, y1=r.segment,
                       line={"color": QUIET, "width": 3}, layer="below")
    dumb.add_scatter(x=seg["pct_of_customers"], y=seg["segment"], mode="markers", name="Share of customers",
                     marker={"size": 13, "color": TEAL, "line": {"color": "#ffffff", "width": 2}},
                     hovertemplate="%{y}<br>Share of customers %{x:.2f}%<extra></extra>")
    dumb.add_scatter(x=seg["pct_of_revenue"], y=seg["segment"], mode="markers", name="Share of revenue",
                     marker={"size": 13, "color": ORANGE, "line": {"color": "#ffffff", "width": 2}},
                     hovertemplate="%{y}<br>Share of revenue %{x:.2f}%<extra></extra>")
    style(dumb, 340, "Percent of total", None, showlegend=True,
          legend={"orientation": "h", "x": 0, "y": 1.08, "xanchor": "left", "font": {"size": 13, "color": INK}},
          margin={"l": 8, "r": 16, "t": 36, "b": 44})
    dumb.update_yaxes(autorange="reversed", showgrid=False, tickfont={"color": INK, "size": 12.5})
    dumb.update_xaxes(showgrid=True, gridcolor=GRID, ticksuffix="%", range=[0, 52])

    nvr = load("15_new_vs_returning_monthly")
    nx = month_labels(nvr["purchase_month"])
    nvr_fig = go.Figure()
    nvr_fig.add_bar(x=nx, y=nvr["new_customers"], name="New customers", marker={"color": QUIET},
                    hovertemplate="%{x}<br>New customers %{y:,}<extra></extra>")
    nvr_fig.add_bar(x=nx, y=nvr["returning_customers"], name="Returning customers", marker={"color": TEAL},
                    customdata=nvr["returning_customer_pct"],
                    hovertemplate="%{x}<br>Returning customers %{y:,} (%{customdata:.2f}%)<extra></extra>")
    style(nvr_fig, 340, None, "Customers", barmode="stack", bargap=0.3, showlegend=True,
          legend={"orientation": "h", "x": 0, "y": 1.08, "xanchor": "left", "font": {"size": 13, "color": INK}},
          margin={"l": 56, "r": 16, "t": 36, "b": 44})
    nvr_fig.update_yaxes(tickformat="~s")
    nvr_fig.update_xaxes(nticks=8)

    rules = {
        "Loyal Repeat Buyers": "2+ orders, R 3 to 5",
        "At-Risk Repeat Buyers": "2+ orders, R 1 to 2",
        "Recent High Spenders": "1 order, R 4 to 5, M 4 to 5",
        "Recent Low Spenders": "1 order, R 4 to 5, M 1 to 3",
        "Lapsed High Spenders": "1 order, R 1 to 3, M 4 to 5",
        "Lapsed Low Spenders": "1 order, R 1 to 3, M 1 to 3",
    }
    scale = 80 / max(seg["pct_of_customers"].max(), seg["pct_of_revenue"].max())
    rows = "".join(
        f"<tr><td>{html.escape(r.segment)}</td><td>{rules[r.segment]}</td><td>{r.customers:,}</td>"
        f"<td><span class='inline' style='width:{r.pct_of_customers * scale:.0f}px;background:{TEAL}'></span>{r.pct_of_customers:.2f}%</td>"
        f"<td><span class='inline' style='width:{r.pct_of_revenue * scale:.0f}px;background:{ORANGE}'></span>{r.pct_of_revenue:.2f}%</td>"
        f"<td>{r.avg_recency_days:.0f}</td><td>{r.avg_orders:.2f}</td><td>{r.avg_monetary:,.2f}</td></tr>"
        for r in seg.itertuples()
    )
    table = ("<div class='table-wrap'><table class='data'><thead><tr><th>Segment</th><th>Rule</th><th>Customers</th>"
             "<th>Share of customers</th><th>Share of revenue</th><th>Avg recency (days)</th><th>Avg orders</th>"
             f"<th>Avg spend (BRL)</th></tr></thead><tbody>{rows}</tbody></table></div>")

    head = (f"<div class='head'><h1>Customer retention and RFM segments</h1><p>{rep.single_order_pct:.1f}% of customers never "
            f"placed a second order, and repeat customers bring in only {rep.gmv_from_repeat_pct:.1f}% of GMV. "
            "Retention after the first month stays below 1% for every cohort.</p></div>")
    body = (
        "<div class='grid'>"
        + panel(12, "Monthly cohort retention", "Each row is a cohort of customers by the month of their first delivered order "
                "(cohort size in brackets). Cells show the share who bought again in each later month. Empty cells are not yet observable.",
                fig_div(heat, "p2-cohort"))
        + panel(6, "Average retention curve", "Weighted by cohort size.", fig_div(curve_fig, "p2-curve"))
        + panel(6, "Days from first to second order", f"Repeat customers only. {gap.loc['All repeat customers', 'within_90_days_pct']:.0f}% "
                "reorder within 90 days, many on the same day.", fig_div(t2_fig, "p2-second"))
        + panel(7, "Segment size against revenue", "Where a segment's orange dot sits right of its teal dot, it brings in more "
                "revenue than its share of customers.", fig_div(dumb, "p2-segments"))
        + panel(5, "New and returning customers each month", "Returning customers are the thin teal layer at the top of each bar.",
                fig_div(nvr_fig, "p2-newret"))
        + panel(12, "Segment definitions and profile", "R and M are NTILE(5) scores on recency and lifetime spend, where 5 is the "
                "most recent or highest spend. F separates one delivered order from two or more. Snapshot date 30 August 2018.", table)
        + "</div>"
    )
    return head + stats + body


# ---------------------------------------------------------------------------
# Page 3: Delivery performance and customer satisfaction
# ---------------------------------------------------------------------------
def page_delivery() -> tuple[str, str]:
    ov = load("23_delivery_overview").iloc[0]
    rv = load("27_review_score_late_vs_on_time")
    primary = rv[rv["late_definition"] == "Calendar day (primary)"].set_index("delivery_status")
    on, late = primary.loc["On time"], primary.loc["Late"]
    stats = stats_html([
        ("Late-delivery rate", f"{ov.late_rate_pct:.2f}%"),
        ("Average delivery time", f"{ov.avg_delivery_days:.1f}<small>days</small>"),
        ("Average promised window", f"{ov.avg_estimated_days:.1f}<small>days</small>"),
        ("Review score, on time", f"{on.avg_review_score:.2f}"),
        ("Review score, late", f"{late.avg_review_score:.2f}"),
        ("Gap, late against on time", f"{late.gap_vs_on_time:+.2f}<small>stars</small>"),
    ])

    rp = load("16_repurchase_by_first_order_delivery").set_index("first_order_delivery")
    rows = [
        ("Average review score", on.avg_review_score, late.avg_review_score, 5, "{:.2f}"),
        ("1 or 2 star reviews", on.pct_1_or_2_stars, late.pct_1_or_2_stars, 100, "{:.1f}%"),
        ("5 star reviews", on.pct_5_stars, late.pct_5_stars, 100, "{:.1f}%"),
        ("Bought again after first order", rp.loc["On time", "repurchase_pct"], rp.loc["Late", "repurchase_pct"],
         max(rp["repurchase_pct"]) * 1.1, "{:.2f}%"),
    ]
    cmp_rows = "".join(
        f"<tr><td>{name}<div class='pair'><span style='width:{a / top * 100:.1f}%;background:{TEAL}'></span>"
        f"<span style='width:{b / top * 100:.1f}%;background:{ORANGE}'></span></div></td>"
        f"<td class='num'>{fmt.format(a)}</td><td class='num'>{fmt.format(b)}</td></tr>"
        for name, a, b, top, fmt in rows
    )
    cmp = ("<table class='cmp'><thead><tr><th></th>"
           f"<th><span class='key'><i style='background:{TEAL}'></i>On time</span></th>"
           f"<th><span class='key'><i style='background:{ORANGE}'></i>Late</span></th></tr></thead>"
           f"<tbody>{cmp_rows}</tbody></table>")

    bands = load("24_delay_distribution_and_reviews")
    band_colors = [ORANGE if "late" in b.lower() else TEAL for b in bands["delay_band"]]
    band_fig = go.Figure(go.Bar(
        x=[wrap(v, 11) for v in bands["delay_band"]], y=bands["avg_review_score"], marker={"color": band_colors, "cornerradius": 4},
        text=[f"{v:.2f}" for v in bands["avg_review_score"]], textposition="outside", cliponaxis=False,
        textfont={"color": INK, "size": 12}, customdata=bands[["orders", "pct_of_orders", "pct_1_or_2_stars"]],
        hovertemplate="%{x}<br>Average review %{y:.2f}<br>Orders %{customdata[0]:,} (%{customdata[1]:.1f}%)"
                      "<br>1 or 2 stars %{customdata[2]:.1f}%<extra></extra>",
    ))
    style(band_fig, 330, None, "Average review score (1 to 5)", bargap=0.4)
    band_fig.update_yaxes(range=[0, 5.3], dtick=1)

    monthly = load("25_delivery_by_month")
    mx = month_labels(monthly["purchase_month"])
    late_fig = go.Figure(go.Scatter(
        x=mx, y=monthly["late_rate_pct"], mode="lines+markers", line={"color": ORANGE, "width": 2},
        marker={"size": 7, "color": ORANGE, "line": {"color": "#ffffff", "width": 2}},
        customdata=monthly[["avg_delivery_days", "avg_review_score"]],
        hovertemplate="%{x}<br>Late rate %{y:.2f}%<br>Average delivery %{customdata[0]:.1f} days"
                      "<br>Average review %{customdata[1]:.2f}<extra></extra>",
    ))
    style(late_fig, 290, None, "Late deliveries (%)")
    late_fig.update_yaxes(rangemode="tozero", ticksuffix="%")
    late_fig.update_xaxes(nticks=8)

    review_fig = go.Figure(go.Scatter(
        x=mx, y=monthly["avg_review_score"], mode="lines+markers", line={"color": TEAL, "width": 2},
        marker={"size": 7, "color": TEAL, "line": {"color": "#ffffff", "width": 2}},
        hovertemplate="%{x}<br>Average review %{y:.2f}<extra></extra>",
    ))
    style(review_fig, 290, None, "Average review score")
    review_fig.update_yaxes(range=[3.6, 4.5])
    review_fig.update_xaxes(nticks=8)

    st = load("26_delivery_by_state").sort_values("late_rate_pct", ascending=False)
    overall = ov.late_rate_pct
    state_fig = bars_h(
        st["state"].tolist(), st["late_rate_pct"], [f"{v:.1f}%" for v in st["late_rate_pct"]],
        [ORANGE if v > overall else QUIET for v in st["late_rate_pct"]],
        "%{y}<br>Late rate %{x:.2f}%<br>Delivered orders %{customdata[0]:,}<br>Average delivery %{customdata[1]:.1f} days"
        "<br>Average review %{customdata[2]:.2f}<extra></extra>",
        customdata=st[["delivered_orders", "avg_delivery_days", "avg_review_score"]], height=700)
    state_fig.add_shape(type="line", x0=overall, x1=overall, yref="paper", y0=0, y1=1,
                        line={"color": INK_2, "width": 1}, opacity=0.6, layer="below")
    state_fig.add_annotation(x=overall, yref="paper", y=1, yanchor="bottom", text=f"All states {overall:.2f}%",
                             showarrow=False, font={"color": INK_2, "size": 12})
    state_fig.update_layout(margin={"l": 8, "r": 56, "t": 26, "b": 20})

    dist = load("29_distance_vs_delivery")
    dist_fig = go.Figure(go.Bar(
        x=[wrap(v, 10) for v in dist["distance_band"]], y=dist["late_rate_pct"], marker={"color": TEAL, "cornerradius": 4},
        text=[f"{v:.1f}%" for v in dist["late_rate_pct"]], textposition="outside", cliponaxis=False,
        textfont={"color": INK, "size": 12}, customdata=dist[["delivered_orders", "avg_delivery_days", "avg_review_score"]],
        hovertemplate="%{x}<br>Late rate %{y:.2f}%<br>Orders %{customdata[0]:,}<br>Average delivery %{customdata[1]:.1f} days"
                      "<br>Average review %{customdata[2]:.2f}<extra></extra>",
    ))
    style(dist_fig, 300, None, "Late deliveries (%)", bargap=0.45)
    dist_fig.update_yaxes(range=[0, dist["late_rate_pct"].max() * 1.25], ticksuffix="%")

    hand = load("30_seller_handover_vs_late")
    hand_names = ["Met the deadline", "Missed the deadline"]
    hand_fig = bars_h(
        hand_names, hand["late_rate_pct"],
        [f"{v:.1f}% late, {s:.0f}% of late orders" for v, s in zip(hand["late_rate_pct"], hand["pct_of_late_orders"])],
        [TEAL, ORANGE],
        "%{y}<br>Late rate %{x:.2f}%<br>Orders %{customdata[0]:,}<br>Share of all late orders %{customdata[1]:.1f}%<extra></extra>",
        customdata=hand[["delivered_orders", "pct_of_late_orders"]], height=200)
    hand_fig.update_layout(margin={"l": 8, "r": 220, "t": 8, "b": 20})

    head = (f"<div class='head'><h1>Delivery performance and customer satisfaction</h1><p>Late orders average "
            f"{late.avg_review_score:.2f} stars against {on.avg_review_score:.2f} for orders delivered on time, and customers "
            "whose first order arrived late are less likely to buy again.</p></div>")
    body = (
        "<div class='grid'>"
        + panel(8, "Review score by delivery date against the estimate",
                "Orange bars are late. Late means delivered on a later calendar day than the estimated delivery date.",
                fig_div(band_fig, "p3-bands"))
        + panel(4, "On time against late", "Reviews and repeat purchases by delivery outcome.", cmp)
        + panel(6, "Late-delivery rate by purchase month", "", fig_div(late_fig, "p3-late"))
        + panel(6, "Average review score by purchase month", "", fig_div(review_fig, "p3-review"))
        + panel(7, "Late-delivery rate by customer state", "Orange marks states above the all-state rate.", fig_div(state_fig, "p3-state"))
        + panel(5, "State detail", "Select a customer state to see its profile. This replaces the State Detail drill-through "
                "page of the Power BI report.",
                "<div class='picker'><label for='state-picker'>Customer state</label><select id='state-picker'></select></div>"
                "<dl class='detail' id='state-detail'></dl>")
        + panel(6, "Late-delivery rate by seller to customer distance", "", fig_div(dist_fig, "p3-distance"))
        + panel(6, "Seller handover to the carrier", f"Sellers who missed the shipping deadline caused "
                f"{hand.set_index('seller_handover').iloc[1]['pct_of_late_orders']:.0f}% of all late orders.", fig_div(hand_fig, "p3-handover"))
        + "</div>"
    )
    return head + stats + body, state_detail_json()


def state_detail_json() -> str:
    s = load("38_state_summary")
    records = {
        r.state: {
            "Customers": f"{r.customers:,}",
            "GMV": brl(r.gmv),
            "Share of GMV": f"{r.pct_of_gmv:.2f}%",
            "Average order value": f"BRL {r.aov:,.2f}",
            "Freight share of GMV": f"{r.freight_pct_of_gmv:.2f}%",
            "Repeat customer rate": f"{r.repeat_customer_pct:.2f}%",
            "Late-delivery rate": f"{r.late_rate_pct:.2f}%",
            "Average delivery time": f"{r.avg_delivery_days:.1f} days",
            "Average review score": f"{r.avg_review_score:.2f}",
        }
        for r in s.itertuples()
    }
    return json.dumps(records)


JS = """
function showPage(id) {
  document.querySelectorAll('.page').forEach(p => p.classList.toggle('active', p.id === id));
  document.querySelectorAll('.switch button').forEach(b => {
    const on = b.dataset.page === id; b.classList.toggle('active', on); b.setAttribute('aria-selected', on);
  });
  document.querySelectorAll('#' + id + ' .js-plotly-plot').forEach(el => Plotly.Plots.resize(el));
  history.replaceState(null, '', '#' + id);
}
document.querySelectorAll('.switch button').forEach(b => b.addEventListener('click', () => showPage(b.dataset.page)));
const STATES = __STATES__;
function renderState(code) {
  document.getElementById('state-detail').innerHTML = Object.entries(STATES[code])
    .map(([k, v]) => `<div><dt>${k}</dt><dd>${v}</dd></div>`).join('');
}
const sel = document.getElementById('state-picker');
Object.keys(STATES).forEach(code => { const o = document.createElement('option'); o.value = code; o.textContent = code; sel.appendChild(o); });
sel.addEventListener('change', e => renderState(e.target.value));
renderState(sel.value);
const initial = window.location.hash.replace('#', '');
if (document.getElementById(initial)) { showPage(initial); }
"""


def build() -> str:
    k = load("39_headline_kpis").iloc[0]
    page1 = page_overview()
    page2 = page_retention()
    page3, states_json = page_delivery()
    first, last = pd.Timestamp(k.first_order_date), pd.Timestamp(k.last_order_date)
    body = f"""
<div class="bar"><div class="bar-inner">
  <div class="brand"><b>Marketplace Retention Analytics</b><span>Olist public dataset, Brazil, {first:%b %Y} to {last:%b %Y}</span></div>
  <nav class="switch" role="tablist">
    <button class="active" data-page="overview" role="tab" aria-selected="true">Overview</button>
    <button data-page="retention" role="tab" aria-selected="false">Retention and segments</button>
    <button data-page="delivery" role="tab" aria-selected="false">Delivery and satisfaction</button>
  </nav>
</div></div>
<main>
  <section class="page active" id="overview">{page1}</section>
  <section class="page" id="retention">{page2}</section>
  <section class="page" id="delivery">{page3}</section>
</main>
"""
    return f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Marketplace Retention Analytics</title>
<style>{CSS}</style>
<script type="text/javascript">{get_plotlyjs()}</script>
</head>
<body>
{body}
<script>{JS.replace("__STATES__", states_json)}</script>
</body>
</html>
"""


def main() -> int:
    OUTPUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT_PATH.write_text(build(), encoding="utf-8")
    print(f"saved {OUTPUT_PATH.relative_to(PROJECT_DIR)} ({OUTPUT_PATH.stat().st_size / 1e6:.1f} MB)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
