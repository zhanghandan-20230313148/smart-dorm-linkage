import { describe, it, expect } from '@ohos/hypium';
import { RuleEngine } from '../main/ets/engine/RuleEngine';
import { defaultDevices, defaultRules } from '../main/ets/model/Defaults';
import { Rule } from '../main/ets/model/Rule';
import { RuleLog } from '../main/ets/model/RuleLog';
import { EnvState } from '../main/ets/model/EnvState';

/** 取某条规则在本轮日志里的结果 */
function logResultOf(logs: RuleLog[], ruleId: string): string {
  const hit = logs.find((l) => l.ruleId === ruleId);
  return hit ? hit.result : 'none';
}

export default function localUnitTest() {
  describe('智舍联动台规则引擎 T1-T6', () => {
    // T1 正常工况：高温高湿偏暗，R1/R2/R3 命中，R4 跳过
    it('T1 正常工况 高温高湿偏暗', 0, () => {
      const env: EnvState = { temperature: 29, humidity: 65, light: 100 };
      const result = RuleEngine.evaluate(env, defaultRules(), defaultDevices());
      const hasFan = result.actions.some((a) => a.deviceId === 'fan' && a.targetLevel === 2);
      const hasLight = result.actions.some((a) => a.deviceId === 'light' && a.targetLevel === 80);
      const hasCurtain = result.actions.some((a) => a.deviceId === 'curtain');
      expect(hasFan).assertTrue();
      expect(hasLight).assertTrue();
      expect(hasCurtain).assertFalse();
      // R1 先开空调，R2 后执行同一台空调，R1 的记录被覆盖
      expect(logResultOf(result.logs, 'R1')).assertEqual('overridden');
    });

    // T2 场景载入：深夜 24/50/50，只有 R3 暗光开灯命中
    it('T2 深夜场景 只开灯', 0, () => {
      const env: EnvState = { temperature: 24, humidity: 50, light: 50 };
      const result = RuleEngine.evaluate(env, defaultRules(), defaultDevices());
      const hasLight = result.actions.some((a) => a.deviceId === 'light' && a.targetLevel === 80);
      const hasAc = result.actions.some((a) => a.deviceId === 'ac');
      const hasFan = result.actions.some((a) => a.deviceId === 'fan');
      expect(hasLight).assertTrue();
      expect(hasAc).assertFalse();
      expect(hasFan).assertFalse();
    });

    // T3 边界：温度等于 28，不满足大于 28，R1/R2 都不触发
    it('T3 边界 温度等于28', 0, () => {
      const env: EnvState = { temperature: 28, humidity: 50, light: 300 };
      const result = RuleEngine.evaluate(env, defaultRules(), defaultDevices());
      expect(result.actions.length).assertEqual(0);
      expect(logResultOf(result.logs, 'R1')).assertEqual('skipped');
      expect(logResultOf(result.logs, 'R2')).assertEqual('skipped');
    });

    // T4 边界：光照等于 200，不满足小于 200，R3 不触发
    it('T4 边界 光照等于200', 0, () => {
      const env: EnvState = { temperature: 25, humidity: 50, light: 200 };
      const result = RuleEngine.evaluate(env, defaultRules(), defaultDevices());
      expect(result.actions.length).assertEqual(0);
      expect(logResultOf(result.logs, 'R3')).assertEqual('skipped');
    });

    // T5 异常：规则阈值不是有效数字，校验不通过并记 error 日志
    it('T5 异常 阈值非法', 0, () => {
      const badRule: Rule = {
        id: 'R9',
        name: '非法阈值',
        enabled: true,
        priority: 9,
        conditions: [{ envKey: 'temperature', operator: '>', threshold: Number.NaN }],
        actions: [{ deviceId: 'ac', targetLevel: 26 }]
      };
      expect(RuleEngine.validateRule(badRule).ok).assertFalse();
      const env: EnvState = { temperature: 30, humidity: 50, light: 300 };
      const result = RuleEngine.evaluate(env, [badRule], defaultDevices());
      expect(logResultOf(result.logs, 'R9')).assertEqual('error');
    });

    // T6 异常：动作指向不存在的设备编号，该动作跳过并记日志
    it('T6 异常 设备编号不存在', 0, () => {
      const ghostRule: Rule = {
        id: 'R10',
        name: '不存在设备',
        enabled: true,
        priority: 9,
        conditions: [{ envKey: 'temperature', operator: '>', threshold: 28 }],
        actions: [{ deviceId: 'ghost', targetLevel: 2 }]
      };
      const env: EnvState = { temperature: 30, humidity: 50, light: 300 };
      const result = RuleEngine.evaluate(env, [ghostRule], defaultDevices());
      expect(result.actions.length).assertEqual(0);
      expect(logResultOf(result.logs, 'R10')).assertEqual('skipped');
      const ghostLog = result.logs.find((l) => l.ruleId === 'R10');
      expect(ghostLog !== undefined && ghostLog.detail.indexOf('ghost') >= 0).assertTrue();
    });
  });
}
