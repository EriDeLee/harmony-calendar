import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { CalendarEvent, EventStore } from '../viewmodel/EventStore';
import { DateUtil, DayCell } from '../utils/DateUtil';

/** iOS 风格调色板（systemRed 强调色 + 分组灰背景） */
class Palette {
  static readonly bg: string = '#F2F2F7';        // systemGroupedBackground
  static readonly card: string = '#FFFFFF';
  static readonly accent: string = '#FF3B30';     // systemRed
  static readonly label: string = '#1C1C1E';      // label
  static readonly secondary: string = '#8E8E93';  // secondaryLabel
  static readonly tertiary: string = '#C7C7CC';   // tertiaryLabel
  static readonly separator: string = '#E5E5EA';
  static readonly field: string = '#EFEFF4';
}

@Entry
@Component
struct Index {
  private store: EventStore = EventStore.getInstance();
  private today: Date = new Date();
  private todayStr: string = DateUtil.format(
    this.today.getFullYear(), this.today.getMonth(), this.today.getDate());

  @State year: number = this.today.getFullYear();
  @State month: number = this.today.getMonth(); // 0-11
  @State selectedDate: string = this.todayStr;
  @State cells: DayCell[] = [];
  @State markedDates: Set<string> = new Set();
  @State dayEvents: CalendarEvent[] = [];
  @State inputText: string = '';
  @State topInset: number = 0;
  @State bottomInset: number = 0;

  async aboutToAppear(): Promise<void> {
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    await this.loadSafeAreaInsets(ctx);
    await this.store.init(ctx);
    this.refreshMonth();
    this.refreshDayEvents();
  }

  /** 读取状态栏 / 手势导航条高度，用于全面屏安全区避让 */
  async loadSafeAreaInsets(ctx: common.UIAbilityContext): Promise<void> {
    try {
      const win = await window.getLastWindow(ctx);
      const sysArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      this.topInset = px2vp(sysArea.topRect.height);
      const indArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      this.bottomInset = px2vp(indArea.bottomRect.height);
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(0x0000, 'Index', 'getWindowAvoidArea failed: %{public}d %{public}s', err.code, err.message);
    }
  }

  refreshMonth(): void {
    this.cells = DateUtil.buildMonth(this.year, this.month);
    this.markedDates = this.store.getMarkedDates();
  }

  refreshDayEvents(): void {
    this.dayEvents = this.store.getByDate(this.selectedDate);
  }

  changeMonth(delta: number): void {
    let m: number = this.month + delta;
    let y: number = this.year;
    if (m < 0) {
      m = 11;
      y -= 1;
    } else if (m > 11) {
      m = 0;
      y += 1;
    }
    this.month = m;
    this.year = y;
    this.refreshMonth();
  }

  /** 回到今天所在月份并选中今天 */
  goToday(): void {
    this.year = this.today.getFullYear();
    this.month = this.today.getMonth();
    this.selectedDate = this.todayStr;
    this.refreshMonth();
    this.refreshDayEvents();
  }

  async addEvent(): Promise<void> {
    const title: string = this.inputText.trim();
    if (title.length === 0) {
      try {
        this.getUIContext().getPromptAction().showToast({ message: '请输入日程内容' });
      } catch (e) {
        const err = e as BusinessError;
        hilog.error(0x0000, 'Index', 'showToast failed: %{public}d %{public}s', err.code, err.message);
      }
      return;
    }
    await this.store.add(this.selectedDate, title);
    this.inputText = '';
    this.refreshMonth();
    this.refreshDayEvents();
  }

  async deleteEvent(item: CalendarEvent): Promise<void> {
    await this.store.remove(item.id);
    this.refreshMonth();
    this.refreshDayEvents();
  }

  /** 把格子按 7 个一行切分 */
  weekRows(): DayCell[][] {
    const rows: DayCell[][] = [];
    const total: DayCell[] = this.cells.slice();
    while (total.length % 7 !== 0) {
      total.push(new DayCell(0, ''));
    }
    for (let i = 0; i < total.length; i += 7) {
      rows.push(total.slice(i, i + 7));
    }
    return rows;
  }

  dayTextColor(cell: DayCell): string {
    if (cell.dateStr === this.selectedDate) {
      return cell.dateStr === this.todayStr ? '#FFFFFF' : Palette.label;
    }
    if (cell.dateStr === this.todayStr) {
      return Palette.accent;
    }
    return Palette.label;
  }

  // ───────────────────────── 顶部大标题 ─────────────────────────
  @Builder
  NavButton(symbol: string, action: () => void) {
    Text(symbol)
      .fontSize(22)
      .fontWeight(FontWeight.Medium)
      .fontColor(Palette.accent)
      .width(40)
      .height(40)
      .textAlign(TextAlign.Center)
      .borderRadius(20)
      .backgroundColor(Palette.card)
      .onClick(action)
  }

  @Builder
  Header() {
    Row() {
      Column() {
        Text(`${this.year}`)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(Palette.accent)
        Text(DateUtil.MONTH_NAMES[this.month])
          .fontSize(34)
          .fontWeight(FontWeight.Bold)
          .fontColor(Palette.label)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Row({ space: 10 }) {
        this.TodayButton()
        this.NavButton('‹', () => this.changeMonth(-1))
        this.NavButton('›', () => this.changeMonth(1))
      }
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 12 + this.topInset, bottom: 12 })
  }

  // 把 “今天” 文字按钮做成胶囊（覆盖 NavButton 的圆形版本以兼容多字符）
  @Builder
  TodayButton() {
    Text('今天')
      .fontSize(15)
      .fontWeight(FontWeight.Medium)
      .fontColor(Palette.accent)
      .height(40)
      .padding({ left: 14, right: 14 })
      .borderRadius(20)
      .backgroundColor(Palette.card)
      .onClick(() => this.goToday())
  }

  // ───────────────────────── 日历卡片 ─────────────────────────
  @Builder
  WeekTitles() {
    Row() {
      ForEach(DateUtil.WEEK_TITLES, (title: string, idx: number) => {
        Text(title)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(idx === 0 || idx === 6 ? Palette.secondary : Palette.secondary)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
      })
    }
    .width('100%')
    .margin({ bottom: 6 })
  }

  @Builder
  DayItem(cell: DayCell) {
    Column() {
      if (cell.day > 0) {
        Stack() {
          Text(`${cell.day}`)
            .fontSize(17)
            .fontColor(this.dayTextColor(cell))
            .fontWeight(cell.dateStr === this.todayStr ? FontWeight.Bold : FontWeight.Normal)
        }
        .width(36)
        .height(36)
        .borderRadius(18)
        .backgroundColor(cell.dateStr === this.selectedDate ? Palette.accent : Color.Transparent)
        .alignContent(Alignment.Center)
        .animation({ duration: 150, curve: Curve.EaseOut })

        // 事件标记点（始终占位以保持纵向对齐）
        Circle({ width: 5, height: 5 })
          .fill(this.markedDates.has(cell.dateStr)
            ? (cell.dateStr === this.selectedDate ? '#FFFFFF' : Palette.accent)
            : Color.Transparent)
          .margin({ top: 3 })
      }
    }
    .layoutWeight(1)
    .height(48)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      if (cell.day > 0) {
        this.selectedDate = cell.dateStr;
        this.refreshDayEvents();
      }
    })
  }

  @Builder
  CalendarCard() {
    Column() {
      this.WeekTitles()
      ForEach(this.weekRows(), (week: DayCell[], wIdx: number) => {
        Row() {
          ForEach(week, (cell: DayCell, dIdx: number) => {
            this.DayItem(cell)
          })
        }
        .width('100%')
      })
    }
    .width('100%')
    .padding(12)
    .backgroundColor(Palette.card)
    .borderRadius(20)
    .shadow({ radius: 16, color: '#14000000', offsetX: 0, offsetY: 4 })
  }

  // ───────────────────────── 日程列表 ─────────────────────────
  @Builder
  DeleteAction(item: CalendarEvent) {
    Column() {
      Text('删除')
        .fontSize(15)
        .fontColor('#FFFFFF')
    }
    .width(76)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor(Palette.accent)
    .onClick(() => this.deleteEvent(item))
  }

  @Builder
  EmptyState() {
    Column() {
      Circle({ width: 48, height: 48 })
        .fill('#F2F2F7')
        .margin({ bottom: 12 })
      Text('暂无日程')
        .fontSize(15)
        .fontColor(Palette.secondary)
      Text('点击下方输入框添加')
        .fontSize(13)
        .fontColor(Palette.tertiary)
        .margin({ top: 4 })
    }
    .width('100%')
    .padding({ top: 44, bottom: 44 })
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  EventList() {
    Column() {
      // 区域标题
      Text(`${DateUtil.label(this.selectedDate)} 的日程`)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(Palette.label)
        .width('100%')
        .margin({ top: 22, bottom: 12 })

      if (this.dayEvents.length === 0) {
        Column() {
          this.EmptyState()
        }
        .width('100%')
        .backgroundColor(Palette.card)
        .borderRadius(16)
      } else {
        List() {
          ForEach(this.dayEvents, (item: CalendarEvent, idx: number) => {
            ListItem() {
              Row() {
                Circle({ width: 9, height: 9 }).fill(Palette.accent)
                Text(item.title)
                  .fontSize(16)
                  .fontColor(Palette.label)
                  .layoutWeight(1)
                  .margin({ left: 12 })
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 15, bottom: 15 })
              .backgroundColor(Palette.card)
            }
            .swipeAction({ end: this.DeleteAction(item) })
          }, (item: CalendarEvent) => item.id)
        }
        .width('100%')
        .borderRadius(16)
        .clip(true)
        .backgroundColor(Palette.card)
        .divider({ strokeWidth: 0.5, color: Palette.separator, startMargin: 37, endMargin: 0 })
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
  }

  // ───────────────────────── 底部输入栏 ─────────────────────────
  @Builder
  InputBar() {
    Row({ space: 10 }) {
      TextInput({ text: this.inputText, placeholder: '添加日程…' })
        .layoutWeight(1)
        .height(42)
        .fontSize(16)
        .padding({ left: 16, right: 16 })
        .backgroundColor(Palette.field)
        .borderRadius(21)
        .placeholderColor(Palette.secondary)
        .caretColor(Palette.accent)
        .onChange((v: string) => this.inputText = v)
        .onSubmit(() => this.addEvent())

      Button() {
        Text('+')
          .fontSize(26)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
      }
      .width(42)
      .height(42)
      .backgroundColor(Palette.accent)
      .borderRadius(21)
      .onClick(() => this.addEvent())
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 10, bottom: 10 + this.bottomInset })
    .backgroundColor(Palette.card)
    .border({ width: { top: 0.5 }, color: Palette.separator })
  }

  build() {
    Column() {
      this.Header()
      Column() {
        this.CalendarCard()
        this.EventList()
      }
      .layoutWeight(1)
      .width('100%')
      .padding({ left: 16, right: 16 })

      this.InputBar()
    }
    .width('100%')
    .height('100%')
    .expandSafeArea()
    .backgroundColor(Palette.bg)
  }
}
