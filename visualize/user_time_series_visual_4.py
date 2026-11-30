import pandas as pd
import matplotlib.pyplot as plt
import numpy as np

# 解决中文
plt.rcParams['font.sans-serif'] = ['SimHei']
plt.rcParams['axes.unicode_minus'] = False

color_pv = "#4472C4"
color_uv = "#ED7D31"

# ---------------------- 读取数据 ----------------------
df_hour = pd.read_csv("../results/4_1_1.csv")
df_weekday = pd.read_csv("../results/4_1_2.csv")
df_pre = pd.read_csv("../results/4_2_1.csv")
df_gap = pd.read_csv("../results/4_3.csv")

col_view = "view_cnt_before_pay"
col_cart = "cart_cnt_before_pay"

stat_view = {
    "mean": df_pre[col_view].mean(),
    "median": df_pre[col_view].median(),
    "q1": df_pre[col_view].quantile(0.25),
    "q3": df_pre[col_view].quantile(0.75)
}
stat_cart = {
    "mean": df_pre[col_cart].mean(),
    "median": df_pre[col_cart].median(),
    "q1": df_pre[col_cart].quantile(0.25),
    "q3": df_pre[col_cart].quantile(0.75)
}

df_gap_plot = df_gap[df_gap["interval_min"] <= 120]

# ---------------------- 画布 ----------------------
fig = plt.figure(figsize=(16, 10), dpi=100)
fig.suptitle("用户时序行为分析看板：日内活跃｜周度活跃｜下单前置行为｜行为间隔", fontsize=15, y=0.98)

# ========== 子图1：左上｜日内PV/UV ==========
ax1 = fig.add_subplot(2,2,1)
ax1.plot(df_hour["hour_of_day"], df_hour["pv"], marker="o", color=color_pv, label="PV(行为次数)", linewidth=2)
ax1.set_xlabel("小时（0~23）")
ax1.set_ylabel("PV（行为总量）", color=color_pv)
ax1.tick_params(axis='y', labelcolor=color_pv)
ax1.set_title("用户日内活跃分布（PV/UV）", fontsize=12)
ax1.set_xticks(np.arange(0,24,2))
ax1.set_xlim(0,23) # 去掉24，避免重复

ax1_twin = ax1.twinx()
ax1_twin.plot(df_hour["hour_of_day"], df_hour["uv"], marker="s", color=color_uv, label="UV(独立用户)", linewidth=2)
ax1_twin.set_ylabel("UV（独立用户数）", color=color_uv)
ax1_twin.tick_params(axis='y', labelcolor=color_uv)
lines1, labels1 = ax1.get_legend_handles_labels()
lines1_twin, labels1_twin = ax1_twin.get_legend_handles_labels()
ax1.legend(lines1 + lines1_twin, labels1 + labels1_twin, loc="upper left")
ax1.grid(alpha=0.3)

# ========== 子图2：右上｜周度PV/UV ==========
ax2 = fig.add_subplot(2,2,2)
ax2.plot(df_weekday["week_day_num"], df_weekday["pv"], marker="o", color=color_pv, label="PV(行为次数)", linewidth=2)
ax2.set_xlabel("星期")
ax2.set_ylabel("PV（行为总量）", color=color_pv)
ax2.tick_params(axis='y', labelcolor=color_pv)
ax2.set_xticks([1,2,3,4,5,6,7])
ax2.set_xticklabels(["周日","周一","周二","周三","周四","周五","周六"])
ax2.set_title("用户周度活跃分布（PV/UV）", fontsize=12)

ax2_twin = ax2.twinx()
ax2_twin.plot(df_weekday["week_day_num"], df_weekday["uv"], marker="s", color=color_uv, label="UV(独立用户)", linewidth=2)
ax2_twin.set_ylabel("UV（独立用户数）", color=color_uv)
ax2_twin.tick_params(axis='y', labelcolor=color_uv)
lines2, labels2 = ax2.get_legend_handles_labels()
lines2_twin, labels2_twin = ax2_twin.get_legend_handles_labels()
ax2.legend(lines2 + lines2_twin, labels2 + labels2_twin, loc="upper left")
ax2.grid(alpha=0.3)

# ========== 子图3：左下｜箱线图，移除图上标注，右侧放统计文本 ==========
ax3 = fig.add_subplot(2,2,3)
box_data = [df_pre[col_view].dropna(), df_pre[col_cart].dropna()]
bp = ax3.boxplot(box_data, labels=["下单前浏览次数","下单前加购次数"], patch_artist=True)
for patch, c in zip(bp['boxes'], ["#8899dd","#ffaa77"]):
    patch.set_facecolor(c)
ax3.set_title("成交用户下单前置行为分布", fontsize=12)
ax3.set_ylabel("次数")
ax3.grid(alpha=0.3, axis="y")

# 构造统计文本，放在箱线图右侧
text_info = (
    "【统计指标】\n"
    f"浏览：Q1={stat_view['q1']:.2f} | 中位数={stat_view['median']:.2f} | 均值={stat_view['mean']:.2f} | Q3={stat_view['q3']:.2f}\n"
    f"加购：Q1={stat_cart['q1']:.2f} | 中位数={stat_cart['median']:.2f} | 均值={stat_cart['mean']:.2f} | Q3={stat_cart['q3']:.2f}"
)
ax3.text(1.85, ax3.get_ylim()[1] * 0.9, text_info, fontsize=9, va="top",
         bbox=dict(facecolor='white', alpha=0.7, edgecolor='gray'))

# ========== 子图4：右下｜直方图：只标注高值柱子 ==========
ax4 = fig.add_subplot(2,2,4)
counts, bins, patches = ax4.hist(df_gap_plot["interval_min"], bins=40, color="#b886b8", edgecolor="white", alpha=0.7)
ax4.set_xlabel("两次相邻行为间隔（分钟）")
ax4.set_ylabel("行为对数量")
ax4.set_title("用户连续行为时间间隔分布", fontsize=12)
ax4.grid(alpha=0.3, axis="y")
ax4.set_xlim(0, 40)

threshold = 1000
for cnt, patch in zip(counts, patches):
    height = patch.get_height()
    if height > threshold:
        ax4.text(patch.get_x() + patch.get_width() / 2, height, f"{int(cnt)}", ha="center", va="bottom", fontsize=8)

plt.tight_layout(rect=[0,0,1,0.96])
plt.savefig("user_behavior_dashboard.png", dpi=300, bbox_inches="tight")
print("✅ 图片已保存")
plt.show()
