import { formProvider, formBindingData } from '@kit.FormKit';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { buildCalendarData, buildTodoData } from './WidgetData';
import { FormIdStore, FormRecord } from './FormIdStore';
import { CalendarCardData, TodoCardData, FORM_NAME_TODO } from './WidgetTypes';

const TAG = 'WidgetUpdater';

/**
 * 主应用在日程增删后调用：把最新数据推送到所有已添加的卡片。
 * 登记表为空时请求系统通知所有已加桌卡片刷新，用于恢复清空用户数据后丢失的登记表。
 * 推送失败只记录日志，不影响主流程。
 */
export async function refreshAllWidgets(context: common.UIAbilityContext): Promise<void> {
  try {
    const records: FormRecord[] = await FormIdStore.getAll(context);
    if (records.length === 0) {
      await reloadAllWidgets(context);
      return;
    }
    const calendar: CalendarCardData = await buildCalendarData(context);
    const todo: TodoCardData = await buildTodoData(context);
    for (const rec of records) {
      const data: formBindingData.FormBindingData = rec.formName === FORM_NAME_TODO
        ? formBindingData.createFormBindingData(todo)
        : formBindingData.createFormBindingData(calendar);
      try {
        await formProvider.updateForm(rec.formId, data);
      } catch (e) {
        const err = e as BusinessError;
        hilog.error(0x0000, TAG, 'updateForm %{public}s failed: %{public}d %{public}s',
          rec.formId, err.code, err.message);
      }
    }
  } catch (e) {
    const err = e as BusinessError;
    hilog.error(0x0000, TAG, 'refreshAllWidgets failed: %{public}d %{public}s', err.code, err.message);
  }
}

async function reloadAllWidgets(context: common.UIAbilityContext): Promise<void> {
  try {
    await formProvider.reloadAllForms(context);
  } catch (e) {
    const err = e as BusinessError;
    hilog.error(0x0000, TAG, 'reloadAllForms failed: %{public}d %{public}s', err.code, err.message);
  }
}
