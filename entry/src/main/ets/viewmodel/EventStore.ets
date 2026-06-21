import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

/** 单条日程 */
export class CalendarEvent {
  id: string = '';
  date: string = '';        // 格式 yyyy-MM-dd
  title: string = '';
  time: string = '';        // 格式 HH:mm；为空表示全天
  done: boolean = false;    // 是否已完成

  constructor(id: string, date: string, title: string,
    time: string = '', done: boolean = false) {
    this.id = id;
    this.date = date;
    this.title = title;
    this.time = time;
    this.done = done;
  }

  /** 把磁盘上的纯对象（可能来自旧版本、缺字段）归一化为完整实例 */
  static fromRaw(o: CalendarEvent): CalendarEvent {
    return new CalendarEvent(
      o.id ?? '',
      o.date ?? '',
      o.title ?? '',
      o.time ?? '',
      o.done ?? false
    );
  }

  /** 当天列表排序：未完成在前；同组内全天靠前、有时间的按时间升序 */
  static compare(a: CalendarEvent, b: CalendarEvent): number {
    if (a.done !== b.done) {
      return a.done ? 1 : -1;
    }
    const aAllDay: boolean = a.time.length === 0;
    const bAllDay: boolean = b.time.length === 0;
    if (aAllDay !== bAllDay) {
      return aAllDay ? -1 : 1; // 全天放最上面
    }
    if (a.time && b.time) {
      return a.time < b.time ? -1 : (a.time > b.time ? 1 : 0);
    }
    return 0;
  }
}

export const EVENT_STORE_NAME = 'calendar_events';
export const EVENT_KEY = 'events';

/** 日程持久化存储，基于 Preferences */
export class EventStore {
  private static instance: EventStore;
  private store: preferences.Preferences | null = null;
  private events: CalendarEvent[] = [];

  static getInstance(): EventStore {
    if (!EventStore.instance) {
      EventStore.instance = new EventStore();
    }
    return EventStore.instance;
  }

  async init(context: common.UIAbilityContext): Promise<void> {
    try {
      this.store = await preferences.getPreferences(context, EVENT_STORE_NAME);
      const raw: string = this.store.getSync(EVENT_KEY, '[]') as string;
      const arr: CalendarEvent[] = JSON.parse(raw) as CalendarEvent[];
      this.events = (arr ?? []).map((o: CalendarEvent) => CalendarEvent.fromRaw(o));
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(0x0000, 'EventStore', 'init failed: %{public}d %{public}s', err.code, err.message);
      this.events = [];
    }
  }

  private async persist(): Promise<void> {
    if (!this.store) {
      return;
    }
    try {
      this.store.putSync(EVENT_KEY, JSON.stringify(this.events));
      await this.store.flush();
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(0x0000, 'EventStore', 'persist failed: %{public}d %{public}s', err.code, err.message);
    }
  }

  /** 获取指定日期的所有日程（已排序，返回副本） */
  getByDate(date: string): CalendarEvent[] {
    return this.events
      .filter((e: CalendarEvent) => e.date === date)
      .sort(CalendarEvent.compare);
  }

  getById(id: string): CalendarEvent | undefined {
    return this.events.find((e: CalendarEvent) => e.id === id);
  }

  /** 返回有日程的日期集合，用于在日历上标点 */
  getMarkedDates(): Set<string> {
    const set: Set<string> = new Set();
    this.events.forEach((e: CalendarEvent) => set.add(e.date));
    return set;
  }

  /** 新增一条全天日程并落盘（新建只走底部输入栏，故无需配时间） */
  async add(date: string, title: string): Promise<void> {
    const id: string = util.generateRandomUUID(true);
    this.events.push(new CalendarEvent(id, date, title));
    await this.persist();
  }

  /** 按 id 替换已有日程并落盘 */
  async update(e: CalendarEvent): Promise<void> {
    const idx: number = this.events.findIndex((x: CalendarEvent) => x.id === e.id);
    if (idx >= 0) {
      this.events[idx] = e;
      await this.persist();
    }
  }

  async remove(id: string): Promise<void> {
    this.events = this.events.filter((e: CalendarEvent) => e.id !== id);
    await this.persist();
  }
}
