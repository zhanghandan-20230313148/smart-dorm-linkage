/** 本次执行结果：触发、跳过、被覆盖、异常 */
export type LogResult = 'triggered' | 'skipped' | 'overridden' | 'error';

/**
 * 执行日志：对应需求说明书 6.6 节
 */
export interface RuleLog {
  /** 执行时间（ISO 字符串） */
  time: string;
  /** 触发或跳过的规则编号 */
  ruleId: string;
  /** 规则名称 */
  ruleName: string;
  /** 本次执行结果 */
  result: LogResult;
  /** 触发条件、被覆盖原因或异常说明 */
  detail: string;
}
