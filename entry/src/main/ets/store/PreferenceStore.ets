import { preferences } from '@kit.ArkData';
import { Context } from '@kit.AbilityKit';
import { DeviceInfo } from '../model/DeviceInfo';
import { EnvState } from '../model/EnvState';
import { Rule } from '../model/Rule';
import { RuleLog } from '../model/RuleLog';
import { defaultDevices, defaultEnv, defaultRules } from '../model/Defaults';

/** 持久化存储键，对应需求说明书第 9 节 */
const KEY_RULES: string = 'smartdorm.rules';
const KEY_DEVICES: string = 'smartdorm.devices';
const KEY_ENV: string = 'smartdorm.env';
const KEY_LOGS: string = 'smartdorm.logs';
const STORE_NAME: string = 'smartdorm';

/**
 * 本地存储封装：基于 Preferences 保存规则、设备、环境和日志。
 * 复杂对象序列化为 JSON 字符串写入；读取失败或本地无数据时回到默认值，不让界面卡住。
 */
export class PreferenceStore {
  private prefs: preferences.Preferences;

  private constructor(prefs: preferences.Preferences) {
    this.prefs = prefs;
  }

  /** 打开（或创建）本应用的 Preferences 实例 */
  static async create(context: Context): Promise<PreferenceStore> {
    const prefs: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    return new PreferenceStore(prefs);
  }

  /** 把对象序列化为 JSON 字符串写入并落盘 */
  private async saveJson(key: string, value: object): Promise<void> {
    await this.prefs.put(key, JSON.stringify(value));
    await this.prefs.flush();
  }

  async saveRules(rules: Rule[]): Promise<void> {
    await this.saveJson(KEY_RULES, rules);
  }

  async loadRules(): Promise<Rule[]> {
    try {
      const raw: string = await this.prefs.get(KEY_RULES, '') as string;
      if (!raw) {
        return defaultRules();
      }
      return JSON.parse(raw) as Rule[];
    } catch (error) {
      return defaultRules();
    }
  }

  async saveDevices(devices: DeviceInfo[]): Promise<void> {
    await this.saveJson(KEY_DEVICES, devices);
  }

  async loadDevices(): Promise<DeviceInfo[]> {
    try {
      const raw: string = await this.prefs.get(KEY_DEVICES, '') as string;
      if (!raw) {
        return defaultDevices();
      }
      return JSON.parse(raw) as DeviceInfo[];
    } catch (error) {
      return defaultDevices();
    }
  }

  async saveEnv(env: EnvState): Promise<void> {
    await this.saveJson(KEY_ENV, env);
  }

  async loadEnv(): Promise<EnvState> {
    try {
      const raw: string = await this.prefs.get(KEY_ENV, '') as string;
      if (!raw) {
        return defaultEnv();
      }
      return JSON.parse(raw) as EnvState;
    } catch (error) {
      return defaultEnv();
    }
  }

  async saveLogs(logs: RuleLog[]): Promise<void> {
    await this.saveJson(KEY_LOGS, logs);
  }

  async loadLogs(): Promise<RuleLog[]> {
    try {
      const raw: string = await this.prefs.get(KEY_LOGS, '') as string;
      if (!raw) {
        return [];
      }
      return JSON.parse(raw) as RuleLog[];
    } catch (error) {
      return [];
    }
  }
}
