/** 条件绑定的环境项 */
export type EnvKey = 'temperature' | 'humidity' | 'light';

/** 比较运算符：大于、小于、等于 */
export type CompareOperator = '>' | '<' | '=';

/**
 * 规则条件：对应需求说明书 6.3 节
 */
export interface RuleCondition {
  /** 条件绑定的环境项 */
  envKey: EnvKey;
  /** 比较运算符 */
  operator: CompareOperator;
  /** 阈值 */
  threshold: number;
}
