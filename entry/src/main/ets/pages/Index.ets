import { RuleEngine } from '../engine/RuleEngine';
import { DeviceInfo } from '../model/DeviceInfo';
import { EnvState } from '../model/EnvState';
import { Rule } from '../model/Rule';
import { RuleLog } from '../model/RuleLog';
import { Scene, defaultDevices, defaultEnv, defaultRules, scenes } from '../model/Defaults';
import { PreferenceStore } from '../store/PreferenceStore';

/** 环境项中文名称 */
function envKeyLabel(key: string): string {
  if (key === 'temperature') {
    return '温度';
  }
  if (key === 'humidity') {
    return '湿度';
  }
  return '光照';
}

/** 设备档位的展示文字 */
function deviceLevelText(device: DeviceInfo): string {
  if (device.type === 'climate') {
    return `制冷 ${device.level}℃`;
  }
  if (device.type === 'fan') {
    if (device.level === 0) {
      return '已关闭';
    }
    return `${device.level} 档`;
  }
  return `${device.level}%`;
}

/** 日志结果对应的颜色 */
function resultColor(result: string): string {
  if (result === 'triggered') {
    return '#2E7D32';
  }
  if (result === 'overridden') {
    return '#EF6C00';
  }
  if (result === 'error') {
    return '#C62828';
  }
  return '#757575';
}

@Entry
@Component
struct Index {
  @State devices: DeviceInfo[] = defaultDevices();
  @State rules: Rule[] = defaultRules();
  @State env: EnvState = defaultEnv();
  @State logs: RuleLog[] = [];
  @State statusText: string = '调整环境参数或载入场景后，点击「运行规则引擎」。';
  private store: PreferenceStore | null = null;

  async aboutToAppear(): Promise<void> {
    this.store = await PreferenceStore.create(getContext(this));
    this.devices = await this.store.loadDevices();
    this.rules = await this.store.loadRules();
    this.env = await this.store.loadEnv();
    this.logs = await this.store.loadLogs();
  }

  onPageHide(): void {
    this.persist();
  }

  /** 把当前四类数据写入本地 Preferences */
  private async persist(): Promise<void> {
    if (!this.store) {
      return;
    }
    await this.store.saveRules(this.rules);
    await this.store.saveDevices(this.devices);
    await this.store.saveEnv(this.env);
    await this.store.saveLogs(this.logs);
  }

  /** 载入预设场景的环境参数 */
  private applyScene(scene: Scene): void {
    this.env = { temperature: scene.env.temperature, humidity: scene.env.humidity, light: scene.env.light };
    this.statusText = `已载入场景「${scene.name}」，可运行规则查看联动结果。`;
    this.persist();
  }

  /** 运行规则引擎，把命中动作落到设备上，并追加日志 */
  private async runRules(): Promise<void> {
    const result = RuleEngine.evaluate(this.env, this.rules, this.devices);

    const nextDevices: DeviceInfo[] = this.devices.map((d: DeviceInfo): DeviceInfo => {
      return { id: d.id, name: d.name, type: d.type, powerOn: d.powerOn, level: d.level };
    });
    for (const act of result.actions) {
      const target: DeviceInfo | undefined = nextDevices.find((d: DeviceInfo) => d.id === act.deviceId);
      if (!target) {
        continue;
      }
      target.level = act.targetLevel;
      if (target.type === 'fan' || target.type === 'switch' || target.type === 'curtain') {
        target.powerOn = act.targetLevel > 0;
      } else {
        target.powerOn = true;
      }
    }

    this.devices = nextDevices;
    this.logs = result.logs.concat(this.logs);
    this.statusText = `本轮共产生 ${result.actions.length} 个设备动作，${result.logs.length} 条执行记录。`;
    await this.persist();
  }

  /** 切换规则启停 */
  private toggleRule(ruleId: string, enabled: boolean): void {
    this.rules = this.rules.map((r: Rule): Rule => {
      if (r.id === ruleId) {
        return { id: r.id, name: r.name, enabled: enabled, priority: r.priority, conditions: r.conditions, actions: r.actions };
      }
      return r;
    });
    this.persist();
  }

  private ruleConditionText(rule: Rule): string {
    return rule.conditions.map(c => `${envKeyLabel(c.envKey)} ${c.operator} ${c.threshold}`).join(' 且 ');
  }

  build() {
    Scroll() {
      Column() {
        Text('智舍联动台 SmartDormLinkage').fontSize(22).fontWeight(FontWeight.Bold).margin({ top: 12, bottom: 4 });
        Text('环境满足条件时，按优先级自动控制宿舍设备').fontSize(13).fontColor('#757575').margin({ bottom: 12 });

        // 环境参数
        Column() {
          Text('环境参数').fontSize(16).fontWeight(FontWeight.Bold).margin({ bottom: 4 });
          Row() {
            Text('温度').width(72).fontSize(14);
            Slider({ min: 10, max: 35, value: this.env.temperature, step: 1, style: SliderStyle.OutSet })
              .layoutWeight(1)
              .onChange((v: number) => {
                this.env = { temperature: v, humidity: this.env.humidity, light: this.env.light };
                this.persist();
              });
            Text(`${this.env.temperature}℃`).width(72).textAlign(TextAlign.End).fontSize(14);
          }
          .width('100%').padding({ top: 8, bottom: 8 });
          Row() {
            Text('湿度').width(72).fontSize(14);
            Slider({ min: 20, max: 90, value: this.env.humidity, step: 1, style: SliderStyle.OutSet })
              .layoutWeight(1)
              .onChange((v: number) => {
                this.env = { temperature: this.env.temperature, humidity: v, light: this.env.light };
                this.persist();
              });
            Text(`${this.env.humidity}%`).width(72).textAlign(TextAlign.End).fontSize(14);
          }
          .width('100%').padding({ top: 8, bottom: 8 });
          Row() {
            Text('光照').width(72).fontSize(14);
            Slider({ min: 0, max: 1000, value: this.env.light, step: 1, style: SliderStyle.OutSet })
              .layoutWeight(1)
              .onChange((v: number) => {
                this.env = { temperature: this.env.temperature, humidity: this.env.humidity, light: v };
                this.persist();
              });
            Text(`${this.env.light}lux`).width(72).textAlign(TextAlign.End).fontSize(14);
          }
          .width('100%').padding({ top: 8, bottom: 8 });
        }
        .width('100%').padding(12).backgroundColor('#EEF3FA').borderRadius(12).margin({ bottom: 12 });

        // 场景与运行
        Row() {
          ForEach(scenes(), (scene: Scene) => {
            Button(scene.name)
              .layoutWeight(1)
              .margin({ right: 8 })
              .backgroundColor('#D6E4FF')
              .fontColor('#1F3864')
              .onClick(() => this.applyScene(scene));
          }, (scene: Scene) => scene.id);
          Button('运行规则引擎')
            .layoutWeight(1)
            .backgroundColor('#1F3864')
            .onClick(() => this.runRules());
        }
        .width('100%').margin({ bottom: 8 });

        Text(this.statusText).fontSize(13).fontColor('#1F3864').margin({ bottom: 12 });

        // 设备状态
        Text('设备状态').fontSize(16).fontWeight(FontWeight.Bold).margin({ bottom: 8 });
        ForEach(this.devices, (device: DeviceInfo) => {
          Row() {
            Column() {
              Text(device.name).fontSize(16).fontWeight(FontWeight.Bold);
              Text(device.powerOn ? '开启' : '关闭').fontSize(12).fontColor('#757575');
            }.alignItems(HorizontalAlign.Start).layoutWeight(1);
            Text(deviceLevelText(device)).fontSize(15).fontColor('#1F3864');
          }
          .width('100%')
          .padding(12)
          .margin({ bottom: 8 })
          .backgroundColor('#FFFFFF')
          .borderRadius(10);
        }, (device: DeviceInfo) => `${device.id}-${device.level}-${device.powerOn}`);

        // 规则列表
        Text('规则列表').fontSize(16).fontWeight(FontWeight.Bold).margin({ top: 12, bottom: 8 });
        ForEach(this.rules, (rule: Rule) => {
          Column() {
            Row() {
              Column() {
                Text(`${rule.id} ${rule.name}`).fontSize(15).fontWeight(FontWeight.Bold);
                Text(this.ruleConditionText(rule)).fontSize(12).fontColor('#757575').margin({ top: 4 });
              }.alignItems(HorizontalAlign.Start).layoutWeight(1);
              Toggle({ type: ToggleType.Switch, isOn: rule.enabled })
                .onChange((on: boolean) => this.toggleRule(rule.id, on));
            }
            Row() {
              Text(`优先级 ${rule.priority}（数字小先执行）`).fontSize(12).fontColor('#90A4AE');
            }.margin({ top: 6 });
          }
          .width('100%')
          .padding(12)
          .margin({ bottom: 8 })
          .backgroundColor('#FFFFFF')
          .borderRadius(10);
        }, (rule: Rule) => `${rule.id}-${rule.enabled}`);

        // 执行日志
        Text('执行日志').fontSize(16).fontWeight(FontWeight.Bold).margin({ top: 12, bottom: 8 });
        if (this.logs.length === 0) {
          Text('暂无日志。').fontSize(13).fontColor('#757575');
        } else {
          ForEach(this.logs, (log: RuleLog) => {
            Row() {
              Column() {
                Text(`${log.ruleId} ${log.ruleName}`).fontSize(13).fontWeight(FontWeight.Bold);
                Text(log.detail).fontSize(12).fontColor('#555555').margin({ top: 3 });
              }.alignItems(HorizontalAlign.Start).layoutWeight(1);
              Text(log.result).fontSize(12).fontColor(resultColor(log.result));
            }
            .width('100%')
            .padding(10)
            .margin({ bottom: 6 })
            .backgroundColor('#FFFFFF')
            .borderRadius(8);
          }, (log: RuleLog) => `${log.ruleId}-${log.time}`);
        }
      }
      .width('100%')
      .padding(16)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F2F4F8');
  }
}
