import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { CalendarEvent, EVENT_STORE_NAME, EVENT_KEY } from '../viewmodel/EventStore';
import { DateUtil, DayCell } from '../utils/DateUtil';
import { DayVM, CalendarCardData, TodoCardData, TodoItemVM } from './WidgetTypes';

const TAG = 'WidgetData';
const WEEKDAYS: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
const MAX_TODOS = 5;

/**
 * 读取全部日程。
 *
 * 卡片提供方与主应用是两个进程，Preferences 在进程内有缓存；为拿到主应用最新写入的数据，
 * 这里先把缓存清掉再重新读盘。失败时容错返回空数组（卡片仍能渲染占位）。
 */
async function loadEvents(context: common.Context): Promise<CalendarEvent[]> {
  try {
    await preferences.removePreferencesFromCache(context, EVENT_STORE_NAME);
  } catch (e) {
    // 缓存中本就没有该实例，忽略
  }
  try {
    const store = await preferences.getPreferences(context, EVENT_STORE_NAME);
    const raw = store.getSync(EVENT_KEY, '[]') as string;
    const arr = JSON.parse(raw) as CalendarEvent[];
    return (arr ?? []).map((o: CalendarEvent) => CalendarEvent.fromRaw(o));
  } catch (e) {
    const err = e as BusinessError;
    hilog.error(0x0000, TAG, 'loadEvents failed: %{public}d %{public}s', err.code, err.message);
    return [];
  }
}

/** 构造日历卡片数据：当前月份的整月网格 + 今天高亮 + 有日程标记 */
export async function buildCalendarData(context: common.Context): Promise<CalendarCardData> {
  const events = await loadEvents(context);
  const marked: Set<string> = new Set();
  events.forEach((e: CalendarEvent) => marked.add(e.date));

  const today = new Date();
  const year = today.getFullYear();
  const month = today.getMonth();
  const todayStr = DateUtil.format(year, month, today.getDate());

  const cells: DayCell[] = DateUtil.buildMonth(year, month);
  while (cells.length % 7 !== 0) {
    cells.push(new DayCell(0, ''));
  }

  const weeks: DayVM[][] = [];
  for (let i = 0; i < cells.length; i += 7) {
    const row: DayVM[] = [];
    for (let j = i; j < i + 7; j++) {
      const c = cells[j];
      row.push(new DayVM(c.day, c.dateStr, c.dateStr === todayStr, marked.has(c.dateStr)));
    }
    weeks.push(row);
  }

  const data = new CalendarCardData();
  data.year = `${year}`;
  data.monthLabel = DateUtil.MONTH_NAMES[month];
  data.dateLabel = DateUtil.label(todayStr);
  data.todayDate = todayStr;
  data.weekTitles = DateUtil.WEEK_TITLES;
  data.weeks = weeks;
  return data;
}

/** 构造待办卡片数据：今天的日程列表（未完成在前、按时间排序，含完成态与时间） */
export async function buildTodoData(context: common.Context): Promise<TodoCardData> {
  const events = await loadEvents(context);
  const today = new Date();
  const todayStr = DateUtil.format(today.getFullYear(), today.getMonth(), today.getDate());
  const todays = events
    .filter((e: CalendarEvent) => e.date === todayStr)
    .sort(CalendarEvent.compare);
  const remaining = todays.filter((e: CalendarEvent) => !e.done).length;

  const data = new TodoCardData();
  data.dateLabel = DateUtil.label(todayStr);
  data.todayDate = todayStr;
  data.weekday = WEEKDAYS[today.getDay()];
  data.total = todays.length;
  data.remaining = remaining;
  data.allDone = todays.length > 0 && remaining === 0;
  data.hasTodos = todays.length > 0;
  data.todos = todays.slice(0, MAX_TODOS)
    .map((e: CalendarEvent) => new TodoItemVM(e.title, e.done, e.time));
  data.moreCount = todays.length > MAX_TODOS ? todays.length - MAX_TODOS : 0;
  return data;
}
