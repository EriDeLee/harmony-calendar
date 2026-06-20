import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

/** 单条日程 */
export class CalendarEvent {
  id: string = '';
  date: string = ''; // 格式 yyyy-MM-dd
  title: string = '';

  constructor(id: string, date: string, title: string) {
    this.id = id;
    this.date = date;
    this.title = title;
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
      this.events = arr ?? [];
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

  /** 获取指定日期的所有日程 */
  getByDate(date: string): CalendarEvent[] {
    return this.events.filter((e: CalendarEvent) => e.date === date);
  }

  /** 返回有日程的日期集合，用于在日历上标点 */
  getMarkedDates(): Set<string> {
    const set: Set<string> = new Set();
    this.events.forEach((e: CalendarEvent) => set.add(e.date));
    return set;
  }

  async add(date: string, title: string): Promise<void> {
    const id: string = util.generateRandomUUID(true);
    this.events.push(new CalendarEvent(id, date, title));
    await this.persist();
  }

  async remove(id: string): Promise<void> {
    this.events = this.events.filter((e: CalendarEvent) => e.id !== id);
    await this.persist();
  }
}
