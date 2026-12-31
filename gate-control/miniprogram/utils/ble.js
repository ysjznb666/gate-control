/** 蓝牙指令组帧与 UUID 工具 */
/** ASCII 字符串 -> ArrayBuffer（支持 \n \r 转义写法） */
function asciiToBuffer(str) {
  const s = String(str || '').replace(/\\n/g, '\n').replace(/\\r/g, '\r');
  const buf = new ArrayBuffer(s.length);
  const view = new DataView(buf);
  for (let i = 0; i < s.length; i++) view.setUint8(i, s.charCodeAt(i) & 0xff);
  return buf;
}
/** 十六进制字符串（可带空格/0x/逗号）-> ArrayBuffer；非法返回 null */
function hexToBuffer(str) {
  const clean = String(str || '').replace(/0x/gi, '').replace(/[\s,，]/g, '');
  if (!clean || clean.length % 2 !== 0 || /[^0-9a-fA-F]/.test(clean)) return null;
  const buf = new ArrayBuffer(clean.length / 2);
  const view = new DataView(buf);
  for (let i = 0; i < clean.length; i += 2) view.setUint8(i / 2, parseInt(clean.substr(i, 2), 16));
  return buf;
}
/**
 * 组装开门帧：
 * - format 'ascii'：指令原文；若填了匹配码且指令含 {code} 占位符则替换，
 *   否则匹配码非空时按「匹配码+指令」拼接（常见透传门禁的约定，以设备手册为准）
 * - format 'hex'：指令为十六进制帧；匹配码若为纯数字则按 ASCII 字节拼在帧尾
 *   （占位符 {code} 在 hex 模式下替换为匹配码的十六进制编码）
 */
function buildFrame(command, format, matchCode) {
  const cmd = String(command || '');
  const code = String(matchCode || '');
  if (format === 'hex') {
    let hex = cmd;
    if (hex.includes('{code}')) {
      const codeHex = code.split('').map(c => c.charCodeAt(0).toString(16).padStart(2, '0')).join('');
      hex = hex.replace('{code}', codeHex);
    }
    return hexToBuffer(hex);
  }
  let text = cmd;
  if (text.includes('{code}')) text = text.replace('{code}', code);
  else if (code) text = code + text;
  return asciiToBuffer(text);
}
function bufferToHex(buf) {
  return Array.prototype.map.call(new Uint8Array(buf), b => b.toString(16).padStart(2, '0').toUpperCase()).join(' ');
}
function bufferToAscii(buf) {
  return String.fromCharCode.apply(null, new Uint8Array(buf));
}
/** UUID 归一化比较：兼容 16 位短 UUID 与 128 位全写、大小写差异 */
function normUUID(u) {
  let s = String(u || '').toUpperCase().replace(/-/g, '');
  if (s.length === 4) s = '0000' + s + '00001000800000805F9B34FB';
  return s;
}
function uuidEqual(a, b) { return normUUID(a) === normUUID(b); }

module.exports = { asciiToBuffer, hexToBuffer, buildFrame, bufferToHex, bufferToAscii, normUUID, uuidEqual };
