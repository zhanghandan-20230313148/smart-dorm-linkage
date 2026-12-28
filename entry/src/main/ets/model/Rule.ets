import { RuleCondition } from './RuleCondition';
import { RuleAction } from './RuleAction';

/**
 * 规则：对应需求说明书 6.4 节
 * conditions 长度为 1 是单条件，长度为 2 是双条件 AND（同时满足才触发）
 */
export interface Rule {
  /** 规则编号 */
  id: string;
  /** 规则名称 */
  name: string;
  /** 规则是否启用 */
  enabled: boolean;
  /** 优先级，数字越小越先执行 */
  priority: number;
  /** 条件列表，全部满足才触发 */
  conditions: RuleCondition[];
  /** 触发后要执行的设备动作列表 */
  actions: RuleAction[];
}
