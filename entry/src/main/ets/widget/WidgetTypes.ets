/**
 * 卡片绑定数据类型。
 *
 * 这些对象经 IPC 从卡片提供方（主进程 / FormExtension 进程）传到卡片渲染进程，
 * 到达卡片端后是普通 JS 对象（非类实例），因此卡片里只把它们当“形状”使用、不调用方法。
 *
 * 本文件不依赖任何 @kit.* 模块，可被受限的 ArkTS 卡片安全 import。
 */

/** 日历卡片里的单个格子 */
export class DayVM {
  day: number = 0;           // 日期数字，0 表示空白占位
  dateStr: string = '';      // yyyy-MM-dd，空白占位为 ''，用于点击深链
  isToday: boolean = false;  // 是否今天
  hasEvent: boolean = false; // 当天是否有日程

  constructor(day: number, dateStr: string, isToday: boolean, hasEvent: boolean) {
    this.day = day;
    this.dateStr = dateStr;
    this.isToday = isToday;
    this.hasEvent = hasEvent;
  }
}

/** 日历卡片绑定数据 */
export class CalendarCardData {
  year: string = '';
  monthLabel: string = '';   // 如 “六月”
  dateLabel: string = '';    // 如 “6月20日”
  todayDate: string = '';    // yyyy-MM-dd，点击头部深链到今天
  weekTitles: string[] = [];
  weeks: DayVM[][] = [];     // 已按 7 列切好的月历
}

/** 待办卡片里的单条待办 */
export class TodoItemVM {
  title: string = '';
  done: boolean = false;
  time: string = '';         // HH:mm，空表示全天

  constructor(title: string, done: boolean, time: string) {
    this.title = title;
    this.done = done;
    this.time = time;
  }
}

/** 待办卡片绑定数据 */
export class TodoCardData {
  dateLabel: string = '';
  weekday: string = '';      // 如 “周五”
  todayDate: string = '';    // yyyy-MM-dd，点击卡片深链到今天
  total: number = 0;         // 今天日程总数
  remaining: number = 0;     // 今天未完成数
  allDone: boolean = false;  // 有日程且全部完成
  hasTodos: boolean = false; // 今天是否有日程
  todos: TodoItemVM[] = [];  // 当天日程（最多 MAX_TODOS 条）
  moreCount: number = 0;     // 超出展示上限的条数
}

/** 卡片名称常量，必须与 form_config.json 中的 name 完全一致 */
export const FORM_NAME_CALENDAR: string = 'CalendarWidget';
export const FORM_NAME_TODO: string = 'TodoWidget';
