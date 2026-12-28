import { common } from '@kit.AbilityKit';
import { RuleEngine } from '../engine/RuleEngine';
import { DeviceInfo } from '../model/DeviceInfo';
import { EnvState } from '../model/EnvState';
import { Rule } from '../model/Rule';
import { RuleLog } from '../model/RuleLog';
import { RuleCondition, EnvKey, CompareOperator } from '../model/RuleCondition';
import { RuleAction } from '../model/RuleAction';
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

/** 设备编号中文名称 */
function deviceKeyLabel(key: string): string {
  if (key === 'light') {
    return '照明灯';
  }
  if (key === 'ac') {
    return '空调';
  }
  if (key === 'curtain') {
    return '窗帘';
  }
  return '风扇';
}

/** 设备档位的展示文字 */
function deviceLevelText(device: DeviceInfo): string {
  if (device.type === 'climate') {
    return `制冷 ${device.level}℃`;
  }
  if (device.type === 'fan') {
    return device.level === 0 ? '已关闭' : `${device.level} 档`;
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

/** 规则表单里可选的环境项、运算符、设备 */
const ENV_KEYS: EnvKey[] = ['temperature', 'humidity', 'light'];
const ENV_LABELS: string[] = ['温度', '湿度', '光照'];
const OPERATORS: CompareOperator[] = ['>', '<', '='];
const DEVICE_KEYS: string[] = ['light', 'ac', 'curtain', 'fan'];
const DEVICE_LABELS: string[] = ['照明灯', '空调', '窗帘', '风扇'];

@Entry
@Component
struct Index {
  @State devices: DeviceInfo[] = defaultDevices();
  @State rules: Rule[] = defaultRules();
  @State env: EnvState = defaultEnv();
  @State logs: RuleLog[] = [];
  @State statusText: string = '调整环境参数或载入场景后，点击「运行规则引擎」。';

  // 规则新增 / 编辑表单状态
  @State showRuleForm: boolean = false;
  @State editingRuleId: string | null = null;
  @State formName: string = '';
  @State envIndex: number = 0;
  @State opIndex: number = 0;
  @State formThreshold: string = '';
  @State devIndex: number = 0;
  @State formLevel: string = '';
  @State formPriority: string = '';

  private store: PreferenceStore | null = null;
  private eventHub: common.EventHub = getContext(this).eventHub;

  /** 事件订阅回调：规则或设备变化后刷新提示文字 */
  private onStateChange = (payload: Record<string, string>): void => {
    this.statusText = payload.message;
  };

  async aboutToAppear(): Promise<void> {
    this.eventHub.on('rule-change', this.onStateChange);
    this.eventHub.on('device-change', this.onStateChange);

    this.store = await PreferenceStore.create(getContext(this));
    this.devices = await this.store.loadDevices();
    this.rules = await this.store.loadRules();
    this.env = await this.store.loadEnv();
    this.logs = await this.store.loadLogs();
  }

  onPageHide(): void {
    this.eventHub.off('rule-change', this.onStateChange);
    this.eventHub.off('device-change', this.onStateChange);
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
    this.eventHub.emit('device-change', { message: `已载入场景「${scene.name}」，可运行规则查看联动结果。` });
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
    this.eventHub.emit('device-change', { message: `本轮共产生 ${result.actions.length} 个设备动作，${result.logs.length} 条执行记录。` });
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
    this.eventHub.emit('rule-change', { message: enabled ? `规则 ${ruleId} 已启用。` : `规则 ${ruleId} 已停用。` });
    this.persist();
  }

  /** 打开空白表单，准备新增规则 */
  private openNewRule(): void {
    this.editingRuleId = null;
    this.formName = '';
    this.envIndex = 0;
    this.opIndex = 0;
    this.formThreshold = '';
    this.devIndex = 0;
    this.formLevel = '';
    this.formPriority = String(this.rules.length + 1);
    this.showRuleForm = true;
  }

  /** 用已有规则内容填充表单，准备编辑 */
  private openEditRule(rule: Rule): void {
    this.editingRuleId = rule.id;
    this.formName = rule.name;
    const firstCondition: RuleCondition = rule.conditions[0];
    this.envIndex = ENV_KEYS.indexOf(firstCondition.envKey);
    this.opIndex = OPERATORS.indexOf(firstCondition.operator);
    this.formThreshold = String(firstCondition.threshold);
    const firstAction: RuleAction = rule.actions[0];
    this.devIndex = DEVICE_KEYS.indexOf(firstAction.deviceId);
    this.formLevel = String(firstAction.targetLevel);
    this.formPriority = String(rule.priority);
    this.showRuleForm = true;
  }

  /** 保存新增或编辑后的规则 */
  private saveRule(): void {
    const name: string = this.formName.trim();
    const threshold: number = Number(this.formThreshold);
    const level: number = Number(this.formLevel);
    const priority: number = Number(this.formPriority);

    if (!name || Number.isNaN(threshold) || Number.isNaN(level) || Number.isNaN(priority)) {
      this.statusText = '请把名称、阈值、目标档位、优先级都填成有效数字。';
      return;
    }

    const condition: RuleCondition = {
      envKey: ENV_KEYS[this.envIndex],
      operator: OPERATORS[this.opIndex],
      threshold: threshold
    };
    const action: RuleAction = { deviceId: DEVICE_KEYS[this.devIndex], targetLevel: level };

    const isEdit: boolean = this.editingRuleId !== null;
    if (isEdit) {
      this.rules = this.rules.map((r: Rule): Rule => {
        if (r.id === this.editingRuleId) {
          return { id: r.id, name: name, enabled: r.enabled, priority: priority, conditions: [condition], actions: [action] };
        }
        return r;
      });
    } else {
      const newId: string = `R${this.rules.length + 1}`;
      const newRule: Rule = { id: newId, name: name, enabled: true, priority: priority, conditions: [condition], actions: [action] };
      this.rules = this.rules.concat(newRule);
    }

    this.showRuleForm = false;
    this.editingRuleId = null;
    this.persist();
    this.eventHub.emit('rule-change', { message: isEdit ? '规则已更新并保存到本地。' : '新规则已加入规则列表并保存到本地。' });
  }

  /** 取消编辑，关闭表单 */
  private cancelRuleForm(): void {
    this.showRuleForm = false;
    this.editingRuleId = null;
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

        // 规则列表标题与新增按钮
        Row() {
          Text('规则列表').fontSize(16).fontWeight(FontWeight.Bold).layoutWeight(1);
          Button('新增规则')
            .fontSize(13)
            .backgroundColor('#D6E4FF')
            .fontColor('#1F3864')
            .onClick(() => this.openNewRule());
        }
        .width('100%').margin({ top: 12, bottom: 8 });

        // 规则新增 / 编辑表单
        if (this.showRuleForm) {
          Column() {
            Text(this.editingRuleId ? '编辑规则' : '新增规则').fontSize(15).fontWeight(FontWeight.Bold).margin({ bottom: 8 });

            Row() {
              Text('规则名称').width(72).fontSize(14);
              TextInput({ placeholder: '例如 低温关空调', text: this.formName })
                .layoutWeight(1)
                .onChange((v: string) => { this.formName = v; });
            }
            .width('100%').padding({ top: 6, bottom: 6 });

            Row() {
              Text('条件').width(72).fontSize(14);
              Select(ENV_LABELS.map((label: string): SelectOption => { return { value: label }; }))
                .value(ENV_LABELS[this.envIndex])
                .onSelect((index: number) => { this.envIndex = index; });
              Select(OPERATORS.map((op: string): SelectOption => { return { value: op }; }))
                .value(OPERATORS[this.opIndex])
                .margin({ left: 8 })
                .onSelect((index: number) => { this.opIndex = index; });
              TextInput({ placeholder: '阈值', text: this.formThreshold })
                .layoutWeight(1)
                .margin({ left: 8 })
                .type(InputType.Number)
                .onChange((v: string) => { this.formThreshold = v; });
            }
            .width('100%').padding({ top: 6, bottom: 6 });

            Row() {
              Text('动作').width(72).fontSize(14);
              Select(DEVICE_LABELS.map((label: string): SelectOption => { return { value: label }; }))
                .value(DEVICE_LABELS[this.devIndex])
                .onSelect((index: number) => { this.devIndex = index; });
              TextInput({ placeholder: '档位/百分比', text: this.formLevel })
                .layoutWeight(1)
                .margin({ left: 8 })
                .type(InputType.Number)
                .onChange((v: string) => { this.formLevel = v; });
              Text('优先级').width(48).fontSize(14).margin({ left: 8 });
              TextInput({ placeholder: '数字', text: this.formPriority })
                .width(72)
                .type(InputType.Number)
                .onChange((v: string) => { this.formPriority = v; });
            }
            .width('100%').padding({ top: 6, bottom: 6 });

            Row() {
              Button('保存规则').layoutWeight(1).margin({ right: 8 }).onClick(() => this.saveRule());
              Button('取消').layoutWeight(1).backgroundColor('#E0E0E0').fontColor('#333333').onClick(() => this.cancelRuleForm());
            }
            .width('100%').padding({ top: 8, bottom: 8 });
          }
          .width('100%')
          .padding(12)
          .backgroundColor('#F7F9FC')
          .borderRadius(10)
          .margin({ bottom: 8 });
        }

        ForEach(this.rules, (rule: Rule) => {
          Column() {
            Row() {
              Column() {
                Text(`${rule.id} ${rule.name}`).fontSize(15).fontWeight(FontWeight.Bold);
                Text(this.ruleConditionText(rule)).fontSize(12).fontColor('#757575').margin({ top: 4 });
              }.alignItems(HorizontalAlign.Start).layoutWeight(1);
              Button('编辑')
                .fontSize(12)
                .margin({ right: 8 })
                .backgroundColor('#EEF3FA')
                .fontColor('#1F3864')
                .onClick(() => this.openEditRule(rule));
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
