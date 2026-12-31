Page({data:{user:null},
 async onShow(){const{req}=require('../../utils/api');try{const r=await req('/api/me');this.setData({user:r.user})}catch(e){}},
 visitor(){wx.navigateTo({url:'/pages/visitor/visitor'})},
 community(){wx.navigateTo({url:'/pages/community/community'})},
 family(){wx.showToast({title:'家人管理：上线后由户主邀请家人手机号授权',icon:'none'})},
 logout(){wx.removeStorageSync('token');wx.redirectTo({url:'/pages/login/login'})}});
