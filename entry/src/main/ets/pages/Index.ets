import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { CalendarEvent, EventStore } from '../viewmodel/EventStore';
import { DateUtil, DayCell } from '../utils/DateUtil';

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

  dayColor(cell: DayCell): string {
    if (cell.dateStr === this.selectedDate) {
      return '#FFFFFF';
    }
    if (cell.dateStr === this.todayStr) {
      return '#5B7FFF';
    }
    return '#333333';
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

  @Builder
  Header() {
    Row() {
      Text('‹')
        .fontSize(28)
        .fontColor('#FFFFFF')
        .width(44)
        .height(44)
        .textAlign(TextAlign.Center)
        .onClick(() => this.changeMonth(-1))

      Text(`${this.year} 年 ${DateUtil.MONTH_NAMES[this.month]}`)
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor('#FFFFFF')
        .layoutWeight(1)
        .textAlign(TextAlign.Center)

      Text('›')
        .fontSize(28)
        .fontColor('#FFFFFF')
        .width(44)
        .height(44)
        .textAlign(TextAlign.Center)
        .onClick(() => this.changeMonth(1))
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 16 + this.topInset, bottom: 16 })
    .linearGradient({
      angle: 135,
      colors: [['#5B7FFF', 0], ['#7B5BFF', 1]]
    })
  }

  @Builder
  WeekTitles() {
    Row() {
      ForEach(DateUtil.WEEK_TITLES, (title: string, idx: number) => {
        Text(title)
          .fontSize(14)
          .fontColor(idx === 0 || idx === 6 ? '#FF6B6B' : '#888888')
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
      })
    }
    .width('100%')
    .padding({ top: 12, bottom: 8 })
  }

  @Builder
  DayItem(cell: DayCell) {
    Stack() {
      if (cell.day > 0) {
        Column() {
          Text(`${cell.day}`)
            .fontSize(16)
            .fontColor(this.dayColor(cell))
            .fontWeight(cell.dateStr === this.todayStr ? FontWeight.Bold : FontWeight.Normal)
        }
        .width(40)
        .height(40)
        .borderRadius(20)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(cell.dateStr === this.selectedDate ? '#5B7FFF' : Color.Transparent)
        .onClick(() => {
          this.selectedDate = cell.dateStr;
          this.refreshDayEvents();
        })

        if (this.markedDates.has(cell.dateStr) && cell.dateStr !== this.selectedDate) {
          Circle({ width: 5, height: 5 })
            .fill('#FF6B6B')
            .offset({ y: 14 })
        }
      }
    }
    .layoutWeight(1)
    .height(48)
    .alignContent(Alignment.Center)
  }

  @Builder
  CalendarGrid() {
    Column() {
      ForEach(this.weekRows(), (week: DayCell[], wIdx: number) => {
        Row() {
          ForEach(week, (cell: DayCell, dIdx: number) => {
            this.DayItem(cell)
          })
        }
        .width('100%')
      })
    }
    .padding({ left: 8, right: 8 })
  }

  @Builder
  EventPanel() {
    Column() {
      Text(`${this.selectedDate} 的日程`)
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor('#333333')
        .width('100%')

      Row() {
        TextInput({ text: this.inputText, placeholder: '添加日程…' })
          .layoutWeight(1)
          .height(44)
          .backgroundColor('#F2F3F7')
          .borderRadius(10)
          .onChange((v: string) => this.inputText = v)

        Button('添加')
          .height(44)
          .margin({ left: 8 })
          .backgroundColor('#5B7FFF')
          .onClick(() => this.addEvent())
      }
      .width('100%')
      .margin({ top: 12, bottom: 8 })

      if (this.dayEvents.length === 0) {
        Text('暂无日程')
          .fontSize(14)
          .fontColor('#AAAAAA')
          .margin({ top: 24 })
      } else {
        List({ space: 8 }) {
          ForEach(this.dayEvents, (item: CalendarEvent) => {
            ListItem() {
              Row() {
                Circle({ width: 8, height: 8 }).fill('#5B7FFF')
                Text(item.title)
                  .fontSize(15)
                  .fontColor('#333333')
                  .layoutWeight(1)
                  .margin({ left: 10 })
                Text('删除')
                  .fontSize(14)
                  .fontColor('#FF6B6B')
                  .onClick(async () => {
                    await this.store.remove(item.id);
                    this.refreshMonth();
                    this.refreshDayEvents();
                  })
              }
              .width('100%')
              .padding(14)
              .backgroundColor('#FFFFFF')
              .borderRadius(12)
            }
          }, (item: CalendarEvent) => item.id)
        }
        .layoutWeight(1)
        .width('100%')
        .margin({ top: 8 })
      }
    }
    .width('100%')
    .layoutWeight(1)
    .padding({ left: 16, right: 16, top: 16, bottom: 16 + this.bottomInset })
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Column() {
      this.Header()
      Column() {
        this.WeekTitles()
        this.CalendarGrid()
      }
      .width('100%')
      .backgroundColor('#FFFFFF')

      Divider().color('#EEEEEE')
      this.EventPanel()
    }
    .width('100%')
    .height('100%')
    .expandSafeArea()
    .backgroundColor('#F2F3F7')
  }
}
