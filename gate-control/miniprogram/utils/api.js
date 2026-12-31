const app=getApp();
function req(path,method,data){return new Promise((resolve,reject)=>{
 wx.request({url:app.globalData.baseUrl+path,method:method||'GET',data:data||{},
  header:{'Content-Type':'application/json',Authorization:'Bearer '+(wx.getStorageSync('token')||'')},
  success:r=>{if(r.statusCode>=200&&r.statusCode<300)resolve(r.data);else{wx.showToast({title:(r.data&&r.data.error)||'请求失败',icon:'none'});reject(r.data)}},
  fail:e=>{wx.showToast({title:'网络错误，检查后端地址',icon:'none'});reject(e)}})})}
module.exports={req};
