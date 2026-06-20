import { UIAbility, AbilityConstant, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;
/** 卡片 router 事件携带的目标日期，写入 AppStorage 供首页 @StorageLink 响应 */
const KEY_WIDGET_TARGET_DATE = 'widgetTargetDate';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    // 冷启动：应用因点击卡片被拉起
    this.handleWidgetRoute(want);
  }

  // 热启动：应用已在后台，点击卡片时走 onNewWant
  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.handleWidgetRoute(want);
  }

  /** 解析卡片 router 事件参数。postCardAction 的 params 会被序列化为 JSON 字符串放在 want.parameters.params */
  private handleWidgetRoute(want: Want): void {
    if (!want?.parameters?.params) {
      return;
    }
    try {
      const params: Record<string, Object> = JSON.parse(want.parameters.params as string);
      const targetDate = params.targetDate as string;
      if (targetDate) {
        AppStorage.setOrCreate(KEY_WIDGET_TARGET_DATE, targetDate);
      }
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(DOMAIN, 'EntryAbility', 'parse widget params failed: %{public}s', err.message);
    }
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // 开启全屏沉浸式布局，让内容延伸到状态栏与导航条区域
    try {
      const mainWindow = windowStage.getMainWindowSync();
      mainWindow.setWindowLayoutFullScreen(true);
      // iOS 风格浅色背景（#F2F2F7），状态栏图标/文字用黑色以保证对比度
      mainWindow.setWindowSystemBarProperties({ statusBarContentColor: '#000000' });
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(DOMAIN, 'EntryAbility', 'set fullscreen failed: %{public}d %{public}s', err.code, err.message);
    }

    windowStage.loadContent('pages/Index', (err: BusinessError) => {
      if (err.code) {
        hilog.error(DOMAIN, 'EntryAbility', 'loadContent failed: %{public}d %{public}s', err.code, err.message);
        return;
      }
      hilog.info(DOMAIN, 'EntryAbility', 'loadContent succeeded');
    });
  }

  onForeground(): void {}
  onBackground(): void {}
  onDestroy(): void {}
}