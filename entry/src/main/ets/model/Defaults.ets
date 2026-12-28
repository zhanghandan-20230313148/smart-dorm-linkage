import { DeviceInfo } from './DeviceInfo';
import { EnvState } from './EnvState';
import { Rule } from './Rule';

/** 预设场景：一键载入一组环境参数 */
export interface Scene {
  /** 场景编号 */
  id: string;
  /** 场景名称 */
  name: string;
  /** 场景对应的环境参数 */
  env: EnvState;
}

/** 初始设备：照明灯、空调、窗帘、风扇 */
export function defaultDevices(): DeviceInfo[] {
  return [
    { id: 'light', name: '照明灯', type: 'switch', powerOn: false, level: 0 },
    { id: 'ac', name: '空调', type: 'climate', powerOn: false, level: 26 },
    { id: 'curtain', name: '窗帘', type: 'curtain', powerOn: true, level: 100 },
    { id: 'fan', name: '风扇', type: 'fan', powerOn: false, level: 0 }
  ];
}

/**
 * 初始规则：对应需求说明书 8.1 节
 * R1 高温开空调；R2 高温高湿强通风（双条件）；R3 暗光开灯；R4 强光关窗帘
 */
export function defaultRules(): Rule[] {
  return [
    {
      id: 'R1',
      name: '高温开空调',
      enabled: true,
      priority: 1,
      conditions: [{ envKey: 'temperature', operator: '>', threshold: 28 }],
      actions: [{ deviceId: 'ac', targetLevel: 26 }]
    },
    {
      id: 'R2',
      name: '高温高湿强通风',
      enabled: true,
      priority: 2,
      conditions: [
        { envKey: 'humidity', operator: '>', threshold: 60 },
        { envKey: 'temperature', operator: '>', threshold: 28 }
      ],
      actions: [
        { deviceId: 'fan', targetLevel: 2 },
        { deviceId: 'ac', targetLevel: 26 }
      ]
    },
    {
      id: 'R3',
      name: '暗光开灯',
      enabled: true,
      priority: 3,
      conditions: [{ envKey: 'light', operator: '<', threshold: 200 }],
      actions: [{ deviceId: 'light', targetLevel: 80 }]
    },
    {
      id: 'R4',
      name: '强光关窗帘',
      enabled: true,
      priority: 4,
      conditions: [{ envKey: 'light', operator: '>', threshold: 700 }],
      actions: [{ deviceId: 'curtain', targetLevel: 0 }]
    }
  ];
}

/** 默认环境参数 */
export function defaultEnv(): EnvState {
  return { temperature: 25, humidity: 50, light: 300 };
}

/** 两组预设场景：午休、深夜 */
export function scenes(): Scene[] {
  return [
    { id: 'noon', name: '午休', env: { temperature: 27, humidity: 55, light: 300 } },
    { id: 'night', name: '深夜', env: { temperature: 24, humidity: 50, light: 50 } }
  ];
}
