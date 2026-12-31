Page({data:{phone:'',code:'',count:0,agree:true},
 onPhone(e){this.setData({phone:e.detail.value})},onCode(e){this.setData({code:e.detail.value})},
 toggleAgree(){this.setData({agree:!this.data.agree})},
 async sendCode(){if(!this.data.agree)return wx.showToast({title:'请先同意用户协议与隐私政策',icon:'none'});
  const{req}=require('../../utils/api');const r=await req('/api/auth/send-code','POST',{phone:this.data.phone});
  wx.showToast({title:r.hint||'验证码已发送',icon:'none'});this.setData({count:60});
  const t=setInterval(()=>{if(this.data.count<=1)clearInterval(t);this.setData({count:this.data.count-1})},1000)},
 async login(){if(!this.data.agree)return wx.showToast({title:'请先同意协议',icon:'none'});
  const{req}=require('../../utils/api');const r=await req('/api/auth/login','POST',{phone:this.data.phone,code:this.data.code});
  wx.setStorageSync('token',r.token);wx.setStorageSync('user',r.user);
  wx.redirectTo({url:r.user.communityId?'/pages/home/home':'/pages/community/community'})},
 quickLogin(){wx.login({success:()=>wx.showToast({title:'快捷登录需配置AppID后启用',icon:'none'})})}});
