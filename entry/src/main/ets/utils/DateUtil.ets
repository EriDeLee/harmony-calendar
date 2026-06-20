/** 一个日历格子 */
export class DayCell {
  day: number = 0;        // 日期数字，0 表示空白占位
  dateStr: string = '';   // yyyy-MM-dd，空白占位为 ''

  constructor(day: number, dateStr: string) {
    this.day = day;
    this.dateStr = dateStr;
  }
}

export class DateUtil {
  static readonly WEEK_TITLES: string[] = ['日', '一', '二', '三', '四', '五', '六'];
  static readonly MONTH_NAMES: string[] = [
    '一月', '二月', '三月', '四月', '五月', '六月',
    '七月', '八月', '九月', '十月', '十一月', '十二月'
  ];

  /** 把 yyyy-MM-dd 解析为可读标签，如 "6月20日" */
  static label(dateStr: string): string {
    const parts: string[] = dateStr.split('-');
    if (parts.length !== 3) {
      return dateStr;
    }
    const m: number = Number.parseInt(parts[1]);
    const d: number = Number.parseInt(parts[2]);
    return `${m}月${d}日`;
  }

  /** 补零 */
  static pad(n: number): string {
    return n < 10 ? `0${n}` : `${n}`;
  }

  /** 拼接 yyyy-MM-dd */
  static format(year: number, month: number, day: number): string {
    return `${year}-${DateUtil.pad(month + 1)}-${DateUtil.pad(day)}`;
  }

  /** 生成某年某月（month 0-11）的日历格子，含前导空白 */
  static buildMonth(year: number, month: number): DayCell[] {
    const firstWeekday: number = new Date(year, month, 1).getDay();
    const daysInMonth: number = new Date(year, month + 1, 0).getDate();
    const cells: DayCell[] = [];
    for (let i = 0; i < firstWeekday; i++) {
      cells.push(new DayCell(0, ''));
    }
    for (let d = 1; d <= daysInMonth; d++) {
      cells.push(new DayCell(d, DateUtil.format(year, month, d)));
    }
    return cells;
  }
}
