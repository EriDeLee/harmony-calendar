import { common } from '@kit.AbilityKit';
import { window, KeyboardAvoidMode } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { CalendarEvent, EventStore } from '../viewmodel/EventStore';
import { DateUtil, DayCell } from '../utils/DateUtil';
import { refreshAllWidgets } from '../widget/WidgetUpdater';

/** iOS 风格调色板（资源化以跟随系统深浅色；强调色为 systemRed） */
class Palette {
  static readonly bg: Resource = $r('app.color.harmony_bg');
  static readonly card: Resource = $r('app.color.harmony_card');
  static readonly accent: Resource = $r('app.color.harmony_accent');
  static readonly label: Resource = $r('app.color.harmony_label');
  static readonly secondary: Resource = $r('app.color.harmony_secondary');
  static readonly tertiary: Resource = $r('app.color.harmony_tertiary');
  static readonly separator: Resource = $r('app.color.harmony_separator');
  static readonly field: Resource = $r('app.color.harmony_field');
  static readonly fill: Resource = $r('app.color.harmony_fill');
  static readonly shadow: Resource = $r('app.color.harmony_shadow');
}

const SWITCH_GREEN: string = '#34C759'; // systemGreen，深浅色通用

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
  @State keyboardShown: boolean = false;
  // ───── 编辑/详情弹窗状态 ─────
  @State editorVisible: boolean = false;
  @State editingId: string = '';      // 当前正在编辑的日程 id（弹窗只编辑已有日程，不新建）
  @State editTitle: string = '';
  @State hasTime: boolean = false;    // 该日程是否设定了时间（关则为全天）
  @State editHour: number = 9;
  @State editMinute: number = 0;
  @State editTime: Date = new Date();
  // 卡片深链目标日期，由 EntryAbility 写入 AppStorage；变化时跳转到对应日期
  @StorageLink('widgetTargetDate') @Watch('onWidgetTargetDate') widgetTargetDate: string = '';
  private win: window.Window | null = null;

  async aboutToAppear(): Promise<void> {
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    await this.loadSafeAreaInsets(ctx);
    await this.store.init(ctx);
    this.refreshMonth();
    this.refreshDayEvents();
    this.syncWidgets();
    // 冷启动若由卡片拉起，AppStorage 中已有目标日期，立即跳转
    this.consumeWidgetTargetDate();
  }

  /** 卡片深链目标日期变化（热启动场景）时跳转 */
  onWidgetTargetDate(): void {
    this.consumeWidgetTargetDate();
  }

  /** 应用深链目标日期，消费后复位，确保再次点击同一日期也能触发跳转 */
  private consumeWidgetTargetDate(): void {
    const date: string = this.widgetTargetDate;
    if (date.length === 0) {
      return;
    }
    this.goToDate(date);
    this.widgetTargetDate = '';
  }

  /** 跳转到指定日期（yyyy-MM-dd）所在月份并选中该天 */
  goToDate(dateStr: string): void {
    const parts: string[] = dateStr.split('-');
    if (parts.length !== 3) {
      return;
    }
    const y: number = Number.parseInt(parts[0]);
    const m: number = Number.parseInt(parts[1]) - 1;
    if (Number.isNaN(y) || Number.isNaN(m) || m < 0 || m > 11) {
      return;
    }
    this.year = y;
    this.month = m;
    this.selectedDate = dateStr;
    this.refreshMonth();
    this.refreshDayEvents();
  }

  /** 读取状态栏 / 手势导航条高度，用于全面屏安全区避让 */
  async loadSafeAreaInsets(ctx: common.UIAbilityContext): Promise<void> {
    try {
      const win = await window.getLastWindow(ctx);
      this.win = win;
      const ui = this.getUIContext();
      const sysArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      this.topInset = ui.px2vp(sysArea.topRect.height);
      const indArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      this.bottomInset = ui.px2vp(indArea.bottomRect.height);

      // iOS 风格键盘避让：RESIZE 让顶部标题固定、中间列表平滑压缩、
      // 输入栏紧贴键盘上沿（OFFSET 会把整页连同标题一起顶出屏幕，不够 iOS）。
      // 抬升动画由系统与键盘同步驱动，跟手不抖。
      ui.setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
      win.on('avoidAreaChange', this.onAvoidAreaChange);
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(0x0000, 'Index', 'getWindowAvoidArea failed: %{public}d %{public}s', err.code, err.message);
    }
  }

  /** 键盘弹/收时收起或恢复输入栏底部的导航条留白，消除键盘与输入框之间的白边 */
  private onAvoidAreaChange = (data: window.AvoidAreaOptions): void => {
    if (data.type !== window.AvoidAreaType.TYPE_KEYBOARD) {
      return;
    }
    const shown: boolean = data.area.bottomRect.height > 0;
    if (shown === this.keyboardShown) {
      return;
    }
    this.getUIContext().animateTo({ duration: 250, curve: Curve.Friction }, () => {
      this.keyboardShown = shown;
    });
  };

  aboutToDisappear(): void {
    try {
      this.win?.off('avoidAreaChange', this.onAvoidAreaChange);
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(0x0000, 'Index', 'off avoidAreaChange failed: %{public}d %{public}s', err.code, err.message);
    }
  }

  private ctx(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg });
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(0x0000, 'Index', 'showToast failed: %{public}d %{public}s', err.code, err.message);
    }
  }

  refreshMonth(): void {
    this.cells = DateUtil.buildMonth(this.year, this.month);
    this.markedDates = this.store.getMarkedDates();
  }

  refreshDayEvents(): void {
    this.dayEvents = this.store.getByDate(this.selectedDate);
  }

  /** 当天未完成日程数 */
  private remainingCount(): number {
    return this.dayEvents.filter((e: CalendarEvent) => !e.done).length;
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

  /** 底部输入栏快速添加：全天日程（无提醒） */
  async addEvent(): Promise<void> {
    const title: string = this.inputText.trim();
    if (title.length === 0) {
      this.toast('请输入日程内容');
      return;
    }
    await this.store.add(this.selectedDate, title);
    this.inputText = '';
    this.refreshMonth();
    this.refreshDayEvents();
    this.syncWidgets();
  }

  /** 切换完成状态 */
  async toggleDone(item: CalendarEvent): Promise<void> {
    const e: CalendarEvent | undefined = this.store.getById(item.id);
    if (!e) {
      return;
    }
    e.done = !e.done;
    await this.store.update(e);
    this.refreshDayEvents();
    this.syncWidgets();
  }

  /** 打开编辑弹窗 */
  openEditor(item: CalendarEvent): void {
    this.editingId = item.id;
    this.editTitle = item.title;
    this.hasTime = item.time.length > 0;
    if (this.hasTime) {
      const t: string[] = item.time.split(':');
      this.editHour = Number.parseInt(t[0]);
      this.editMinute = Number.parseInt(t[1]);
    } else {
      this.editHour = 9;
      this.editMinute = 0;
    }
    const base: Date = new Date();
    base.setHours(this.editHour, this.editMinute, 0, 0);
    this.editTime = base;
    this.editorVisible = true;
  }

  /** 保存编辑：更新标题与时间（开关关闭则视为全天） */
  async saveEditor(): Promise<void> {
    const title: string = this.editTitle.trim();
    if (title.length === 0) {
      this.toast('请输入日程内容');
      return;
    }
    const e: CalendarEvent | undefined = this.store.getById(this.editingId);
    if (!e) {
      this.editorVisible = false;
      return;
    }
    e.title = title;
    e.time = this.hasTime
      ? `${DateUtil.pad(this.editHour)}:${DateUtil.pad(this.editMinute)}`
      : '';
    await this.store.update(e);
    this.editorVisible = false;
    this.refreshMonth();
    this.refreshDayEvents();
    this.syncWidgets();
  }

  /** 从弹窗删除当前日程 */
  async deleteFromEditor(): Promise<void> {
    const e: CalendarEvent | undefined = this.store.getById(this.editingId);
    if (e) {
      await this.store.remove(e.id);
    }
    this.editorVisible = false;
    this.refreshMonth();
    this.refreshDayEvents();
    this.syncWidgets();
  }

  /** 左滑删除 */
  async deleteEvent(item: CalendarEvent): Promise<void> {
    await this.store.remove(item.id);
    this.refreshMonth();
    this.refreshDayEvents();
    this.syncWidgets();
  }

  /** 日程变更后把最新数据推送到桌面卡片 */
  private syncWidgets(): void {
    refreshAllWidgets(this.ctx());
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

  /** 选中日期所在的那一周（找不到时回退到首周） */
  selectedWeek(): DayCell[] {
    const rows: DayCell[][] = this.weekRows();
    for (const week of rows) {
      if (week.some((c: DayCell) => c.dateStr === this.selectedDate)) {
        return week;
      }
    }
    return rows.length > 0 ? rows[0] : [];
  }

  /** 键盘弹出时只显示选中那一周以腾出空间，否则显示整月 */
  visibleWeeks(): DayCell[][] {
    return this.keyboardShown ? [this.selectedWeek()] : this.weekRows();
  }

  dayTextColor(cell: DayCell): ResourceColor {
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
      .width(44)
      .height(44)
      .textAlign(TextAlign.Center)
      .borderRadius(22)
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

      Row({ space: 8 }) {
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
      .height(44)
      .padding({ left: 16, right: 16 })
      .borderRadius(22)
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
          .fontColor(Palette.secondary)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
      })
    }
    .width('100%')
    .margin({ bottom: 8 })
  }

  @Builder
  DayItem(cell: DayCell) {
    Column({ space: 0 }) {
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
        .margin({ bottom: -2 })

        // 事件标记点（始终占位以保持纵向对齐）
        Circle({ width: 5, height: 5 })
          .fill(this.markedDates.has(cell.dateStr)
            ? (cell.dateStr === this.selectedDate ? '#FFFFFF' : Palette.accent)
            : Color.Transparent)
      }
    }
    .layoutWeight(1)
    .height(48)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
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
      ForEach(this.visibleWeeks(), (week: DayCell[], wIdx: number) => {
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
    .shadow({ radius: 16, color: Palette.shadow, offsetX: 0, offsetY: 4 })
  }

  // ───────────────────────── 日程列表 ─────────────────────────
  @Builder
  DeleteAction(item: CalendarEvent) {
    Column() {
      Text('删除')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
    }
    .width(72)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor(Palette.accent)
    .borderRadius(16)
    .margin({ left: 8 })
    .onClick(() => this.deleteEvent(item))
  }

  // 完成圆圈：未完成为描边圆环，完成为实心 + 对勾；点击切换完成态
  @Builder
  CheckCircle(item: CalendarEvent) {
    Stack() {
      if (item.done) {
        Circle({ width: 22, height: 22 }).fill(Palette.accent)
        Text('✓')
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
      } else {
        Circle({ width: 22, height: 22 })
          .fill(Color.Transparent)
          .stroke(Palette.tertiary)
          .strokeWidth(1.5)
      }
    }
    .width(44)
    .height(44)
    .alignContent(Alignment.Center)
    .onClick(() => this.toggleDone(item))
  }

  @Builder
  EmptyState() {
    Column() {
      Circle({ width: 48, height: 48 })
        .fill(Palette.fill)
        .margin({ bottom: 12 })
      Text('暂无日程')
        .fontSize(15)
        .fontColor(Palette.secondary)
      Text('输入框可快速添加，点按可编辑')
        .fontSize(13)
        .fontColor(Palette.tertiary)
        .margin({ top: 4 })
    }
    .width('100%')
    .padding({ top: 48, bottom: 48 })
    .justifyContent(FlexAlign.Center)
  }

  // 时间徽标：全天日程显示“全天”，定时日程显示 HH:mm
  @Builder
  TimeBadge(item: CalendarEvent) {
    Text(item.time.length > 0 ? item.time : '全天')
      .fontSize(13)
      .fontWeight(FontWeight.Medium)
      .fontColor(item.done ? Palette.secondary : Palette.accent)
      .padding({ left: 8, right: 8, top: 4, bottom: 4 })
      .backgroundColor(Palette.fill)
      .borderRadius(8)
      .margin({ left: 8 })
  }

  // 单条待办：独立圆角卡片；左侧完成圆圈，右侧时间徽标 + 箭头
  @Builder
  EventRow(item: CalendarEvent) {
    Row() {
      this.CheckCircle(item)
      // 内容区（标题 + 时间），点击打开编辑弹窗
      Row() {
        Text(item.title)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(item.done ? Palette.secondary : Palette.label)
          .decoration({ type: item.done ? TextDecorationType.LineThrough : TextDecorationType.None })
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)

        this.TimeBadge(item)

        Text('›')
          .fontSize(18)
          .fontColor(Palette.tertiary)
          .margin({ left: 8 })
      }
      .layoutWeight(1)
      .alignItems(VerticalAlign.Center)
      .onClick(() => this.openEditor(item))
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: 8, right: 16, top: 12, bottom: 12 })
    .backgroundColor(item.done ? Palette.fill : Palette.card)
    .borderRadius(16)
    .shadow(item.done
      ? { radius: 0, color: Color.Transparent, offsetX: 0, offsetY: 0 }
      : { radius: 10, color: Palette.shadow, offsetX: 0, offsetY: 2 })
  }

  @Builder
  EventList() {
    Column() {
      // 区域标题 + 未完成计数
      Row() {
        Text(`${DateUtil.label(this.selectedDate)} 的日程`)
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(Palette.label)
          .layoutWeight(1)
        if (this.dayEvents.length > 0) {
          Text(`${this.remainingCount()} 项待办`)
            .fontSize(15)
            .fontColor(Palette.secondary)
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ top: 24, bottom: 12 })

      if (this.dayEvents.length === 0) {
        Column() {
          this.EmptyState()
        }
        .width('100%')
        .backgroundColor(Palette.card)
        .borderRadius(16)
      } else {
        // 每条待办是独立圆角卡片，卡片间留白；列表本身透明
        List({ space: 12 }) {
          ForEach(this.dayEvents, (item: CalendarEvent) => {
            ListItem() {
              this.EventRow(item)
            }
            .swipeAction({ end: this.DeleteAction(item) })
          }, (item: CalendarEvent) => `${item.id}-${item.done ? 1 : 0}-${item.time}-${item.title}`)
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
  }

  // ───────────────────────── 编辑弹窗 ─────────────────────────
  @Builder
  EditorSheet() {
    Column() {
      // 分组卡片：标题 + 提醒开关 + 时间选择
      Column() {
        TextInput({ text: this.editTitle, placeholder: '日程标题' })
          .width('100%')
          .height(48)
          .fontSize(16)
          .backgroundColor(Color.Transparent)
          .padding({ left: 16, right: 16 })
          .placeholderColor(Palette.secondary)
          .caretColor(Palette.accent)
          .onChange((v: string) => this.editTitle = v)

        Divider().color(Palette.separator).strokeWidth(0.5).margin({ left: 16 })

        Row() {
          Text('时间')
            .fontSize(16)
            .fontColor(Palette.label)
            .layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.hasTime })
            .selectedColor(SWITCH_GREEN)
            .onChange((isOn: boolean) => this.hasTime = isOn)
        }
        .width('100%')
        .height(52)
        .padding({ left: 16, right: 16 })

        if (this.hasTime) {
          Divider().color(Palette.separator).strokeWidth(0.5).margin({ left: 16 })
          TimePicker({ selected: this.editTime })
            .width('100%')
            .onChange((value: TimePickerResult) => {
              this.editHour = value.hour;
              this.editMinute = value.minute;
            })
        }
      }
      .width('100%')
      .backgroundColor(Palette.card)
      .borderRadius(16)
      .clip(true)

      // 完成按钮
      Button('完成')
        .width('100%')
        .height(50)
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .backgroundColor(Palette.accent)
        .borderRadius(12)
        .margin({ top: 24 })
        .onClick(() => this.saveEditor())

      // 删除按钮
      Button('删除日程')
        .width('100%')
        .height(50)
        .fontSize(17)
        .fontColor(Palette.accent)
        .backgroundColor(Palette.card)
        .borderRadius(12)
        .margin({ top: 12 })
        .onClick(() => this.deleteFromEditor())
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 8 })
  }

  // ───────────────────────── 底部输入栏 ─────────────────────────
  @Builder
  InputBar() {
    Row({ space: 12 }) {
      TextInput({ text: this.inputText, placeholder: '添加日程…' })
        .layoutWeight(1)
        .height(44)
        .fontSize(16)
        .padding({ left: 16, right: 16 })
        .backgroundColor(Palette.field)
        .borderRadius(22)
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
      .width(44)
      .height(44)
      .backgroundColor(Palette.accent)
      .borderRadius(22)
      .onClick(() => this.addEvent())
    }
    .width('100%')
    // 键盘弹出时导航条被键盘遮挡，去掉其留白让输入栏紧贴键盘上沿（零间隙）
    .padding({ left: 16, right: 16, top: 10, bottom: this.keyboardShown ? 10 : 10 + this.bottomInset })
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
    // 只扩展到系统安全区（状态栏/导航条），不接管键盘安全区，
    // 这样输入法弹出时系统会自动把页面顶起，底部输入栏不会被遮挡。
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .backgroundColor(Palette.bg)
    .bindSheet($$this.editorVisible, this.EditorSheet(), {
      height: SheetSize.MEDIUM,
      backgroundColor: Palette.bg,
      dragBar: true,
      showClose: true,
      title: { title: '编辑日程' }
    })
  }
}
