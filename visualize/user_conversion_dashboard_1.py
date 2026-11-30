import plotly.graph_objects as go
from plotly.subplots import make_subplots
from pathlib import Path
import pandas as pd

# 转化率与 01 查询一致：同一批人的条件比例，不是相邻两层人数直接相除。
# 浏览→加购 0.0245，浏览→下单 0.0080，加购→下单 0.2804。
view_uv, cart_uv, pay_uv = 1404179, 37722, 11719
view2cart_rate, cart2pay_rate = 0.0245, 0.2804

# ---------------------- 数据 ----------------------
funnel_df = pd.DataFrame({
    "stage": ["View Uv", "Cart Uv", "Pay Uv"],
    "uv": [view_uv, cart_uv, pay_uv],
    "text": [
        f"View Uv<br>{view_uv}",
        f"Cart Uv<br>{cart_uv}<br>转化：{view2cart_rate:.2%}",
        f"Pay Uv<br>{pay_uv}<br>转化：{cart2pay_rate:.2%}"
    ]
})

user_df = pd.DataFrame({
    "user_type": [
        "纯浏览用户",
        "有加购但未下单用户",
        "成功下单用户"
    ],
    "user_count": [1368715, 27146, 11719],
    "text_label": [
        "纯浏览用户<br>1368715<br>97.24%",
        "有加购但未下单用户<br>27146<br>1.93%",
        "成功下单用户<br>11719<br>0.83%"
    ]
})

# ---------------------- 双子图 ----------------------
fig = make_subplots(
    rows=1, cols=2,
    column_widths=[0.5,0.5],
    specs=[
        [{"type": "funnel"}, {"type": "pie"}]
    ],
    subplot_titles=["流量转化漏斗","用户类型分布"]
)

# 漏斗：showlegend=False 关键！不再生成 trace0 图例
fig.add_trace(
    go.Funnel(
        y=funnel_df["stage"],
        x=funnel_df["uv"],
        text=funnel_df["text"],
        textinfo="text",
        marker={"color": ["#636EFA", "#EF553B", "#00CC96"]},
        showlegend=False
    ),
    row=1, col=1
)

# 环形饼图
fig.add_trace(
    go.Pie(
        labels=user_df["user_type"],
        values=user_df["user_count"],
        text=user_df["text_label"],
        textinfo="text",
        textposition="inside",  # 文字放在扇区内部，不再挤在上方
        hole=0.4,
        marker={"colors": ["#636EFA", "#EF553B", "#00CC96"]},
        sort=False,
        hoverinfo="text",       # hover只显示我们自定义text，取消自动追加数字
        showlegend=True
    ),
    row=1, col=2
)

fig.update_layout(
    width=1200,
    height=550,
    title_text="电商流量转化分析看板"
)

out = Path(__file__).resolve().parents[1] / "results" / "1.png"
fig.write_image(out, width=1200, height=550, scale=2)
