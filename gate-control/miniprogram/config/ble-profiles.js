/**
 * 市面主流 BLE 串口透传模块匹配参数预置表
 *
 * 说明：
 * - 以下为各模块公开资料中的出厂默认 GATT 参数，用于连接「自有」门闸设备。
 * - 不同批次/固件/厂商定制版可能改过广播名、UUID 或配对方式，使用前请以设备手册
 *   或门闸厂家提供的参数为准核对；对不上时用「自定义设备」手动填写。
 * - 匹配码/开门指令不在预置之列：请填写你自己设备设置的匹配码与开门指令。
 * - 配对方式：none=无配对直接连接；just-works=系统自动配对确认；
 *   passkey=连接时系统弹窗输入设备匹配码（在设备端设置）。
 */
const PROFILES = [
  {
    id: 'hm10',
    name: 'HM-10 / HM-11（CC2540/CC2541）',
    broadcastNames: ['HMSoft', 'HM-10', 'HM-11', 'BT05'],
    serviceUUID: '0000FFE0-0000-1000-8000-00805F9B34FB',
    writeUUID: '0000FFE1-0000-1000-8000-00805F9B34FB',
    notifyUUID: '0000FFE1-0000-1000-8000-00805F9B34FB',
    pairing: 'none',
    pairingNote: '出厂默认无配对；若设备端开启了配对（AT+TYPE），连接时按设备设置的匹配码输入',
    commandFormat: 'ascii',
    commandExample: 'OPEN',
    note: '经典 BLE 透传，写/通知共用 FFE1 特征；单包建议 ≤20 字节'
  },
  {
    id: 'cc2541',
    name: 'CC2541 通用透传模块',
    broadcastNames: ['BT05', 'CC2541', 'BLE-CC41', 'MLT-BT05'],
    serviceUUID: '0000FFE0-0000-1000-8000-00805F9B34FB',
    writeUUID: '0000FFE1-0000-1000-8000-00805F9B34FB',
    notifyUUID: '0000FFE1-0000-1000-8000-00805F9B34FB',
    pairing: 'none',
    pairingNote: '多数为无配对透传；个别固件需 Just Works 确认',
    commandFormat: 'ascii',
    commandExample: 'OPEN',
    note: '与 HM-10 协议兼容的国产透传模块常见参数'
  },
  {
    id: 'hc08',
    name: 'HC-08（CC2541）',
    broadcastNames: ['HC-08'],
    serviceUUID: '0000FFE0-0000-1000-8000-00805F9B34FB',
    writeUUID: '0000FFE1-0000-1000-8000-00805F9B34FB',
    notifyUUID: '0000FFE1-0000-1000-8000-00805F9B34FB',
    pairing: 'none',
    pairingNote: '默认无配对；可通过 AT 指令开启配对并设置匹配码',
    commandFormat: 'ascii',
    commandExample: 'OPEN',
    note: '汇承 HC-08，串口透传，波特率等在设备端配置'
  },
  {
    id: 'jdy08',
    name: 'JDY-08 / JDY-10（透传）',
    broadcastNames: ['JDY-08', 'JDY-10', 'JDY-16', 'JDY'],
    serviceUUID: '0000FFE0-0000-1000-8000-00805F9B34FB',
    writeUUID: '0000FFE1-0000-1000-8000-00805F9B34FB',
    notifyUUID: '0000FFE1-0000-1000-8000-00805F9B34FB',
    pairing: 'none',
    pairingNote: '默认无配对；部分固件支持设置连接密码，请按手册核对',
    commandFormat: 'ascii',
    commandExample: 'OPEN',
    note: 'JDY 系列常见 FFE0/FFE1；个别型号/固件为 FFF0 服务，见下一条'
  },
  {
    id: 'jdy-fff0',
    name: 'JDY 系列（FFF0 服务版）',
    broadcastNames: ['JDY-16', 'JDY-18', 'JDY-19', 'JDY'],
    serviceUUID: '0000FFF0-0000-1000-8000-00805F9B34FB',
    writeUUID: '0000FFF1-0000-1000-8000-00805F9B34FB',
    notifyUUID: '0000FFF1-0000-1000-8000-00805F9B34FB',
    pairing: 'none',
    pairingNote: '默认无配对；以设备手册为准',
    commandFormat: 'hex',
    commandExample: 'A1 01 01 A3',
    note: '部分 JDY 固件使用 FFF0/FFF1，指令多为十六进制帧（示例仅为格式示意）'
  },
  {
    id: 'esp32-nus',
    name: 'ESP32 / ESP32-C3（Nordic UART）',
    broadcastNames: ['ESP32', 'ESP32C3', 'Nordic_UART', 'UART Service'],
    serviceUUID: '6E400001-B5A3-F393-E0A9-E50E24DCCA9E',
    writeUUID: '6E400002-B5A3-F393-E0A9-E50E24DCCA9E',
    notifyUUID: '6E400003-B5A3-F393-E0A9-E50E24DCCA9E',
    pairing: 'just-works',
    pairingNote: '取决于固件：多数示例工程无配对或 Just Works；开启 bonding 时系统弹窗确认',
    commandFormat: 'ascii',
    commandExample: 'OPEN\n',
    note: 'Nordic UART Service：RX(…0002) 写入、TX(…0003) 通知；自研 ESP32 门禁板最常见'
  },
  {
    id: 'at09',
    name: 'AT-09（HM-10 兼容）',
    broadcastNames: ['AT-09', 'HMSoft'],
    serviceUUID: '0000FFE0-0000-1000-8000-00805F9B34FB',
    writeUUID: '0000FFE1-0000-1000-8000-00805F9B34FB',
    notifyUUID: '0000FFE1-0000-1000-8000-00805F9B34FB',
    pairing: 'none',
    pairingNote: '默认无配对，AT 指令集与 HM-10 相近',
    commandFormat: 'ascii',
    commandExample: 'OPEN',
    note: 'HM-10 兼容模块，FFE0/FFE1 透传'
  },
  {
    id: 'dxbt05',
    name: 'DX-BT05 / BT05 系列',
    broadcastNames: ['DX-BT05', 'BT05'],
    serviceUUID: '0000FFE0-0000-1000-8000-00805F9B34FB',
    writeUUID: '0000FFE1-0000-1000-8000-00805F9B34FB',
    notifyUUID: '0000FFE1-0000-1000-8000-00805F9B34FB',
    pairing: 'none',
    pairingNote: '默认无配对透传',
    commandFormat: 'ascii',
    commandExample: 'OPEN',
    note: '达希 DX-BT05 等 BT05 系列，FFE0/FFE1'
  },
  {
    id: 'nrf52-nus',
    name: 'nRF52 系列（Nordic UART）',
    broadcastNames: ['Nordic_UART', 'nRF52', 'UART'],
    serviceUUID: '6E400001-B5A3-F393-E0A9-E50E24DCCA9E',
    writeUUID: '6E400002-B5A3-F393-E0A9-E50E24DCCA9E',
    notifyUUID: '6E400003-B5A3-F393-E0A9-E50E24DCCA9E',
    pairing: 'just-works',
    pairingNote: '视固件：多数示例无配对或系统配对确认',
    commandFormat: 'ascii',
    commandExample: 'OPEN\n',
    note: 'Nordic 官方 UART 服务，nRF52832/52840 自研门禁板常见'
  },
  {
    id: 'custom',
    name: '自定义设备（手动填 UUID）',
    broadcastNames: [],
    serviceUUID: '',
    writeUUID: '',
    notifyUUID: '',
    pairing: 'none',
    pairingNote: '按设备手册选择配对方式',
    commandFormat: 'ascii',
    commandExample: '',
    note: '预置表里没有的模块：照设备手册填服务/写/通知 UUID'
  }
];

function getProfile(id) {
  return PROFILES.find(p => p.id === id) || PROFILES[PROFILES.length - 1];
}
/** 按广播名猜测模块类型（仅作提示，用户可改） */
function guessProfile(deviceName, advertisedServiceUUIDs) {
  const n = String(deviceName || '').toLowerCase();
  if (n) {
    for (const p of PROFILES) {
      if (p.id === 'custom') continue;
      if (p.broadcastNames.some(b => n.includes(b.toLowerCase()))) return p;
    }
  }
  // 广播名对不上时，按广播里携带的服务 UUID 识别协议族
  const svcs = (advertisedServiceUUIDs || []).map(u => String(u).toUpperCase());
  const has = frag => svcs.some(u => u.includes(frag));
  if (has('6E400001')) return getProfile('esp32-nus');
  if (has('FFF0')) return getProfile('jdy-fff0');
  if (has('FFE0')) return getProfile('hm10');
  return null;
}

module.exports = { PROFILES, getProfile, guessProfile };
