# 超级大乐透开奖号码全量数据

面向日常分析与运算的超级大乐透（体彩大乐透）历史开奖号码数据集。

- **数据来源**：中国体彩网官方开奖历史接口（`gameNo=85`）
- **覆盖范围**：2007-05-30（第 07001 期）至 2026-12-16（第 26144 期），共 **2962 期**
- **文件组织**：按开奖年份拆分为 20 个 CSV（`data/dlt_draws_YYYY.csv`），文件内按期号 / 开奖日期升序（旧 → 新）
- **编码**：UTF-8（无 BOM），换行符 LF
- **完整性**：各年期号连续、无缺号；每期前区 5 个号码互不相同且升序（1–35），后区 2 个号码互不相同且升序（1–12）

## 文件说明

| 文件 | 说明 |
| --- | --- |
| `data/dlt_draws_2007.csv` … `data/dlt_draws_2026.csv` | 按年份分文件的开奖号码，每期一行，表头一致，适合 Excel、pandas、SQL、脚本直接读取 |
| `scripts/update_dlt_data.ps1` | 日常更新脚本（PowerShell 7），从官方接口拉取并按期号增量合并新开奖号码 |

各年份期数：

| 年份 | 期数 | 期号范围 | 年份 | 期数 | 期号范围 |
| --- | --- | --- | --- | --- | --- |
| 2007 | 93 | 07001–07093 | 2017 | 153 | 17001–17153 |
| 2008 | 154 | 08001–08154 | 2018 | 154 | 18001–18154 |
| 2009 | 153 | 09001–09153 | 2019 | 150 | 19001–19150 |
| 2010 | 153 | 10001–10153 | 2020 | 134 | 20001–20134 |
| 2011 | 154 | 11001–11154 | 2021 | 150 | 21001–21150 |
| 2012 | 154 | 12001–12154 | 2022 | 150 | 22001–22150 |
| 2013 | 153 | 13001–13153 | 2023 | 150 | 23001–23150 |
| 2014 | 154 | 14001–14154 | 2024 | 152 | 24001–24152 |
| 2015 | 153 | 15001–15153 | 2025 | 150 | 25001–25150 |
| 2016 | 154 | 16001–16154 | 2026 | 144 | 26001–26144 |

## 字段说明

CSV 表头（所有年份文件相同）：

```text
issue,date,front1,front2,front3,front4,front5,back1,back2
07001,2007-05-30,22,24,29,31,35,4,11
```

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `issue` | 字符串 | 期号，保留前导零（如 `07001` 表示 2007 年第 1 期） |
| `date` | 字符串 | 开奖日期，`YYYY-MM-DD` |
| `front1`–`front5` | 整数 | 前区 5 个号码，升序，取值 1–35 |
| `back1`–`back2` | 整数 | 后区 2 个号码，升序，取值 1–12 |

## 数据校验

- 2962 期，2007–2026 各年期号连续无缺号，期号无重复。
- 每期号码取值范围、个数、去重、升序均通过校验。
- 与官方接口返回的全部 2962 期逐期数值比对一致；与本地《幸运星》软件内置的历史数据也逐期一致。

最新一期（26144 期，2026-12-16）：前区 `11 23 24 26 31`，后区 `06 12`。

## 使用示例

Python（pandas）：

```python
import glob
import pandas as pd

files = sorted(glob.glob("data/dlt_draws_*.csv"))
df = pd.concat([pd.read_csv(f, dtype={"issue": str}) for f in files], ignore_index=True)
df["front_sum"] = df[["front1", "front2", "front3", "front4", "front5"]].sum(axis=1)
df["odd_count"] = df[["front1", "front2", "front3", "front4", "front5"]].apply(
    lambda r: int((r % 2 == 1).sum()), axis=1
)
# 前区号码出现频次
front_freq = pd.concat([df[f"front{i}"] for i in range(1, 6)]).value_counts().sort_index()
# 最近 5 期
print(df.tail(5)[["issue", "date", "front1", "front2", "front3", "front4", "front5", "back1", "back2"]])
```

Python（标准库，无第三方依赖）：

```python
import csv, glob

draws = []
for f in sorted(glob.glob("data/dlt_draws_*.csv")):
    with open(f, encoding="utf-8", newline="") as fp:
        draws.extend(csv.DictReader(fp))
print(len(draws), draws[-1])
```

PowerShell：

```powershell
$draws = Get-ChildItem data/dlt_draws_*.csv | Sort-Object Name | ForEach-Object { Import-Csv $_.FullName }
$draws | Select-Object -Last 5
```

## 日常更新

大乐透每周一、周三、周六开奖。开奖后运行：

```powershell
pwsh scripts/update_dlt_data.ps1
```

脚本会从官方接口拉取全部历史，按期号与本地数据合并（新期号追加、已有期号按官方数据校正），然后按年份重写 `data/dlt_draws_YYYY.csv`，并输出新增 / 变更 / 总期数摘要。重复运行结果不变（幂等）。

## 游戏规则速览

- 前区 1–35 选 5，后区 1–12 选 2；每注基本投注 2 元，可追加 1 元。
- 开奖时间：每周一、周三、周六 21:25（以官方公告为准）。

## 免责声明

彩票开奖为相互独立的随机事件，历史号码、频率、遗漏、冷热等统计结果均不能预测下一期开奖结果，也无法提高中奖概率。本数据集仅用于数学统计分析与学习，不构成任何购彩建议。请理性购彩、量力而行，未成年人不得购买彩票。
