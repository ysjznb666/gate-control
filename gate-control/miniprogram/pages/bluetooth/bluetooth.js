const { PROFILES, getProfile, guessProfile } = require('../../config/ble-profiles');
const { buildFrame, bufferToHex, bufferToAscii, uuidEqual } = require('../../utils/ble');
const { req } = require('../../utils/api');

const STORE_KEY = 'bleBindings'; // { [gateId]: {deviceId,deviceName,profileId,matchCode,command,commandFormat,serviceUUID,writeUUID,notifyUUID} }

Page({
  data: {
    gates: [], gateId: '', gateName: '',
    profiles: PROFILES, profileIndex: 0,
    scanning: false, devices: [],
    connectedId: '', connectedName: '', status: '未连接',
    matchCode: '', command: '', commandFormat: 'ascii',
    customService: '', customWrite: '', customNotify: '',
    sending: false, lastReply: '', autoOpen: true
  },

  onLoad() { this.loadGates(); this.loadLocal(); },
  onUnload() { this.stopScan(); this.disconnect(); },

  async loadGates() {
    try {
      const r = await req('/api/gates');
      this.setData({ gates: r.list, gateId: r.list[0] && r.list[0].id, gateName: r.list[0] && r.list[0].name });
      this.applyBinding();
    } catch (e) { /* 未登录时 api 已提示 */ }
    // 同步后端已保存的蓝牙绑定（换手机恢复）
    try {
      const r = await req('/api/bluetooth/bindings');
      const local = wx.getStorageSync(STORE_KEY) || {};
      (r.list || []).forEach(b => { if (!local[b.gateId]) local[b.gateId] = b; });
      wx.setStorageSync(STORE_KEY, local);
      this.applyBinding();
    } catch (e) {}
  },
  loadLocal() { this.applyBinding(); },

  applyBinding() {
    const local = wx.getStorageSync(STORE_KEY) || {};
    const b = local[this.data.gateId];
    if (!b) return;
    const idx = Math.max(0, PROFILES.findIndex(p => p.id === b.profileId));
    this.setData({
      profileIndex: idx, matchCode: b.matchCode || '', command: b.command || '',
      commandFormat: b.commandFormat || 'ascii',
      customService: b.serviceUUID || '', customWrite: b.writeUUID || '', customNotify: b.notifyUUID || '',
      connectedName: b.deviceName || ''
    });
  },

  pickGate(e) {
    const g = this.data.gates.find(x => x.id === e.currentTarget.dataset.id);
    this.setData({ gateId: g.id, gateName: g.name });
    this.applyBinding();
  },
  pickProfile(e) {
    const idx = Number(e.detail.value);
    const p = PROFILES[idx];
    this.setData({ profileIndex: idx, commandFormat: p.commandFormat, command: this.data.command || p.commandExample });
  },
  onInput(e) { this.setData({ [e.currentTarget.dataset.k]: e.detail.value }); },
  setFormat(e) { this.setData({ commandFormat: e.currentTarget.dataset.f }); },

  // ---------- 扫描 ----------
  async scan() {
    if (this.data.scanning) return this.stopScan();
    try {
      await wx.openBluetoothAdapter();
    } catch (e) {
      return wx.showModal({ title: '蓝牙未开启', content: '请打开手机蓝牙，并允许小程序使用蓝牙（iOS 需在设置中授权）。', showCancel: false });
    }
    this.setData({ scanning: true, devices: [], status: '扫描中…' });
    wx.onBluetoothDeviceFound(res => {
      const map = {};
      this.data.devices.forEach(d => { map[d.deviceId] = d; });
      res.devices.forEach(d => {
        const name = d.name || d.localName || '';
        if (!name && d.RSSI < -90) return;
        const guess = guessProfile(name, d.advertisServiceUUIDs);
        map[d.deviceId] = { deviceId: d.deviceId, name: name || '(无名称)', RSSI: d.RSSI, guess: guess ? guess.name : '' };
      });
      const list = Object.values(map).sort((a, b) => b.RSSI - a.RSSI);
      this.setData({ devices: list });
      this.tryAutoMatch(list);
    });
    try { await wx.startBluetoothDevicesDiscovery({ allowDuplicatesKey: true }); }
    catch (e) { this.setData({ scanning: false, status: '扫描失败' }); wx.showToast({ title: '扫描失败，请重试', icon: 'none' }); }
    setTimeout(() => { if (this.data.scanning) this.stopScan(); }, 15000);
  },
  toggleAuto(e) { this.setData({ autoOpen: e.detail.value }); },
  // 自动匹配：扫描到本门闸已保存的蓝牙设备（按 deviceId/名称绑定）且信号足够强时，
  // 自动套用保存的模块协议与匹配码，连接后自动发送开门指令。
  tryAutoMatch(list) {
    if (!this.data.autoOpen || this.data.connectedId || this._autoBusy) return;
    const local = wx.getStorageSync(STORE_KEY) || {};
    const b = local[this.data.gateId];
    if (!b || !b.command) return;
    const hit = list.find(d => d.RSSI > -75 &&
      ((b.deviceId && d.deviceId === b.deviceId) || (b.deviceName && d.name === b.deviceName)));
    if (!hit) return;
    this._autoBusy = true;
    this.setData({ status: '已自动匹配门闸设备：' + hit.name + '，连接开门中…' });
    this.applyBinding();
    this.connect({ currentTarget: { dataset: { id: hit.deviceId, name: hit.name } } })
      .then(() => new Promise(r => setTimeout(r, 600)))
      .then(() => this.openByBle())
      .finally(() => { this._autoBusy = false; });
  },
  stopScan() {
    wx.stopBluetoothDevicesDiscovery({ fail() {} });
    if (this.data.scanning) this.setData({ scanning: false, status: this.data.connectedId ? '已连接' : '扫描结束' });
  },

  // ---------- 连接 ----------
  async connect(e) {
    const { id, name } = e.currentTarget.dataset;
    this.stopScan();
    const guess = guessProfile(name, d.advertisServiceUUIDs);
    if (guess) this.setData({ profileIndex: PROFILES.findIndex(p => p.id === guess.id), commandFormat: guess.commandFormat });
    return this.doConnect(id, name, 2);
  },
  async doConnect(deviceId, name, retries) {
    this.setData({ status: '连接中…' });
    try {
      await wx.createBLEConnection({ deviceId, timeout: 8000 });
      this.setData({ connectedId: deviceId, connectedName: name, status: '已连接：' + name });
      wx.showToast({ title: '连接成功', icon: 'success' });
      this.listenNotify(deviceId);
      this.saveBinding(deviceId, name);
    } catch (err) {
      if (retries > 0) { this.setData({ status: '连接失败，重试中…' }); return this.doConnect(deviceId, name, retries - 1); }
      this.setData({ status: '连接失败' });
      wx.showModal({ title: '连接失败', content: '请靠近门闸、确认设备通电且未被其他手机占用；若设备开启了配对，连接时请在系统弹窗输入设备匹配码。', showCancel: false });
    }
  },
  disconnect() {
    if (this.data.connectedId) wx.closeBLEConnection({ deviceId: this.data.connectedId, fail() {} });
    this.setData({ connectedId: '', status: '未连接' });
  },

  currentUUIDs() {
    const p = PROFILES[this.data.profileIndex];
    if (p.id === 'custom') return { serviceUUID: this.data.customService, writeUUID: this.data.customWrite, notifyUUID: this.data.customNotify };
    return { serviceUUID: p.serviceUUID, writeUUID: p.writeUUID, notifyUUID: p.notifyUUID };
  },

  async listenNotify(deviceId) {
    const { serviceUUID, notifyUUID } = this.currentUUIDs();
    if (!serviceUUID || !notifyUUID) return;
    try {
      const s = await wx.getBLEDeviceServices({ deviceId });
      const svc = s.services.find(x => uuidEqual(x.uuid, serviceUUID)) || s.services[0];
      if (!svc) return;
      const c = await wx.getBLEDeviceCharacteristics({ deviceId, serviceId: svc.uuid });
      const ch = c.characteristics.find(x => uuidEqual(x.uuid, notifyUUID) && (x.properties.notify || x.properties.indicate));
      if (!ch) return;
      this._svcId = svc.uuid; this._notifyId = ch.uuid;
      wx.onBLECharacteristicValueChange(res => {
        this.setData({ lastReply: bufferToAscii(res.value) + '  [' + bufferToHex(res.value) + ']' });
      });
      await wx.notifyBLECharacteristicValueChange({ deviceId, serviceId: svc.uuid, characteristicId: ch.uuid, state: true });
    } catch (e) { /* 无通知特征不影响开门 */ }
  },

  // ---------- 开门 ----------
  async openByBle() {
    if (this.data.sending) return;
    if (!this.data.connectedId) return wx.showToast({ title: '请先扫描并连接门闸蓝牙', icon: 'none' });
    if (!this.data.command) return wx.showToast({ title: '请填写开门指令（设备手册）', icon: 'none' });
    const frame = buildFrame(this.data.command, this.data.commandFormat, this.data.matchCode);
    if (!frame) return wx.showToast({ title: '指令格式不正确（十六进制需偶数位）', icon: 'none' });
    this.setData({ sending: true, status: '发送开门指令…' });
    let ok = false, detail = '';
    try {
      const deviceId = this.data.connectedId;
      const { serviceUUID, writeUUID } = this.currentUUIDs();
      const s = await wx.getBLEDeviceServices({ deviceId });
      const svc = s.services.find(x => uuidEqual(x.uuid, serviceUUID));
      if (!svc) throw new Error('未找到服务 ' + serviceUUID + '，请核对模块类型/UUID');
      const c = await wx.getBLEDeviceCharacteristics({ deviceId, serviceId: svc.uuid });
      const ch = c.characteristics.find(x => uuidEqual(x.uuid, writeUUID) && (x.properties.write || x.properties.writeNoResponse));
      if (!ch) throw new Error('未找到可写特征 ' + writeUUID);
      // 分包发送（BLE 单包默认 20 字节）
      const bytes = new Uint8Array(frame);
      for (let i = 0; i < bytes.length; i += 20) {
        const chunk = bytes.slice(i, i + 20).buffer;
        await wx.writeBLECharacteristicValue({ deviceId, serviceId: svc.uuid, characteristicId: ch.uuid, value: chunk });
      }
      ok = true; detail = '蓝牙指令已发送';
      this.setData({ status: '开门指令已发送' });
      wx.showToast({ title: '开门指令已发送', icon: 'success' });
      this.saveBinding(deviceId, this.data.connectedName);
    } catch (err) {
      detail = String(err.message || err.errMsg || err);
      this.setData({ status: '发送失败：' + detail });
      wx.showModal({ title: '蓝牙开门失败', content: detail + '\n可断开重连，或核对模块类型与 UUID 是否与设备手册一致。', showCancel: false });
    }
    this.setData({ sending: false });
    // 上报后端记入开门记录（来源=蓝牙）
    try { await req('/api/bluetooth/open-report', 'POST', { gateId: this.data.gateId, success: ok, detail, deviceName: this.data.connectedName }); } catch (e) {}
  },

  // ---------- 绑定保存（本地 + 后端同步） ----------
  saveBinding(deviceId, deviceName) {
    if (!this.data.gateId) return;
    const p = PROFILES[this.data.profileIndex];
    const uuids = this.currentUUIDs();
    const binding = {
      gateId: this.data.gateId, deviceId: deviceId || '', deviceName: deviceName || this.data.connectedName || '',
      profileId: p.id, matchCode: this.data.matchCode, command: this.data.command,
      commandFormat: this.data.commandFormat,
      serviceUUID: uuids.serviceUUID, writeUUID: uuids.writeUUID, notifyUUID: uuids.notifyUUID
    };
    const local = wx.getStorageSync(STORE_KEY) || {};
    local[this.data.gateId] = binding;
    wx.setStorageSync(STORE_KEY, local);
    req('/api/bluetooth/bind', 'POST', binding).catch(() => {});
  },
  saveOnly() { this.saveBinding(this.data.connectedId, this.data.connectedName); wx.showToast({ title: '已保存到本机并同步', icon: 'success' }); }
});
