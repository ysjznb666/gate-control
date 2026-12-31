'use strict';
/** 智行门闸 后端服务（零依赖，Node 内置模块） node server.js */
const http = require('http');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { openGate } = require('./adapter');

const config = JSON.parse(fs.readFileSync(path.join(__dirname, 'config.json'), 'utf8'));
const DB_FILE = path.join(__dirname, 'data.json');

function seed() {
  return {
    communities: [{ id: 'c1', name: '中柳林小区西院', address: '示例地址（可在管理后台修改）' }],
    gates: [
      { id: 'gate-main', communityId: 'c1', name: '小区大门', type: 'vehicle', online: true },
      { id: 'gate-west', communityId: 'c1', name: '西门', type: 'pedestrian', online: true },
      { id: 'gate-unit1', communityId: 'c1', name: '1号楼单元门', type: 'unit', online: true }
    ],
    users: [], records: [], visitors: [], usedNonces: [], bleBindings: []
  };
}
let db;
try { db = JSON.parse(fs.readFileSync(DB_FILE, 'utf8')); } catch { db = seed(); save(); }
if (!db.bleBindings) { db.bleBindings = []; save(); } // 旧数据迁移
function save() { fs.writeFileSync(DB_FILE, JSON.stringify(db, null, 2)); }
function log(action, detail) { console.log(new Date().toISOString(), action, detail || ''); }

// ---------- 工具 ----------
const b64 = s => Buffer.from(s).toString('base64url');
const unb64 = s => Buffer.from(s, 'base64url').toString();
function sign(payload, secret) { return crypto.createHmac('sha256', secret).update(payload).digest('base64url'); }
function makeToken(user) {
  const p = b64(JSON.stringify({ uid: user.id, phone: user.phone, exp: Date.now() + 7 * 864e5 }));
  return p + '.' + sign(p, config.jwtSecret);
}
function authUser(req) {
  const t = (req.headers.authorization || '').replace('Bearer ', '');
  const [p, s] = t.split('.');
  if (!p || sign(p, config.jwtSecret) !== s) return null;
  try { const d = JSON.parse(unb64(p)); if (d.exp < Date.now()) return null; return db.users.find(u => u.id === d.uid) || null; }
  catch { return null; }
}
// 简单限流：每 IP 每分钟 120 次，登录发码每手机号每分钟 1 次
const hits = new Map(), codeHits = new Map();
function rateLimited(map, key, limit, windowMs) {
  const now = Date.now(); const arr = (map.get(key) || []).filter(t => now - t < windowMs);
  arr.push(now); map.set(key, arr); return arr.length > limit;
}
function send(res, code, obj) { res.writeHead(code, { 'Content-Type': 'application/json; charset=utf-8' }); res.end(JSON.stringify(obj)); }
function body(req) { return new Promise(r => { let d = ''; req.on('data', c => d += c); req.on('end', () => { try { r(JSON.parse(d || '{}')); } catch { r({}); } }); }); }
function addRecord(r) { db.records.unshift({ id: crypto.randomUUID(), time: new Date().toISOString(), ...r }); db.records = db.records.slice(0, 1000); save(); }

// 蓝牙匹配码加密存储：AES-256-GCM，密钥由 config.bleSecret 派生；库里只存密文
const bleKey = crypto.createHash('sha256').update(String(config.bleSecret || 'CHANGE_ME_BLE_SECRET')).digest();
function encryptSecret(plain) {
  if (!plain) return '';
  const iv = crypto.randomBytes(12);
  const c = crypto.createCipheriv('aes-256-gcm', bleKey, iv);
  const enc = Buffer.concat([c.update(String(plain), 'utf8'), c.final()]);
  return [iv.toString('base64url'), c.getAuthTag().toString('base64url'), enc.toString('base64url')].join('.');
}
function decryptSecret(stored) {
  if (!stored) return '';
  try {
    const [iv, tag, enc] = stored.split('.').map(s => Buffer.from(s, 'base64url'));
    const d = crypto.createDecipheriv('aes-256-gcm', bleKey, iv);
    d.setAuthTag(tag);
    return Buffer.concat([d.update(enc), d.final()]).toString('utf8');
  } catch { return ''; }
}

async function doOpen(gate, operator, via) {
  const result = await openGate(config, gate);
  addRecord({ gateId: gate.id, gateName: gate.name, operator, via, success: result.ok, detail: result.detail, attempts: result.attempts });
  log('OPEN', `${gate.name} by=${operator} via=${via} ok=${result.ok}`);
  return result;
}

// ---------- 路由 ----------
const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://x');
  const p = url.pathname;
  if (rateLimited(hits, req.socket.remoteAddress, 120, 60000)) return send(res, 429, { error: '请求过于频繁' });
  try {
    // 管理后台页面
    if (p === '/' || p === '/admin') {
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
      return res.end(fs.readFileSync(path.join(__dirname, 'public', 'admin.html'), 'utf8'));
    }
    if (p === '/api/health') return send(res, 200, { ok: true, deviceMode: config.deviceMode });

    // 登录发码（演示模式固定码并打印日志；上线接短信服务商）
    if (p === '/api/auth/send-code' && req.method === 'POST') {
      const { phone } = await body(req);
      if (!/^1\d{10}$/.test(phone || '')) return send(res, 400, { error: '手机号格式不正确' });
      if (rateLimited(codeHits, phone, 1, 60000)) return send(res, 429, { error: '验证码发送太频繁，请1分钟后再试' });
      log('SMS', `演示模式验证码 ${config.demoCode} -> ${phone}（上线替换真实短信）`);
      return send(res, 200, { ok: true, demo: config.demoMode, hint: config.demoMode ? '演示验证码: ' + config.demoCode : undefined });
    }
    if (p === '/api/auth/login' && req.method === 'POST') {
      const { phone, code } = await body(req);
      if (!config.demoMode || code !== config.demoCode) return send(res, 401, { error: '验证码不正确' });
      let user = db.users.find(u => u.phone === phone);
      if (!user) { user = { id: crypto.randomUUID(), phone, communityId: null, house: null, gateIds: [], createdAt: new Date().toISOString() }; db.users.push(user); save(); }
      return send(res, 200, { token: makeToken(user), user });
    }
    // 微信快捷登录占位：小程序 wx.login 拿 code -> 服务端换 openid（需真实 AppID/AppSecret）
    if (p === '/api/auth/wechat' && req.method === 'POST') {
      return send(res, 501, { error: '未配置微信 AppID/AppSecret，上线前在 config.json 填写后实现 code2session' });
    }

    if (p === '/api/communities') return send(res, 200, { list: db.communities });

    // 管理后台 API（x-admin-key）
    if (p.startsWith('/api/admin/')) {
      if (req.headers['x-admin-key'] !== config.adminKey) return send(res, 401, { error: 'admin key 不正确' });
      if (p === '/api/admin/overview') return send(res, 200, { communities: db.communities, gates: db.gates, users: db.users, records: db.records.slice(0, 100), bleBindingCount: db.bleBindings.length });
      if (p === '/api/admin/gates' && req.method === 'POST') {
        const g = await body(req);
        const gate = { id: g.id || 'gate-' + Date.now(), communityId: g.communityId || 'c1', name: g.name || '新门闸', type: g.type || 'pedestrian', online: true };
        db.gates.push(gate); save(); return send(res, 200, { gate });
      }
      if (p === '/api/admin/grant' && req.method === 'POST') {
        const { phone, gateIds, house } = await body(req);
        let user = db.users.find(u => u.phone === phone);
        if (!user) { user = { id: crypto.randomUUID(), phone, communityId: 'c1', house: house || null, gateIds: [] }; db.users.push(user); }
        user.gateIds = gateIds || []; if (house) user.house = house; save();
        return send(res, 200, { user });
      }
      const m = p.match(/^\/api\/admin\/gates\/([\w-]+)\/open$/);
      if (m && req.method === 'POST') {
        const gate = db.gates.find(g => g.id === m[1]);
        if (!gate) return send(res, 404, { error: '门闸不存在' });
        return send(res, 200, await doOpen(gate, 'admin', 'admin-manual'));
      }
      return send(res, 404, { error: 'not found' });
    }

    // 动态二维码校验（门禁扫码端调用，防重放：nonce 一次性 + 短过期 + HMAC）
    if (p === '/api/qrcode/verify' && req.method === 'POST') {
      const { payload } = await body(req);
      const [data, s] = String(payload || '').split('.');
      if (!data || sign(data, config.qrSecret) !== s) return send(res, 401, { error: '二维码签名无效' });
      let d; try { d = JSON.parse(unb64(data)); } catch { return send(res, 400, { error: '二维码格式错误' }); }
      if (d.exp < Date.now()) return send(res, 401, { error: '二维码已过期' });
      if (db.usedNonces.includes(d.nonce)) return send(res, 401, { error: '二维码已使用（防重放）' });
      db.usedNonces.push(d.nonce); db.usedNonces = db.usedNonces.slice(-500); save();
      const gate = db.gates.find(g => g.id === d.gateId);
      if (!gate) return send(res, 404, { error: '门闸不存在' });
      return send(res, 200, await doOpen(gate, d.phone, 'qrcode'));
    }
    // 访客码校验（访客在门禁键盘/扫码输入）
    if (p === '/api/visitor/verify' && req.method === 'POST') {
      const { code } = await body(req);
      const v = db.visitors.find(x => x.code === code);
      if (!v) return send(res, 401, { error: '访客码无效' });
      if (v.exp < Date.now()) return send(res, 401, { error: '访客码已过期' });
      if (v.used >= v.maxUse) return send(res, 401, { error: '访客码次数已用完' });
      v.used++; save();
      const gate = db.gates.find(g => g.id === v.gateId);
      return send(res, 200, await doOpen(gate, 'visitor:' + (v.name || ''), 'visitor-code'));
    }

    // 以下需登录
    const user = authUser(req);
    if (!user) return send(res, 401, { error: '未登录或登录过期' });

    if (p === '/api/community/join' && req.method === 'POST') {
      const { communityId, building, room } = await body(req);
      const c = db.communities.find(x => x.id === communityId);
      if (!c) return send(res, 404, { error: '小区不存在' });
      user.communityId = communityId; user.house = { building: building || '', room: room || '' };
      // 演示：注册即授予该小区全部闸口权限；上线应由物业审核后在后台授权
      user.gateIds = db.gates.filter(g => g.communityId === communityId).map(g => g.id);
      save(); return send(res, 200, { user, community: c });
    }
    if (p === '/api/gates') {
      const list = db.gates.filter(g => user.gateIds.includes(g.id));
      return send(res, 200, { list, community: db.communities.find(c => c.id === user.communityId) || null });
    }
    const om = p.match(/^\/api\/gates\/([\w-]+)\/open$/);
    if (om && req.method === 'POST') {
      const gate = db.gates.find(g => g.id === om[1]);
      if (!gate) return send(res, 404, { error: '门闸不存在' });
      if (!user.gateIds.includes(gate.id)) return send(res, 403, { error: '无此门闸权限，请联系物业授权' });
      const r = await doOpen(gate, user.phone, 'app-remote');
      return send(res, r.ok ? 200 : 502, r);
    }
    if (p === '/api/qrcode') {
      const gateId = url.searchParams.get('gateId');
      if (!user.gateIds.includes(gateId)) return send(res, 403, { error: '无此门闸权限' });
      const data = b64(JSON.stringify({ gateId, phone: user.phone, nonce: crypto.randomUUID(), exp: Date.now() + config.qrExpireSeconds * 1000 }));
      return send(res, 200, { payload: data + '.' + sign(data, config.qrSecret), expireSeconds: config.qrExpireSeconds });
    }
    if (p === '/api/visitor' && req.method === 'POST') {
      const { gateId, name, hours } = await body(req);
      if (!user.gateIds.includes(gateId)) return send(res, 403, { error: '无此门闸权限' });
      const v = { code: String(crypto.randomInt(100000, 1000000)), gateId, name: name || '访客', owner: user.phone, exp: Date.now() + (hours || 4) * 3600e3, used: 0, maxUse: 3 };
      db.visitors.push(v); save();
      return send(res, 200, { visitor: v, expireAt: new Date(v.exp).toISOString() });
    }
    // 蓝牙设备绑定：用户-门闸-蓝牙设备（名称/协议/UUID），匹配码 AES-256-GCM 加密落库
    if (p === '/api/bluetooth/bind' && req.method === 'POST') {
      const b = await body(req);
      const gate = db.gates.find(g => g.id === b.gateId);
      if (!gate) return send(res, 404, { error: '门闸不存在' });
      if (!user.gateIds.includes(gate.id)) return send(res, 403, { error: '无此门闸权限' });
      const binding = {
        userId: user.id, phone: user.phone, gateId: gate.id,
        deviceId: String(b.deviceId || ''), deviceName: String(b.deviceName || ''),
        profileId: String(b.profileId || 'custom'),
        matchCodeEnc: encryptSecret(b.matchCode || ''),
        command: String(b.command || ''), commandFormat: b.commandFormat === 'hex' ? 'hex' : 'ascii',
        serviceUUID: String(b.serviceUUID || ''), writeUUID: String(b.writeUUID || ''), notifyUUID: String(b.notifyUUID || ''),
        updatedAt: new Date().toISOString()
      };
      const i = db.bleBindings.findIndex(x => x.userId === user.id && x.gateId === gate.id);
      if (i >= 0) db.bleBindings[i] = binding; else db.bleBindings.push(binding);
      save();
      return send(res, 200, { ok: true, binding: { ...binding, matchCodeEnc: undefined, hasMatchCode: !!binding.matchCodeEnc } });
    }
    if (p === '/api/bluetooth/bindings' && req.method === 'GET') {
      // 仅返回本人绑定；匹配码解密后经 HTTPS 返回本人（换手机恢复用），后台/他人不可见
      const list = db.bleBindings.filter(x => x.userId === user.id).map(x => ({
        gateId: x.gateId, deviceId: x.deviceId, deviceName: x.deviceName, profileId: x.profileId,
        matchCode: decryptSecret(x.matchCodeEnc), command: x.command, commandFormat: x.commandFormat,
        serviceUUID: x.serviceUUID, writeUUID: x.writeUUID, notifyUUID: x.notifyUUID, updatedAt: x.updatedAt
      }));
      return send(res, 200, { list });
    }
    const bm = p.match(/^\/api\/bluetooth\/bindings\/([\w-]+)$/);
    if (bm && req.method === 'DELETE') {
      db.bleBindings = db.bleBindings.filter(x => !(x.userId === user.id && x.gateId === bm[1]));
      save(); return send(res, 200, { ok: true });
    }
    // 蓝牙开门结果上报（指令由手机直连设备发送，服务端只校验权限并记记录，来源=bluetooth）
    if (p === '/api/bluetooth/open-report' && req.method === 'POST') {
      const { gateId, success, detail, deviceName } = await body(req);
      const gate = db.gates.find(g => g.id === gateId);
      if (!gate) return send(res, 404, { error: '门闸不存在' });
      if (!user.gateIds.includes(gate.id)) return send(res, 403, { error: '无此门闸权限' });
      addRecord({ gateId: gate.id, gateName: gate.name, operator: user.phone, via: 'bluetooth', success: !!success, detail: String(detail || '') + (deviceName ? `（${deviceName}）` : '') });
      log('OPEN-BLE', `${gate.name} by=${user.phone} ok=${!!success}`);
      return send(res, 200, { ok: true });
    }
    if (p === '/api/records') {
      return send(res, 200, { list: db.records.filter(r => r.operator === user.phone).slice(0, 50) });
    }
    if (p === '/api/me') return send(res, 200, { user });
    return send(res, 404, { error: 'not found' });
  } catch (e) { console.error(e); return send(res, 500, { error: String(e.message || e) }); }
});
server.listen(config.port, () => log('START', `http://localhost:${config.port} 管理后台 /admin 设备模式=${config.deviceMode} 演示模式=${config.demoMode}`));
