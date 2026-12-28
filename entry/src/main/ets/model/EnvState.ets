/**
 * 环境数据：对应需求说明书 6.2 节
 * 温度 10-35，湿度 20-90，光照 0-1000
 */
export interface EnvState {
  /** 环境温度（℃） */
  temperature: number;
  /** 环境湿度（%） */
  humidity: number;
  /** 光照强度（lux） */
  light: number;
}
