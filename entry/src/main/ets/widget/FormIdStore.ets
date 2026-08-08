import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG = 'FormIdStore';
const STORE = 'widget_form_ids';
const KEY = 'map';

/** 一条卡片登记记录 */
export class FormRecord {
  formId: string = '';
  formName: string = '';

  constructor(formId: string, formName: string) {
    this.formId = formId;
    this.formName = formName;
  }
}

/**
 * formId -> 卡片名 的持久化映射。
 *
 * 卡片被添加/移除时由 FormExtension 进程登记，主应用进程在日程变更后读取它，
 * 把最新数据推送到每一张已添加的卡片。两个进程通过同一个 Preferences 文件通信，
 * 读取前清缓存以保证拿到对方进程的最新写入。
 */
export class FormIdStore {
  private static writeQueue: Promise<void> = Promise.resolve();

  private static async read(context: common.Context): Promise<Map<string, string>> {
    const map: Map<string, string> = new Map();
    try {
      await preferences.removePreferencesFromCache(context, STORE);
    } catch (e) {
      // 忽略
    }
    try {
      const store = await preferences.getPreferences(context, STORE);
      const raw = store.getSync(KEY, '{}') as string;
      const obj = JSON.parse(raw) as Record<string, string>;
      Object.keys(obj).forEach((k: string) => map.set(k, obj[k]));
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(0x0000, TAG, 'read failed: %{public}d %{public}s', err.code, err.message);
    }
    return map;
  }

  private static async write(context: common.Context, map: Map<string, string>): Promise<void> {
    try {
      const store = await preferences.getPreferences(context, STORE);
      const obj: Record<string, string> = {};
      map.forEach((v: string, k: string) => obj[k] = v);
      store.putSync(KEY, JSON.stringify(obj));
      await store.flush();
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(0x0000, TAG, 'write failed: %{public}d %{public}s', err.code, err.message);
    }
  }

  static add(context: common.Context, formId: string, formName: string): Promise<void> {
    FormIdStore.writeQueue = FormIdStore.writeQueue.then(async () => {
      const map = await FormIdStore.read(context);
      map.set(formId, formName);
      await FormIdStore.write(context, map);
    });
    return FormIdStore.writeQueue;
  }

  static remove(context: common.Context, formId: string): Promise<void> {
    FormIdStore.writeQueue = FormIdStore.writeQueue.then(async () => {
      const map = await FormIdStore.read(context);
      map.delete(formId);
      await FormIdStore.write(context, map);
    });
    return FormIdStore.writeQueue;
  }

  static async getAll(context: common.Context): Promise<FormRecord[]> {
    const map = await FormIdStore.read(context);
    const list: FormRecord[] = [];
    map.forEach((name: string, id: string) => list.push(new FormRecord(id, name)));
    return list;
  }
}
