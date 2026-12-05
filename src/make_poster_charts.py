"""Make the three poster charts from the saved query results."""

from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd

RESULTS = Path("docs/results")
OUT = Path("figures")
OUT.mkdir(exist_ok=True)

COLORS = {"Red": "#DA291C", "Orange": "#ED8B00", "Blue": "#003DA5",
          "Green": "#00843D", "Mattapan": "#8C5A5A"}
plt.rcParams.update({"font.size": 18, "axes.titlesize": 24, "axes.labelsize": 20,
                     "axes.spines.top": False, "axes.spines.right": False})


def load(name, columns):
    """Read a saved result, whether or not it has a header row or quoted values."""
    df = pd.read_csv(RESULTS / name, header=None, dtype=str).apply(lambda s: s.str.strip("'\""))
    df.columns = columns
    df = df[pd.to_numeric(df[columns[-1]], errors="coerce").notna()].copy()   # drop a header row
    df[columns[-1]] = df[columns[-1]].astype(float)
    return df


def line_color(name):
    for key, color in COLORS.items():
        if key in name:
            return color
    return "#555555"


# Chart 1: share of arrivals after a long gap, by line
q1 = load("q1a_long_gaps_by_line.csv", ["line_name", "long_gaps", "arrivals", "pct"])
q1 = q1.sort_values("pct")
fig, ax = plt.subplots(figsize=(12, 7))
ax.barh(q1["line_name"], q1["pct"], color=[line_color(n) for n in q1["line_name"]])
for y, v in enumerate(q1["pct"]):
    ax.text(v + 0.3, y, f"{v:.1f}%", va="center", fontsize=18)
ax.set_xlabel("Arrivals after a long gap (%)")
ax.set_title("Green Line branches have the most long gaps")
ax.set_xlim(0, q1["pct"].max() * 1.15)
fig.text(0.01, 0.01, "Long gap = time since the previous train is more than 1.5x the scheduled gap. "
         "MBTA LAMP, 2024-2025.", fontsize=13)
fig.tight_layout(rect=(0, 0.04, 1, 1))
fig.savefig(OUT / "chart1_long_gaps_by_line.png", dpi=200)
plt.close(fig)


def monthly_chart(name, columns, title, ylabel, outfile, note):
    df = load(name, columns)
    df["when"] = pd.to_datetime(dict(year=df["year"].astype(int), month=df["month"].astype(int), day=1))
    fig, ax = plt.subplots(figsize=(12, 7))
    for group, part in df.groupby("line_group"):
        part = part.sort_values("when")
        ax.plot(part["when"], part[columns[-1]], label=group, color=COLORS.get(group, "#555555"),
                linewidth=3.5, linestyle="--" if group == "Mattapan" else "-")
    ax.set_title(title)
    ax.set_ylabel(ylabel)
    ax.xaxis.set_major_formatter(matplotlib.dates.DateFormatter("%b %Y"))
    ax.xaxis.set_major_locator(matplotlib.dates.MonthLocator(bymonth=[1, 5, 9]))
    ax.grid(axis="y", alpha=0.3)
    ax.legend(ncol=5, loc="upper center", bbox_to_anchor=(0.5, -0.1), frameon=False, fontsize=16)
    fig.text(0.01, 0.01, note, fontsize=13)
    fig.tight_layout(rect=(0, 0.04, 1, 1))
    fig.savefig(OUT / outfile, dpi=200)
    plt.close(fig)


# Chart 2: monthly long-gap share
monthly_chart("q7b_monthly_long_gaps.csv",
              ["year", "month", "line_group", "arrivals", "pct"],
              "Red Line long gaps rose in 2025", "Arrivals after a long gap (%)",
              "chart2_monthly_long_gaps.png",
              "Long gap = more than 1.5x the scheduled gap between trains. Green branches combined. "
              "MBTA LAMP, 2024-2025.")

# Chart 3: how much of the data can be compared with the schedule
monthly_chart("q6b_schedule_match_by_month.csv",
              ["year", "month", "line_group", "arrivals", "pct"],
              "Schedule matching varies widely", "Arrivals with a measurable delay (%)",
              "chart3_schedule_match_rate.png",
              "Share of arrivals that LAMP matched to a planned trip, so delay could be measured. "
              "Green branches combined.")
print("Saved 3 charts in", OUT)