from pathlib import Path
import re
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

# Sample dataset (evt-1001 through evt-1005)
sample_events = [
    {"event_id": "evt-1001", "filing_id": "fil-2001", "amount_cents": 15000, "currency": "USD", "submitted": "12:00", "completed": "12:30", "bucket": "Recognized Revenue"},
    {"event_id": "evt-1002", "filing_id": "fil-2001", "amount_cents": -5000, "currency": "USD", "submitted": "13:00", "completed": None,    "bucket": "Refund / Reversal"},
    {"event_id": "evt-1003", "filing_id": "fil-2002", "amount_cents": 25000, "currency": "USD", "submitted": "14:00", "completed": None,    "bucket": "Deferred Revenue"},
    {"event_id": "evt-1004", "filing_id": "fil-2003", "amount_cents": 0,     "currency": "USD", "submitted": "15:00", "completed": None,    "bucket": "Rejected (Zero Amount)"},
    {"event_id": "evt-1005", "filing_id": "fil-2004", "amount_cents": 12000, "currency": "usd", "submitted": "16:00", "completed": "16:15", "bucket": "Rejected (Lowercase Curr)"},
]

df = pd.DataFrame(sample_events)
df["dollars"] = df["amount_cents"] / 100.0
df["valid_sql"] = (df["amount_cents"] != 0) & df["currency"].apply(
    lambda c: bool(re.fullmatch(r"[A-Z]{3}", (c or "").strip()))
)

valid = df[df["valid_sql"]].copy()
valid["cum_net"] = valid["dollars"].cumsum()
valid["cum_rec"] = np.where(valid["bucket"] == "Recognized Revenue", valid["dollars"], 0.0).cumsum()
valid["cum_def"] = np.where(valid["bucket"] == "Deferred Revenue", valid["dollars"], 0.0).cumsum()

plt.style.use("dark_background")
fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(14, 5.5), dpi=150)
fig.patch.set_facecolor("#0d1117")
fig.suptitle(
    "bac-ledger-project — Sample Dataset (evt-1001 to evt-1005) Ledger Visualization",
    fontsize=13.5,
    fontweight="bold",
    color="#f0f6fc",
    y=0.97,
)

# Left panel: Sample dataset amounts & SQL constraint check status
ax1.set_facecolor("#161b22")
y_pos = np.arange(len(df))
cols = np.where(df["valid_sql"], "#2ea043", "#f85149")
ax1.barh(y_pos, df["dollars"], color=cols, height=0.55, edgecolor="#30363d")
ax1.axvline(0, color="#8b949e", linestyle=":", linewidth=1)
for idx, r in df.iterrows():
    tag = "SQL PASS" if r["valid_sql"] else "SQL FAIL"
    off = 6 if r["dollars"] >= 0 else -6
    ha = "left" if r["dollars"] >= 0 else "right"
    ax1.text(
        r["dollars"] + off,
        idx,
        f"${r['dollars']:,.2f} [{tag}]",
        va="center",
        ha=ha,
        color="#f0f6fc",
        fontsize=8.5,
        fontweight="bold",
    )

ax1.set_yticks(y_pos)
ax1.set_yticklabels([f"{r['event_id']} ({r['currency']})" for _, r in df.iterrows()], color="#c9d1d9", fontsize=8.5)
ax1.set_xlabel("Amount ($ USD)", color="#8b949e")
ax1.set_xlim(-120, 320)
ax1.set_title("Sample Events: SQL Constraint Pass/Fail", fontsize=11, fontweight="bold", color="#f0f6fc", pad=10)
ax1.tick_params(colors="#c9d1d9")
ax1.grid(axis="x", linestyle="--", alpha=0.25, color="#8b949e")

# Right panel: Cumulative Net, Recognized, and Deferred Revenue across valid sample events
ax2.set_facecolor("#161b22")
x_idx = np.arange(len(valid))
ax2.plot(x_idx, valid["cum_net"], marker="o", linewidth=2.5, color="#58a6ff", label="Cumulative Net ($)")
ax2.plot(x_idx, valid["cum_rec"], marker="s", linewidth=2.2, color="#2ea043", label="Cumulative Recognized ($)")
ax2.plot(x_idx, valid["cum_def"], marker="^", linewidth=2.2, linestyle="--", color="#d29922", label="Cumulative Deferred ($)")
for i, val in enumerate(valid["cum_net"]):
    ax2.annotate(
        f"${val:,.0f}",
        (x_idx[i], val),
        textcoords="offset points",
        xytext=(0, 8),
        ha="center",
        color="#79c0ff",
        fontsize=9,
        fontweight="bold",
    )

ax2.set_xticks(x_idx)
ax2.set_xticklabels([f"{r['event_id']}\n({r['submitted']})" for _, r in valid.iterrows()], color="#c9d1d9", fontsize=8.5)
ax2.set_ylabel("Cumulative Amount ($ USD)", color="#8b949e")
ax2.set_ylim(-20, 400)
ax2.set_title("Valid Sample Events: Cumulative Revenue Trajectory", fontsize=11, fontweight="bold", color="#f0f6fc", pad=10)
ax2.tick_params(colors="#c9d1d9")
ax2.grid(True, linestyle="--", alpha=0.25, color="#8b949e")
ax2.legend(loc="upper left", frameon=True, facecolor="#0d1117", edgecolor="#30363d", fontsize=8.5)

plt.tight_layout(rect=[0, 0, 1, 0.92])
output_path = Path("ledger-visualization.png")
plt.savefig(output_path, dpi=150, facecolor=fig.get_facecolor())
print(f"Generated {output_path}")
