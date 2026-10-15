"""Matplotlib chart functions shared by the notebook and src/make_figures.py.

Every function takes the DataFrame produced by the matching query in
sql/analysis/ and returns a matplotlib Figure.
"""

from __future__ import annotations

import matplotlib.pyplot as plt
import matplotlib.ticker as mtick
import numpy as np
import pandas as pd
from matplotlib.colors import LinearSegmentedColormap

# One restrained palette used across all charts
BLUE = "#0f8b75"  # teal, the project colour (name kept for compatibility)
ORANGE = "#eb6834"
GREY = "#c9d2cf"
TEXT = "#1f1f1e"
TEXT_SECONDARY = "#52514e"
GRID = "#e4e3df"
SURFACE = "#ffffff"
BLUE_RAMP = ["#f1f8f6", "#d3ede6", "#a6dccd", "#74c5b0", "#45a991", "#218c75", "#0f6f5c", "#085345"]  # teal ramp

SEGMENT_ORDER = [
    "Loyal Repeat Buyers",
    "At-Risk Repeat Buyers",
    "Recent High Spenders",
    "Recent Low Spenders",
    "Lapsed High Spenders",
    "Lapsed Low Spenders",
]


def apply_style() -> None:
    plt.rcParams.update(
        {
            "figure.facecolor": SURFACE,
            "axes.facecolor": SURFACE,
            "axes.edgecolor": GRID,
            "axes.labelcolor": TEXT_SECONDARY,
            "axes.titlecolor": TEXT,
            "axes.titlesize": 13,
            "axes.titleweight": "bold",
            "axes.titlelocation": "left",
            "axes.labelsize": 10.5,
            "axes.spines.top": False,
            "axes.spines.right": False,
            "axes.grid": True,
            "axes.axisbelow": True,
            "grid.color": GRID,
            "grid.linewidth": 0.8,
            "xtick.color": TEXT_SECONDARY,
            "ytick.color": TEXT_SECONDARY,
            "xtick.labelsize": 9.5,
            "ytick.labelsize": 9.5,
            "legend.frameon": False,
            "legend.fontsize": 9.5,
            "font.family": "DejaVu Sans",
            "font.style": "normal",
            "figure.dpi": 110,
            "savefig.dpi": 160,
            "savefig.bbox": "tight",
        }
    )


apply_style()


def _month_labels(months: pd.Series) -> list[str]:
    return [pd.Timestamp(m).strftime("%b %Y") for m in months]


def _brl_millions(x, _pos=None) -> str:
    return f"{x / 1e6:.1f}M"


def monthly_gmv_and_orders(kpis: pd.DataFrame) -> plt.Figure:
    """Query 04: GMV and delivered orders per month, as two aligned panels."""
    df = kpis.copy()
    df["purchase_month"] = pd.to_datetime(df["purchase_month"])
    fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(11, 6.4), sharex=True, gridspec_kw={"hspace": 0.35})
    ax1.plot(df["purchase_month"], df["gmv"], color=BLUE, linewidth=2, marker="o", markersize=4)
    ax1.yaxis.set_major_formatter(mtick.FuncFormatter(_brl_millions))
    ax1.set_ylabel("GMV (BRL)")
    ax1.set_title("Monthly GMV of delivered orders, Jan 2017 to Aug 2018")
    ax1.grid(axis="x", visible=False)
    ax2.grid(axis="x", visible=False)
    ax1.set_ylim(0, df["gmv"].max() * 1.15)
    peak = df.loc[df["gmv"].idxmax()]
    ax1.annotate(
        f"Nov 2017: BRL {peak['gmv'] / 1e6:.2f}M",
        xy=(peak["purchase_month"], peak["gmv"]),
        xytext=(0, 9),
        textcoords="offset points",
        ha="center",
        fontsize=9,
        color=TEXT_SECONDARY,
    )
    ax2.bar(df["purchase_month"], df["delivered_orders"], width=20, color=BLUE)
    ax2.set_ylabel("Delivered orders")
    ax2.set_title("Monthly delivered orders")
    ax2.yaxis.set_major_formatter(mtick.StrMethodFormatter("{x:,.0f}"))
    ax2.xaxis.set_major_formatter(plt.matplotlib.dates.DateFormatter("%b %Y"))
    ax2.set_xlabel("Purchase month")
    for label in ax2.get_xticklabels():
        label.set_rotation(0)
    return fig


def customer_order_frequency(freq: pd.DataFrame) -> plt.Figure:
    """Query 08: share of customers by number of delivered orders."""
    fig, ax = plt.subplots(figsize=(8, 3.8))
    labels = freq["orders_per_customer"].astype(str)
    colors = [BLUE if i == 0 else GREY for i in range(len(freq))]
    bars = ax.barh(labels, freq["pct_of_customers"], color=colors, height=0.6)
    ax.invert_yaxis()
    ax.set_xlim(0, 110)
    ax.xaxis.set_major_formatter(mtick.PercentFormatter(decimals=0))
    ax.set_xlabel("Share of customers with a delivered order (%)")
    ax.set_ylabel("Delivered orders per customer")
    ax.set_title("Most customers buy only once")
    for bar, pct, n in zip(bars, freq["pct_of_customers"], freq["customers"]):
        ax.text(bar.get_width() + 1.2, bar.get_y() + bar.get_height() / 2,
                f"{pct:.2f}%  ({n:,} customers)", va="center", fontsize=9, color=TEXT)
    ax.grid(axis="y", visible=False)
    return fig


def cohort_retention_heatmap(matrix: pd.DataFrame, max_month: int = 12) -> plt.Figure:
    """Query 13: retention by cohort month and months since first order (months 1 to max_month)."""
    df = matrix[(matrix["months_since_first"] >= 1) & (matrix["months_since_first"] <= max_month)].copy()
    df["cohort"] = pd.to_datetime(df["cohort_month"]).dt.strftime("%b %Y")
    order = pd.to_datetime(matrix["cohort_month"]).drop_duplicates().sort_values().dt.strftime("%b %Y")
    pivot = df.pivot(index="cohort", columns="months_since_first", values="retention_pct")
    order = [c for c in order if c in pivot.index]
    pivot = pivot.reindex(order)
    sizes = matrix.drop_duplicates("cohort_month").assign(
        cohort=lambda d: pd.to_datetime(d["cohort_month"]).dt.strftime("%b %Y")
    ).set_index("cohort")["cohort_customers"].reindex(order)

    cmap = LinearSegmentedColormap.from_list("blue_ramp", BLUE_RAMP)
    cmap.set_bad(color="#f2f2f0")
    fig, ax = plt.subplots(figsize=(11, 7.4))
    data = np.ma.masked_invalid(pivot.to_numpy(dtype=float))
    vmax = float(np.ceil(np.nanmax(pivot.to_numpy(dtype=float)) * 10) / 10)
    im = ax.imshow(data, cmap=cmap, vmin=0, vmax=vmax, aspect="auto")
    ax.set_xticks(range(pivot.shape[1]), [str(c) for c in pivot.columns])
    ax.set_yticks(range(pivot.shape[0]), [f"{c}  (n={sizes[c]:,})" for c in pivot.index])
    ax.set_xlabel("Months since first delivered order")
    ax.set_ylabel("Cohort (month of first delivered order)")
    ax.set_title("Monthly cohort retention: share of each cohort buying again (%)")
    ax.grid(False)
    for (i, j), value in np.ndenumerate(pivot.to_numpy(dtype=float)):
        if not np.isnan(value):
            ax.text(j, i, f"{value:.2f}", ha="center", va="center", fontsize=7.5,
                    color=SURFACE if value > vmax * 0.6 else TEXT)
    cbar = fig.colorbar(im, ax=ax, fraction=0.03, pad=0.02)
    cbar.set_label("Customers active in month (% of cohort)")
    cbar.outline.set_visible(False)
    return fig


def rfm_segments(summary: pd.DataFrame) -> plt.Figure:
    """Query 19: share of customers and share of revenue for each RFM segment."""
    df = summary.set_index("segment").reindex(SEGMENT_ORDER).reset_index()
    fig, axes = plt.subplots(1, 2, figsize=(11.5, 4.2), sharey=True, gridspec_kw={"wspace": 0.08})
    for ax, column, title in [
        (axes[0], "pct_of_customers", "Share of customers (%)"),
        (axes[1], "pct_of_revenue", "Share of revenue (%)"),
    ]:
        bars = ax.barh(df["segment"], df[column], color=BLUE, height=0.6)
        ax.set_title(title)
        ax.set_xlim(0, df[column].max() * 1.25)
        ax.xaxis.set_major_formatter(mtick.PercentFormatter(decimals=0))
        ax.set_xlabel("Percent")
        ax.grid(axis="y", visible=False)
        for bar, value in zip(bars, df[column]):
            ax.text(bar.get_width() + 0.6, bar.get_y() + bar.get_height() / 2, f"{value:.1f}%",
                    va="center", fontsize=9, color=TEXT)
    axes[0].invert_yaxis()
    fig.suptitle("RFM segments: size versus revenue contribution", x=0.125, ha="left",
                 fontsize=13, fontweight="bold", color=TEXT, y=1.02)
    return fig


def late_rate_by_month(monthly: pd.DataFrame) -> plt.Figure:
    """Query 25: monthly late-delivery rate and average review score, as two aligned panels."""
    df = monthly.copy()
    df["purchase_month"] = pd.to_datetime(df["purchase_month"])
    fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(11, 6.2), sharex=True, gridspec_kw={"hspace": 0.35})
    ax1.plot(df["purchase_month"], df["late_rate_pct"], color=ORANGE, linewidth=2, marker="o", markersize=4)
    ax1.yaxis.set_major_formatter(mtick.PercentFormatter(decimals=0))
    ax1.set_ylabel("Late deliveries (%)")
    ax1.set_ylim(0, df["late_rate_pct"].max() * 1.2)
    ax1.set_title("Late-delivery rate by purchase month")
    ax1.grid(axis="x", visible=False)
    ax2.grid(axis="x", visible=False)
    for month in ["2017-11-01", "2018-03-01"]:
        row = df[df["purchase_month"] == pd.Timestamp(month)].iloc[0]
        ax1.annotate(f"{row['purchase_month']:%b %Y}: {row['late_rate_pct']:.1f}%",
                     xy=(row["purchase_month"], row["late_rate_pct"]), xytext=(0, 8),
                     textcoords="offset points", ha="center", fontsize=9, color=TEXT_SECONDARY)
    ax2.plot(df["purchase_month"], df["avg_review_score"], color=BLUE, linewidth=2, marker="o", markersize=4)
    ax2.set_ylabel("Average review score (1 to 5)")
    ax2.set_ylim(3.6, 4.5)
    ax2.set_title("Average review score by purchase month")
    ax2.set_xlabel("Purchase month")
    ax2.xaxis.set_major_formatter(plt.matplotlib.dates.DateFormatter("%b %Y"))
    return fig


def review_by_delay_band(bands: pd.DataFrame) -> plt.Figure:
    """Query 24: average review score by delivery delay band."""
    df = bands.sort_values("band_order")
    colors = [ORANGE if "late" in band else BLUE for band in df["delay_band"]]
    fig, ax = plt.subplots(figsize=(11, 4.6))
    bars = ax.bar(df["delay_band"], df["avg_review_score"], color=colors, width=0.65)
    ax.set_ylim(0, 5)
    ax.set_ylabel("Average review score (1 to 5)")
    ax.set_xlabel("Delivery date versus estimated date")
    ax.set_title("Review scores collapse once an order is late")
    ax.grid(axis="x", visible=False)
    for bar, score, share in zip(bars, df["avg_review_score"], df["pct_of_orders"]):
        ax.text(bar.get_x() + bar.get_width() / 2, bar.get_height() + 0.08, f"{score:.2f}",
                ha="center", fontsize=9, color=TEXT)
        ax.text(bar.get_x() + bar.get_width() / 2, 0.15, f"{share:.1f}% of\norders",
                ha="center", fontsize=8, color=SURFACE)
    plt.setp(ax.get_xticklabels(), rotation=25, ha="right")
    handles = [plt.Rectangle((0, 0), 1, 1, color=BLUE), plt.Rectangle((0, 0), 1, 1, color=ORANGE)]
    ax.legend(handles, ["On time", "Late"], loc="upper right")
    return fig


def late_rate_by_state(states: pd.DataFrame) -> plt.Figure:
    """Query 26: late-delivery rate by customer state."""
    df = states.sort_values("late_rate_pct")
    overall = (df["late_rate_pct"] * df["delivered_orders"]).sum() / df["delivered_orders"].sum()
    colors = [ORANGE if v > overall else GREY for v in df["late_rate_pct"]]
    fig, ax = plt.subplots(figsize=(9, 8))
    ax.barh(df["state"], df["late_rate_pct"], color=colors, height=0.7)
    ax.axvline(overall, color=TEXT_SECONDARY, linewidth=1, alpha=0.7)
    ax.text(overall + 0.3, -0.9, f"All states: {overall:.2f}%", fontsize=9, color=TEXT_SECONDARY)
    ax.xaxis.set_major_formatter(mtick.PercentFormatter(decimals=0))
    ax.set_xlabel("Late deliveries (% of delivered orders)")
    ax.set_ylabel("Customer state")
    ax.set_title("Late-delivery rate by customer state")
    ax.grid(axis="y", visible=False)
    for y, (value, n) in enumerate(zip(df["late_rate_pct"], df["delivered_orders"])):
        ax.text(value + 0.25, y, f"{value:.1f}%  (n={n:,})", va="center", fontsize=8, color=TEXT)
    ax.set_xlim(0, df["late_rate_pct"].max() * 1.3)
    return fig


def repurchase_by_first_order(delivery: pd.DataFrame, review: pd.DataFrame) -> plt.Figure:
    """Queries 16 and 17: repurchase rate by first-order delivery status and first-order review score."""
    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(11, 4), gridspec_kw={"width_ratios": [1, 2.2], "wspace": 0.3})
    d = delivery.set_index("first_order_delivery").reindex(["On time", "Late"]).reset_index()
    bars = ax1.bar(d["first_order_delivery"], d["repurchase_pct"], color=[BLUE, ORANGE], width=0.55)
    ax1.set_title("By first-order delivery")
    ax1.set_ylabel("Customers who bought again (%)")
    ax1.set_xlabel("First order delivery status")
    r = review.copy()
    bars2 = ax2.bar(r["first_order_review_score"].astype(str), r["repurchase_pct"], color=BLUE, width=0.6)
    ax2.set_title("By first-order review score")
    ax2.set_xlabel("Review score given on first order")
    top = max(d["repurchase_pct"].max(), r["repurchase_pct"].max()) * 1.25
    for ax, bs, values, counts in [
        (ax1, bars, d["repurchase_pct"], d["customers"]),
        (ax2, bars2, r["repurchase_pct"], r["customers"]),
    ]:
        ax.set_ylim(0, top)
        ax.yaxis.set_major_formatter(mtick.PercentFormatter(decimals=1))
        ax.grid(axis="x", visible=False)
        for bar, value, n in zip(bs, values, counts):
            ax.text(bar.get_x() + bar.get_width() / 2, bar.get_height() + top * 0.02,
                    f"{value:.2f}%\nn={n:,}", ha="center", fontsize=8.5, color=TEXT)
    fig.suptitle("Repurchase after the first delivery (first orders up to Feb 2018)", x=0.125, ha="left",
                 fontsize=13, fontweight="bold", color=TEXT, y=1.04)
    return fig


def time_to_second_order(buckets: pd.DataFrame) -> plt.Figure:
    """Query 10: distribution of days between first and second delivered order."""
    df = buckets.sort_values("bucket_order")
    fig, ax = plt.subplots(figsize=(10, 4))
    bars = ax.bar(df["days_to_second_order"], df["pct_of_repeat_customers"], color=BLUE, width=0.6)
    ax.yaxis.set_major_formatter(mtick.PercentFormatter(decimals=0))
    ax.set_ylabel("Share of repeat customers (%)")
    ax.set_xlabel("Days from first to second delivered order")
    ax.set_title("Time to second order")
    ax.set_ylim(0, df["pct_of_repeat_customers"].max() * 1.2)
    ax.grid(axis="x", visible=False)
    for bar, value in zip(bars, df["pct_of_repeat_customers"]):
        ax.text(bar.get_x() + bar.get_width() / 2, bar.get_height() + 0.5, f"{value:.1f}%",
                ha="center", fontsize=9, color=TEXT)
    return fig
