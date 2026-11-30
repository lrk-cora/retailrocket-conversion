import matplotlib
matplotlib.use("Agg")
import pandas as pd
import matplotlib.pyplot as plt
from pathlib import Path

# py 文件在 visualize 文件夹，csv 和图片在上级 results 文件夹
base = Path(__file__).resolve().parents[1] / "results"
file_1 = base / "2_1.csv"   # 问题1 流量
file_2 = base / "2_2.csv"   # 问题2 浏览→下单、加购→下单，含高浏览低转化标记
file_3 = base / "2_3.csv"   # 问题3 加购意愿与下单意愿

plt.rcParams["font.sans-serif"] = ["SimHei"]
plt.rcParams["axes.unicode_minus"] = False

df1 = pd.read_csv(file_1)
df1_top10 = df1.sort_values("PV_浏览量", ascending=False).head(10)

df2 = pd.read_csv(file_2)
df2_plot = df2[df2["view_uv"] >= 1000].copy()
global_view_order = float(df2["global_view_order_rate"].iloc[0])
low_convert = df2_plot["is_high_view_low_convert"].eq("是")

df3 = pd.read_csv(file_3)
df3_plot = df3[df3["view_uv"] >= 1000].copy()
df3_plot = df3_plot.sort_values("view_to_addcart_rate", ascending=False).reset_index(drop=True)

fig = plt.figure(figsize=(22, 7))

# 问题1：Top10 类目流量
ax1 = fig.add_subplot(1, 3, 1)
y_pos = list(range(len(df1_top10)))
width = 0.25
ax1.barh([y - width for y in y_pos], df1_top10["PV_浏览量"], height=width, label="PV浏览量", color="#4472C4")
ax1.barh(y_pos, df1_top10["add_cart_cnt_加购量"], height=width, label="加购量", color="#ED7D31")
ax1.barh([y + width for y in y_pos], df1_top10["order_cnt_成交订单量"], height=width, label="成交订单量", color="#A5A5A5")
ax1.set_yticks(y_pos)
ax1.set_yticklabels(df1_top10["一级类目ID"])
ax1.invert_yaxis()
ax1.set_xlabel("数量")
ax1.set_ylabel("一级类目ID")
ax1.set_title("问题1：Top10一级类目流量分布")
ax1.legend(fontsize=8)

# 问题2：浏览人数与浏览→下单。红色点是高浏览低转化。
ax2 = fig.add_subplot(1, 3, 2)
other = df2_plot.loc[~low_convert]
flagged = df2_plot.loc[low_convert]
ax2.scatter(other["view_uv"], other["view_to_order_rate"], s=other["order_uv"] / 8, alpha=0.7, c="#2E86AB", label="其他类目")
ax2.scatter(flagged["view_uv"], flagged["view_to_order_rate"], s=flagged["order_uv"] / 8, alpha=0.85, c="#C00000", label="高浏览低转化")
ax2.axhline(y=global_view_order, linestyle="--", color="red", label=f"大盘浏览下单转化率={global_view_order}")
for _, row in df2_plot.iterrows():
    ax2.text(row["view_uv"], row["view_to_order_rate"], str(int(row["一级类目ID"])), fontsize=7)
ax2.set_xlabel("浏览用户数 view_uv")
ax2.set_ylabel("浏览→下单转化率 view_to_order_rate")
ax2.set_title("问题2：浏览UV-转化率气泡图")
ax2.legend(fontsize=8)

# 问题3：加购意愿与下单意愿。图中只保留浏览人数不少于 1000 的类目。
ax3 = fig.add_subplot(1, 3, 3)
x = list(range(len(df3_plot)))
line1 = ax3.plot(x, df3_plot["view_to_addcart_rate"], marker="o", label="浏览→加购转化率(加购意愿)", color="#0070C0")
ax3.set_xticks(x)
ax3.set_xticklabels(df3_plot["一级类目ID"].astype(int), rotation=45, fontsize=8)
ax3.set_ylabel("转化率", color="#0070C0")

ax3_twin = ax3.twinx()
line2 = ax3_twin.plot(x, df3_plot["view_to_order_rate"], marker="s", label="浏览→下单转化率(下单意愿)", color="#C00000")
ax3_twin.set_ylabel("转化率", color="#C00000")

lines = line1 + line2
labels = [line.get_label() for line in lines]
ax3.legend(lines, labels, loc="upper right", fontsize=8)
ax3.set_title("问题3：加购意愿与下单意愿同步对比")

plt.tight_layout()
out = base / "2.png"
fig.savefig(out, dpi=150, bbox_inches="tight")
print(out)
