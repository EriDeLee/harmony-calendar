# 日历 · harmony-calendar

HarmonyOS NEXT 日历 + 待办应用，ArkTS 编写，iOS 风格 UI，支持深色模式与两款桌面万能卡片（月历 / 今日待办）。

Bundle `com.lee.calendar` · 当前版本 1.2.1

## 截图

| 主界面（浅色） | 主界面（深色） |
| :---: | :---: |
| ![主界面浅色](screenshots/app-light.png) | ![主界面深色](screenshots/app-dark.png) |

## 功能

- 月视图网格，有日程的日期标红点，「今天」一键回到当日，`‹` `›` 翻月
- 底部输入栏快速添加，新建默认为全天日程
- 点按条目打开编辑面板，改标题、用 `TimePicker` 配时间、就地删除
- 点圆圈切换完成态，完成后加删除线并沉到列表底部
- 左滑条目删除
- 跟随系统深色模式，状态栏前景色同步反转

当天列表排序规则：未完成优先，同组内全天在前，有时间的按时间升序。

## 万能卡片

| 卡片 | name | 默认规格 | 支持规格 | 定时刷新 |
| --- | --- | --- | --- | --- |
| 日历 | `CalendarWidget` | 2×4 | 2×4、4×4 | 每日 00:01 |
| 今日待办 | `TodoWidget` | 2×2 | 2×2、2×4、4×4 | 每日 00:01 |

点卡片上的日期会拉起应用并直接跳到该日。日程增删后应用会主动把新数据推送到所有已添加的卡片。

## 架构

应用跑在**两个互不共享内存的进程**里：

- 主 UI 进程 —— `EntryAbility`（`UIAbility`）
- 卡片提供方进程 —— `CalendarFormAbility`（`FormExtensionAbility`）

两者只通过磁盘上的 `preferences` 文件通信：

| 文件 | key | 内容 |
| --- | --- | --- |
| `calendar_events` | `events` | 全部日程的 JSON 数组，唯一数据源 |
| `widget_form_ids` | `map` | `formId → formName`，供主进程定位要刷新的卡片 |

因为 `preferences` 按进程缓存，**每次跨进程读取都先 `removePreferencesFromCache`**，否则会读到本进程的旧缓存。

写入 → 刷卡片：`EventStore.add/remove` 落盘 → `refreshAllWidgets` 读登记表 → `WidgetData` 重建数据 → `formProvider.updateForm` 逐个推送。登记表为空时退化为 `reloadAllForms`，用于恢复被清数据抹掉的登记表。

卡片 → 应用：卡片 `postCardAction` 发 router 事件 → `EntryAbility.handleWidgetRoute` 解析 `want.parameters.params`（是 JSON 字符串，不是对象）→ 写入 `AppStorage` 的 `widgetTargetDate` → `Index` 通过 `@StorageLink` + `@Watch` 跳转并清 key。

## 构建

环境要求：

- HarmonyOS `command-line-tools`，`hvigorw` 在 PATH 上
- JRE 17+
- 目标 SDK `6.1.0(23)`，兼容 SDK `6.0.2(22)`，即最低支持 API 22 的设备

```bash
ohpm run build      # hvigorw assembleHap --no-daemon
ohpm run lint       # codelinter -c code-linter.json5 -p default --exit-on error .
```

产物在 `entry/build/default/outputs/default/entry-default-unsigned.hap`。

仓库不含签名配置和证书，需要自备。用 SDK 自带的 `hap-sign-tool.jar` 签名后安装：

```bash
hdc install -r <signed.hap>
```

干净构建约 5 秒。注意 `@CompileArkTS` 任务行的报错。项目没有测试。

## 项目结构

```
entry/src/main/ets/
├── entryability/EntryAbility.ts          UIAbility，深链入口 + 状态栏配色
├── entryformability/CalendarFormAbility.ets   卡片生命周期与数据推送
├── pages/Index.ets                       主界面
├── utils/DateUtil.ets                    唯一做日历数学的地方
├── viewmodel/EventStore.ets              日程 CRUD，preferences 持久化
└── widget/
    ├── FormIdStore.ets                   formId → formName 登记表
    ├── WidgetData.ets                    构建卡片数据
    ├── WidgetTypes.ets                   跨进程共享的数据形状与常量
    ├── WidgetUpdater.ets                 向所有卡片推送更新
    └── pages/{CalendarCard,TodoCard}.ets 受限 ArkTS 卡片 UI
```

日期在各处统一用 `yyyy-MM-dd` 字符串传递。

## 开发注意

两个卡片页面编译进独立的**受限 ArkTS** bundle（`ets/widgets.abc`），有额外约束：

- `widget/WidgetTypes.ets` 不能 import 任何 `@kit.*` 模块，它同时被特权侧和受限侧引用
- 卡片收到的数据是经 IPC 传来的**纯 JS 对象，不是类实例**，只能读字段，不能调方法
- `WidgetTypes.ets` 里的 `FORM_NAME_CALENDAR` / `FORM_NAME_TODO` 必须与 `form_config.json` 的 `name` 完全一致，提供方靠这两个字符串区分日历还是待办
- `CalendarCard.ets` 把单元格渲染状态编进了 `ForEach` 的 key（如 `${wIdx}-${idx}-${isToday?1:0}-${hasEvent?1:0}`）。`ForEach` 按 key 复用节点，key 里不带状态，红点在增删日程后不会刷新

## 已知限制

- `FormIdStore` 的写串行化只在单进程内生效，主进程与卡片进程并发改登记表仍可能丢条目
- 卡片刷新用到 `formProvider.reloadAllForms`（API 22 起提供），API 21 及更低版本的设备装不上
- 新建日程只能是全天，配时间要进编辑面板二次操作
