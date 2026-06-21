import { UIAbility, AbilityConstant, Want, ConfigurationConstant, Configuration } from '@kit.AbilityKit';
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

  // 状态栏图标颜色跟随系统深浅色：深色用白色图标，浅色用黑色图标
  private async applyStatusBarColor(colorMode: ConfigurationConstant.ColorMode): Promise<void> {
    try {
      const win = await window.getLastWindow(this.context);
      const dark: boolean = colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
      win.setWindowSystemBarProperties({ statusBarContentColor: dark ? '#FFFFFF' : '#000000' });
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(DOMAIN, 'EntryAbility', 'set status bar color failed: %{public}d %{public}s', err.code, err.message);
    }
  }

  // 系统深浅色切换时实时更新状态栏图标颜色（背景由资源限定词自动切换）
  onConfigurationUpdate(newConfig: Configuration): void {
    this.applyStatusBarColor(newConfig.colorMode);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // 开启全屏沉浸式布局，让内容延伸到状态栏与导航条区域
    try {
      const mainWindow = windowStage.getMainWindowSync();
      mainWindow.setWindowLayoutFullScreen(true);
      this.applyStatusBarColor(this.context.config.colorMode);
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