/**
 * 规则动作：对应需求说明书 6.5 节
 */
export interface RuleAction {
  /** 目标设备编号 */
  deviceId: string;
  /** 目标档位或目标状态值 */
  targetLevel: number;
}
