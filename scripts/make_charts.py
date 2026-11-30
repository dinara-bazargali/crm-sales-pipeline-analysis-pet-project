"""Строит графики для README из CSV-файлов в папке data/.

Запуск из корня репозитория:  python scripts/make_charts.py
"""
from pathlib import Path
import sys

import matplotlib.pyplot as plt
import matplotlib.ticker as mticker
import pandas as pd

ROOT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
DATA, IMAGES = ROOT / "data", ROOT / "images"
IMAGES.mkdir(exist_ok=True)

BLUE, GRAY, INK, MUTED = "#2370cd", "#c9c9c9", "#1f1f1f", "#6b6b6b"
plt.rcParams.update({
    "font.size": 11, "axes.edgecolor": GRAY, "axes.labelcolor": MUTED,
    "xtick.color": MUTED, "ytick.color": MUTED, "axes.titlecolor": INK,
    "axes.titlesize": 13, "axes.titleweight": "bold", "axes.titlelocation": "left",
    "axes.spines.top": False, "axes.spines.right": False,
    "axes.grid": True, "axes.axisbelow": True, "grid.color": "#ececec", "grid.linewidth": 0.8,
})

pipeline = pd.read_csv(DATA / "sales_pipeline.csv", parse_dates=["engage_date", "close_date"])
products = pd.read_csv(DATA / "products.csv")
teams = pd.read_csv(DATA / "sales_teams.csv")

# названия продуктов сравниваем без пробелов, как в SQL-представлении v_pipeline
key = lambda s: s.str.replace(" ", "", regex=False)
pipeline["product"] = key(pipeline["product"]).map(dict(zip(key(products["product"]), products["product"]))).fillna(pipeline["product"])
pipeline = pipeline.merge(teams, on="sales_agent", how="left")
won = pipeline[pipeline["deal_stage"] == "Won"]

money = mticker.FuncFormatter(lambda v, _: f"${round(v/1e6, 2):g}M" if v >= 1e6 else f"${v/1e3:.0f}K")


def save(fig, name):
    fig.tight_layout()
    fig.savefig(IMAGES / name, dpi=150, facecolor="white")
    plt.close(fig)


# 1. Выручка по месяцам
monthly = won.groupby(won["close_date"].dt.to_period("M"))["close_value"].sum()
fig, ax = plt.subplots(figsize=(9, 4))
x = monthly.index.to_timestamp()
ax.plot(x, monthly.values, color=BLUE, linewidth=2, marker="o", markersize=5)
ax.set_title("Выручка по месяцам (выигранные сделки)")
ax.yaxis.set_major_formatter(money)
ax.set_ylim(bottom=0)
ax.grid(axis="x", visible=False)
fig.autofmt_xdate()
save(fig, "revenue_by_month.png")

# 2. Выручка по продуктам
by_product = won.groupby("product")["close_value"].sum().sort_values()
fig, ax = plt.subplots(figsize=(9, 4))
ax.barh(by_product.index, by_product.values, color=BLUE, height=0.6)
ax.set_title("Выручка по продуктам")
ax.xaxis.set_major_formatter(money)
ax.grid(axis="y", visible=False)
for y, v in enumerate(by_product.values):
    share = v / by_product.sum()
    ax.text(v, y, f"  {share:.0%}" if share >= 0.01 else f"  {share:.1%}", va="center", color=MUTED, fontsize=9)
ax.set_xlim(right=by_product.max() * 1.12)
save(fig, "revenue_by_product.png")

# 3. ТОП-10 менеджеров по выручке
top_agents = won.groupby("sales_agent")["close_value"].sum().nlargest(10).sort_values()
fig, ax = plt.subplots(figsize=(9, 4.5))
ax.barh(top_agents.index, top_agents.values, color=BLUE, height=0.6)
ax.set_title("ТОП-10 менеджеров по выручке")
ax.xaxis.set_major_formatter(money)
ax.grid(axis="y", visible=False)
save(fig, "top_agents.png")

# 4. Выручка и win rate по региональным офисам
offices = pipeline.groupby("regional_office").apply(
    lambda g: pd.Series({
        "revenue": g.loc[g["deal_stage"] == "Won", "close_value"].sum(),
        "win_rate": g["deal_stage"].eq("Won").sum() / g["deal_stage"].isin(["Won", "Lost"]).sum() * 100,
    }), include_groups=False).sort_values("revenue")
fig, ax = plt.subplots(figsize=(9, 3))
ax.barh(offices.index, offices["revenue"], color=BLUE, height=0.55)
ax.set_title("Выручка по региональным офисам")
ax.xaxis.set_major_formatter(money)
ax.grid(axis="y", visible=False)
for y, (rev, wr) in enumerate(offices[["revenue", "win_rate"]].values):
    ax.text(rev, y, f"  win rate {wr:.1f}%", va="center", color=MUTED, fontsize=9)
ax.set_xlim(right=offices["revenue"].max() * 1.25)
save(fig, "revenue_by_office.png")

print("Графики сохранены в", IMAGES)
