'use strict';
/**
 * 门闸控制器适配器
 * mock: 模拟设备（默认），直接成功并打日志
 * http: 调用 HTTP 继电器 / 4G 控制器（config.httpDevices[gateId] = {url, secret}）
 * 扩展 MQTT: 在 openGate 里增加分支，用 mqtt 客户端 publish 到设备 topic 即可（需 npm i mqtt）
 */
const crypto = require('crypto');

async function httpOpen(dev, gateId) {
  const ts = Date.now().toString();
  const sign = crypto.createHmac('sha256', dev.secret || '').update(gateId + '.' + ts).digest('hex');
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), dev.timeoutMs || 3000);
  try {
    const res = await fetch(dev.url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Timestamp': ts, 'X-Sign': sign },
      body: JSON.stringify({ gateId, action: 'open', ts }),
      signal: ctrl.signal
    });
    if (!res.ok) throw new Error('device http ' + res.status);
    return { ok: true, detail: 'http device ack ' + res.status };
  } finally { clearTimeout(timer); }
}

async function openGate(config, gate) {
  const mode = config.deviceMode || 'mock';
  let lastErr = null;
  for (let attempt = 1; attempt <= 3; attempt++) { // 失败重试共3次
    try {
      if (mode === 'http' && config.httpDevices && config.httpDevices[gate.id]) {
        const r = await httpOpen(config.httpDevices[gate.id], gate.id);
        return { ...r, mode, attempts: attempt };
      }
      // mock 模拟继电器吸合
      console.log(`[mock-device] 继电器吸合 -> ${gate.id} (${gate.name}) attempt=${attempt}`);
      return { ok: true, mode: 'mock', attempts: attempt, detail: 'mock relay on 1s' };
    } catch (e) {
      lastErr = e;
      console.warn(`[device] open ${gate.id} attempt ${attempt} failed: ${e.message}`);
      await new Promise(r => setTimeout(r, 300 * attempt));
    }
  }
  return { ok: false, mode, attempts: 3, detail: String(lastErr && lastErr.message || lastErr) };
}
module.exports = { openGate };
