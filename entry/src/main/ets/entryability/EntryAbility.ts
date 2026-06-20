import { UIAbility, AbilityConstant, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {}

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // 开启全屏沉浸式布局，让内容延伸到状态栏与导航条区域
    try {
      const mainWindow = windowStage.getMainWindowSync();
      mainWindow.setWindowLayoutFullScreen(true);
      // 头部为深色渐变，状态栏图标/文字用白色以保证对比度
      mainWindow.setWindowSystemBarProperties({ statusBarContentColor: '#FFFFFF' });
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