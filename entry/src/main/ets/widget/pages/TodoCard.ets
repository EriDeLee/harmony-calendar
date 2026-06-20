let storage = new LocalStorage();

/** 待办卡片 UI：展示今天的日程列表，空时显示完成态 */
@Entry(storage)
@Component
struct TodoCard {
  @LocalStorageProp('dateLabel') dateLabel: string = '';
  @LocalStorageProp('weekday') weekday: string = '';
  @LocalStorageProp('todayDate') todayDate: string = '';
  @LocalStorageProp('todoCount') todoCount: number = 0;
  @LocalStorageProp('hasTodos') hasTodos: boolean = false;
  @LocalStorageProp('todos') todos: string[] = [];
  @LocalStorageProp('moreCount') moreCount: number = 0;

  readonly accent: string = '#FF3B30';
  readonly label: string = '#1C1C1E';
  readonly secondary: string = '#8E8E93';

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

  build() {
    Column() {
      // 头部：日期 + 待办数徽标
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

        Text(this.hasTodos ? `${this.todoCount}` : '✓')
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
          ForEach(this.todos, (t: string) => {
            Row() {
              Circle({ width: 7, height: 7 }).fill(this.accent)
              Text(t)
                .fontSize(13)
                .fontColor(this.label)
                .layoutWeight(1)
                .margin({ left: 8 })
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
          }, (t: string, idx: number) => idx.toString())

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
    .backgroundColor('#FFFFFF')
    .onClick(() => this.openToday())
  }
}
