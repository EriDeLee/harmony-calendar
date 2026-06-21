import { TodoItemVM } from '../WidgetTypes';

let storage = new LocalStorage();

/** 待办卡片 UI：展示今天的日程列表（完成态/时间），空时显示完成态 */
@Entry(storage)
@Component
struct TodoCard {
  @LocalStorageProp('dateLabel') dateLabel: string = '';
  @LocalStorageProp('weekday') weekday: string = '';
  @LocalStorageProp('todayDate') todayDate: string = '';
  @LocalStorageProp('total') total: number = 0;
  @LocalStorageProp('remaining') remaining: number = 0;
  @LocalStorageProp('allDone') allDone: boolean = false;
  @LocalStorageProp('hasTodos') hasTodos: boolean = false;
  @LocalStorageProp('todos') todos: TodoItemVM[] = [];
  @LocalStorageProp('moreCount') moreCount: number = 0;

  readonly accent: Resource = $r('app.color.harmony_accent');
  readonly label: Resource = $r('app.color.harmony_label');
  readonly secondary: Resource = $r('app.color.harmony_secondary');
  readonly card: Resource = $r('app.color.harmony_card');

  /** router 事件深链到今天，应用侧 EntryAbility 解析 targetDate 并选中该天 */
  private openToday(): void {
    if (!this.todayDate) {
      return;
    }
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: { targetDate: this.todayDate }
    });
  }

  @Builder
  Checkbox(done: boolean) {
    Stack() {
      if (done) {
        Circle({ width: 15, height: 15 }).fill(this.accent)
        Text('✓')
          .fontSize(10)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
      } else {
        Circle({ width: 15, height: 15 })
          .fill(Color.Transparent)
          .stroke(this.secondary)
          .strokeWidth(1.5)
      }
    }
    .width(15)
    .height(15)
  }

  build() {
    Column() {
      // 头部：日期 + 剩余待办徽标
      Row() {
        Column() {
          Text(this.dateLabel)
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.label)
          Text(this.weekday)
            .fontSize(11)
            .fontColor(this.secondary)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text(this.remaining > 0 ? `${this.remaining}` : '✓')
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .textAlign(TextAlign.Center)
          .width(24)
          .height(24)
          .borderRadius(12)
          .backgroundColor(this.accent)
      }
      .width('100%')
      .margin({ bottom: 8 })

      if (this.hasTodos) {
        Column({ space: 6 }) {
          ForEach(this.todos, (t: TodoItemVM, idx: number) => {
            Row() {
              this.Checkbox(t.done)
              Text(t.title)
                .fontSize(13)
                .fontColor(t.done ? this.secondary : this.label)
                .decoration({ type: t.done ? TextDecorationType.LineThrough : TextDecorationType.None })
                .layoutWeight(1)
                .margin({ left: 8 })
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              if (t.time.length > 0) {
                Text(t.time)
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(t.done ? this.secondary : this.accent)
                  .margin({ left: 6 })
              }
            }
            .width('100%')
            // key 编码完成态/时间，状态变化时强制重建该行
          }, (t: TodoItemVM, idx: number) => `${idx}-${t.done ? 1 : 0}-${t.time}-${t.title}`)

          if (this.moreCount > 0) {
            Text(`还有 ${this.moreCount} 项…`)
              .fontSize(11)
              .fontColor(this.secondary)
              .margin({ top: 2 })
          }
        }
        .width('100%')
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      } else {
        Column() {
          Text('今天没有日程')
            .fontSize(13)
            .fontColor(this.secondary)
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
    .padding(12)
    .alignItems(HorizontalAlign.Start)
    .backgroundColor(this.card)
    .onClick(() => this.openToday())
  }
}
