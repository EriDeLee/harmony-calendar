import { FormExtensionAbility, formBindingData, formInfo, formProvider } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { buildCalendarData, buildTodoData } from '../widget/WidgetData';
import { FormIdStore, FormRecord } from '../widget/FormIdStore';
import { CalendarCardData, TodoCardData, FORM_NAME_CALENDAR, FORM_NAME_TODO } from '../widget/WidgetTypes';

const TAG = 'CalendarFormAbility';

/**
 * 日历 + 待办两款卡片共用的卡片提供方。
 * 通过 want / 登记表中的卡片名区分要构造哪种数据。
 */
export default class CalendarFormAbility extends FormExtensionAbility {
  /** 卡片被添加：登记 formId，先回占位数据，再异步读真实数据推送 */
  onAddForm(want: Want): formBindingData.FormBindingData {
    const params: Record<string, Object> = want.parameters ?? {};
    const formId = params[formInfo.FormParam.IDENTITY_KEY] as string;
    const formName = params[formInfo.FormParam.NAME_KEY] as string;

    FormIdStore.add(this.context, formId, formName);
    this.pushData(formId, formName);

    // onAddForm 必须同步返回，先给占位（默认值）数据
    if (formName === FORM_NAME_TODO) {
      return formBindingData.createFormBindingData(new TodoCardData());
    }
    return formBindingData.createFormBindingData(new CalendarCardData());
  }

  /** 定时刷新 / 主动刷新：根据登记表查出卡片名后重建数据 */
  onUpdateForm(formId: string): void {
    this.resolveFormName(formId).then((name: string) => {
      this.pushData(formId, name);
    });
  }

  onRemoveForm(formId: string): void {
    FormIdStore.remove(this.context, formId);
  }

  onCastToNormalForm(formId: string): void {
    // 临时卡片转为常态卡片，无需特殊处理
  }

  private async resolveFormName(formId: string): Promise<string> {
    const records: FormRecord[] = await FormIdStore.getAll(this.context);
    const rec = records.find((r: FormRecord) => r.formId === formId);
    if (rec) {
      return rec.formName;
    }

    try {
      const info: formInfo.RunningFormInfo = await formProvider.getPublishedRunningFormInfoById(formId);
      await FormIdStore.add(this.context, formId, info.formName);
      return info.formName;
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(0x0000, TAG, 'resolveFormName failed: %{public}d %{public}s', err.code, err.message);
      return FORM_NAME_CALENDAR;
    }
  }

  private pushData(formId: string, formName: string): void {
    if (formName === FORM_NAME_TODO) {
      buildTodoData(this.context).then((data: TodoCardData) => {
        this.update(formId, formBindingData.createFormBindingData(data));
      });
    } else {
      buildCalendarData(this.context).then((data: CalendarCardData) => {
        this.update(formId, formBindingData.createFormBindingData(data));
      });
    }
  }

  private update(formId: string, data: formBindingData.FormBindingData): void {
    formProvider.updateForm(formId, data).catch((err: BusinessError) => {
      hilog.error(0x0000, TAG, 'updateForm failed: %{public}d %{public}s', err.code, err.message);
    });
  }
}
