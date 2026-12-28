/**
 * 设备类型：switch 开关类、climate 空调类、curtain 窗帘类、fan 风扇类
 */
export type DeviceType = 'switch' | 'climate' | 'curtain' | 'fan';

/**
 * 设备信息：对应需求说明书 6.1 节
 */
export interface DeviceInfo {
  /** 设备编号：light / ac / curtain / fan */
  id: string;
  /** 界面显示的设备名称 */
  name: string;
  /** 设备类型，决定界面档位的显示方式 */
  type: DeviceType;
  /** 设备是否开启 */
  powerOn: boolean;
  /** 亮度 0-100 / 空调温度 16-30 / 窗帘开合 0-100 / 风扇档位 0-2 */
  level: number;
}
