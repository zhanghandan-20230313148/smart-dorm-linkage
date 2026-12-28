import { DeviceInfo } from '../model/DeviceInfo';
import { EnvState } from '../model/EnvState';
import { Rule } from '../model/Rule';
import { RuleAction } from '../model/RuleAction';
import { RuleCondition } from '../model/RuleCondition';
import { RuleLog } from '../model/RuleLog';

/** 规则校验结果 */
export interface ValidateResult {
  ok: boolean;
  message: string;
}

/** 规则引擎一次运行的结果：动作列表 + 日志列表 */
export interface EvaluateResult {
  actions: RuleAction[];
  logs: RuleLog[];
}

/** 同一设备上一条生效动作的记录，用于冲突覆盖判断 */
interface LastAction {
  ruleId: string;
  ruleName: string;
  logIndex: number;
}

/**
 * 规则引擎：纯逻辑计算，不直接改界面状态。
 * 输入环境数据和规则列表，输出本轮要执行的动作和执行日志。
 */
export class RuleEngine {
  /**
   * 判断单条条件是否满足。
   * 环境项取不到数值时返回 false。
   */
  static matches(condition: RuleCondition, env: EnvState): boolean {
    let current: number | undefined;
    if (condition.envKey === 'temperature') {
      current = env.temperature;
    } else if (condition.envKey === 'humidity') {
      current = env.humidity;
    } else if (condition.envKey === 'light') {
      current = env.light;
    }
    if (typeof current !== 'number') {
      return false;
    }
    switch (condition.operator) {
      case '>':
        return current > condition.threshold;
      case '<':
        return current < condition.threshold;
      case '=':
        return current === condition.threshold;
      default:
        return false;
    }
  }

  /**
   * 把一条条件拼成可读文字，带上当时的实际环境值，例如“温度 29 > 28”。
   */
  static conditionText(c: RuleCondition, env: EnvState): string {
    let current: number | undefined;
    let label: string;
    if (c.envKey === 'temperature') {
      current = env.temperature;
      label = '温度';
    } else if (c.envKey === 'humidity') {
      current = env.humidity;
      label = '湿度';
    } else {
      current = env.light;
      label = '光照';
    }
    const cur: string = current === undefined ? '—' : String(current);
    return `${label} ${cur} ${c.operator} ${c.threshold}`;
  }

  /**
   * 校验规则是否合法。
   * 阈值为空、不是数字、条件列表为空时返回不通过。
   */
  static validateRule(rule: Rule): ValidateResult {
    if (!rule.id || !rule.name) {
      return { ok: false, message: '规则编号或名称为空' };
    }
    if (!rule.conditions || rule.conditions.length === 0) {
      return { ok: false, message: '条件列表为空' };
    }
    for (const c of rule.conditions) {
      if (c.envKey !== 'temperature' && c.envKey !== 'humidity' && c.envKey !== 'light') {
        return { ok: false, message: '环境项无效' };
      }
      if (c.operator !== '>' && c.operator !== '<' && c.operator !== '=') {
        return { ok: false, message: '比较运算符无效' };
      }
      if (typeof c.threshold !== 'number' || Number.isNaN(c.threshold)) {
        return { ok: false, message: '阈值不是有效数字' };
      }
    }
    return { ok: true, message: 'ok' };
  }

  /**
   * 按当前环境计算本轮规则结果。
   * 优先级数字越小先执行；后执行的规则覆盖同一设备上先前的动作，并记 overridden 日志。
   *
   * @param env 当前环境数据
   * @param rules 规则列表
   * @param devices 设备列表，用于校验动作里的设备编号是否存在
   */
  static evaluate(env: EnvState, rules: Rule[], devices: DeviceInfo[]): EvaluateResult {
    const logs: RuleLog[] = [];
    const actions: RuleAction[] = [];
    const lastOnDevice: Map<string, LastAction> = new Map();
    let step: number = 0;

    const sorted: Rule[] = [...rules].sort((a: Rule, b: Rule) => a.priority - b.priority);

    for (const rule of sorted) {
      const time = new Date().toISOString();
      const summary: string = rule.conditions.map((c: RuleCondition) => RuleEngine.conditionText(c, env)).join('、');

      if (!rule.enabled) {
        logs.push({ time, ruleId: rule.id, ruleName: rule.name, result: 'skipped', detail: '规则已停用' });
        continue;
      }

      const check: ValidateResult = RuleEngine.validateRule(rule);
      if (!check.ok) {
        logs.push({ time, ruleId: rule.id, ruleName: rule.name, result: 'error', detail: check.message });
        continue;
      }

      const matched: boolean = rule.conditions.every((c: RuleCondition) => RuleEngine.matches(c, env));
      if (!matched) {
        logs.push({ time, ruleId: rule.id, ruleName: rule.name, result: 'skipped', detail: `条件未全部满足（${summary}）` });
        continue;
      }

      for (const act of rule.actions) {
        const device: DeviceInfo | undefined = devices.find((d: DeviceInfo) => d.id === act.deviceId);
        if (!device) {
          logs.push({
            time,
            ruleId: rule.id,
            ruleName: rule.name,
            result: 'skipped',
            detail: `设备 ${act.deviceId} 不存在，该动作跳过`
          });
          continue;
        }

        const previous: LastAction | undefined = lastOnDevice.get(act.deviceId);
        if (previous) {
          logs[previous.logIndex].result = 'overridden';
          logs[previous.logIndex].detail = `被 ${rule.id} 覆盖（同一设备后执行的规则生效）`;
        }

        actions.push(act);
        step += 1;
        const logIndex: number = logs.length;
        logs.push({
          time,
          ruleId: rule.id,
          ruleName: rule.name,
          result: 'triggered',
          detail: `第 ${step} 步：条件满足（${summary}）；对 ${device.name} 执行档位 ${act.targetLevel}`
        });
        lastOnDevice.set(act.deviceId, { ruleId: rule.id, ruleName: rule.name, logIndex });
      }
    }

    return { actions, logs };
  }
}
