import { DayVM } from '../WidgetTypes';

let storage = new LocalStorage();

/** 日历卡片 UI：iOS 风格整月网格，今天红色实心圈、有日程的日期下方标点 */
@Entry(storage)
@Component
struct CalendarCard {
  @LocalStorageProp('year') year: string = '';
  @LocalStorageProp('monthLabel') monthLabel: string = '';
  @LocalStorageProp('dateLabel') dateLabel: string = '';
  @LocalStorageProp('todayDate') todayDate: string = '';
  @LocalStorageProp('weekTitles') weekTitles: string[] = [];
  @LocalStorageProp('weeks') weeks: DayVM[][] = [];

  readonly accent: Resource = $r('app.color.harmony_accent');
  readonly label: Resource = $r('app.color.harmony_label');
  readonly secondary: Resource = $r('app.color.harmony_secondary');
  readonly card: Resource = $r('app.color.harmony_card');

  /** router 事件深链到指定日期，应用侧 EntryAbility 解析 targetDate 并选中该天 */
  private openDate(date: string): void {
    if (!date) {
      return;
    }
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: { targetDate: date }
    });
  }

  build() {
    Column() {
      // 头部：月份 + 年份 / 今日
      Row() {
        Column() {
          Text(this.monthLabel)
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.label)
          Text(this.year)
            .fontSize(11)
            .fontColor(this.secondary)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text(this.dateLabel)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.accent)
      }
      .width('100%')
      .margin({ bottom: 3 })
      .onClick(() => this.openDate(this.todayDate))

      // 星期标题
      Row() {
        ForEach(this.weekTitles, (t: string) => {
          Text(t)
            .fontSize(10)
            .fontColor(this.secondary)
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
        }, (t: string, idx: number) => idx.toString())
      }
      .width('100%')
      .margin({ bottom: 1 })

      // 日期网格
      ForEach(this.weeks, (week: DayVM[], wIdx: number) => {
        Row() {
          ForEach(week, (cell: DayVM) => {
            // 数字 + 圆点作为一个紧凑整体在行内垂直居中；cell 高度跟随行高(100%)，
            // 块整体居中后即使行很矮，溢出也是对称的极小量，不会像独立子元素那样被整段挤进下一行
            Column({ space: 0 }) {
              if (cell.day > 0) {
                Text(`${cell.day}`)
                  .fontSize(11)
                  .fontColor(cell.isToday ? '#FFFFFF' : this.label)
                  .fontWeight(cell.isToday ? FontWeight.Bold : FontWeight.Normal)
                  .textAlign(TextAlign.Center)
                  .width(17)
                  .height(16)
                  .borderRadius(8.5)
                  .backgroundColor(cell.isToday ? this.accent : Color.Transparent)
                  .margin({ bottom: -2 })

                Circle({ width: 3, height: 3 })
                  .fill(cell.hasEvent
                    ? (cell.isToday ? '#FFFFFF' : this.accent)
                    : Color.Transparent)
              }
            }
            .layoutWeight(1)
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
            .onClick(() => this.openDate(cell.dateStr))
            // key 必须随渲染相关状态变化，否则增删日程后红点不会刷新（ForEach 按 key 复用，key 不变就跳过重建）
          }, (cell: DayVM, idx: number) => `${wIdx}-${idx}-${cell.isToday ? 1 : 0}-${cell.hasEvent ? 1 : 0}`)
        }
        .width('100%')
        .layoutWeight(1)
        // 外层 key 同样编码整周状态：某天红点变化时让整行重建，连带内层 ForEach 重新执行
      }, (week: DayVM[], idx: number) =>
        `${idx}:` + week.map((c: DayVM) => `${c.day}${c.isToday ? 't' : ''}${c.hasEvent ? 'e' : ''}`).join(','))
    }
    .width('100%')
    .height('100%')
    .padding({ left: 10, right: 10, top: 8, bottom: 6 })
    .backgroundColor(this.card)
  }
}
