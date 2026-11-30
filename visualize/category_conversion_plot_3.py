import plotly.graph_objects as go
from plotly.subplots import make_subplots
from pathlib import Path

# 问题 1–3 的查询结果。占全部浏览的比例由次数计算，避免把 0.0319 写成 0.3191。
offline_view = 850097
onsale_view = 1291908
all_view = 26664312
unmatched_view = all_view - offline_view - onsale_view

# 问题 2：同一人、同一商品、同一状态，且发生在该状态下第一次浏览之后。
bar_df = {
    "status": ["下架商品", "在售商品"],
    "view_to_addcart": [0.0037, 0.0385],
    "view_to_order": [0.0017, 0.0158],
}

# 问题 3：下架加购（用户+商品）及其后的同商品订单。
q3_labels = ["下架加购", "之后买到同商品", "其中重新上架后下单", "下架状态下的订单"]
q3_values = [3545, 1213, 16, 1355]

fig = make_subplots(
    rows=1,
    cols=3,
    column_widths=[0.34, 0.36, 0.30],
    specs=[[{"type": "pie"}, {"type": "bar"}, {"type": "bar"}]],
    subplot_titles=[
        "全部浏览中的可售状态",
        "同一商品的浏览后转化率",
        "下架加购与下单",
    ],
)

fig.add_trace(
    go.Pie(
        labels=["下架商品", "在售商品", "未匹配快照"],
        values=[offline_view, onsale_view, unmatched_view],
        text=[
            f"下架商品<br>{offline_view}<br>{offline_view / all_view:.2%}",
            f"在售商品<br>{onsale_view}<br>{onsale_view / all_view:.2%}",
            f"未匹配快照<br>{unmatched_view}<br>{unmatched_view / all_view:.2%}",
        ],
        textinfo="text",
        textposition="inside",
        hole=0.45,
        marker={"colors": ["#EF553B", "#636EFA", "#D0D0D0"]},
        sort=False,
        hoverinfo="text",
        showlegend=True,
    ),
    row=1,
    col=1,
)

fig.add_trace(
    go.Bar(
        x=bar_df["status"],
        y=bar_df["view_to_addcart"],
        name="浏览→加购",
        marker_color="#34a853",
        text=[f"{v:.2%}" for v in bar_df["view_to_addcart"]],
        textposition="outside",
    ),
    row=1,
    col=2,
)
fig.add_trace(
    go.Bar(
        x=bar_df["status"],
        y=bar_df["view_to_order"],
        name="浏览→下单",
        marker_color="#ea4335",
        text=[f"{v:.2%}" for v in bar_df["view_to_order"]],
        textposition="outside",
    ),
    row=1,
    col=2,
)

fig.add_trace(
    go.Bar(
        x=q3_labels,
        y=q3_values,
        name="用户-商品或订单数",
        marker_color="#7F7F7F",
        text=q3_values,
        textposition="outside",
        showlegend=False,
    ),
    row=1,
    col=3,
)

fig.update_yaxes(title_text="转化率", tickformat=".2%", row=1, col=2, range=[0, 0.05])
fig.update_yaxes(title_text="数量", row=1, col=3, range=[0, 4200])
fig.update_xaxes(tickangle=-25, row=1, col=3)

fig.update_layout(
    width=1400,
    height=560,
    title_text="商品可售状态对流量与转化的影响",
    barmode="group",
    legend=dict(orientation="h", yanchor="bottom", y=-0.28),
    margin=dict(b=90, t=80),
)

out = Path(__file__).resolve().parents[1] / "results" / "3.png"
fig.write_image(out, width=1400, height=560, scale=2)
print(out)
