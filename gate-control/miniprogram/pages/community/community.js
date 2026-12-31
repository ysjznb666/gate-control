Page({data:{list:[],sel:'',building:'',room:''},
 async onLoad(){const{req}=require('../../utils/api');const r=await req('/api/communities');this.setData({list:r.list,sel:r.list[0]&&r.list[0].id})},
 pick(e){this.setData({sel:e.currentTarget.dataset.id})},
 onB(e){this.setData({building:e.detail.value})},onR(e){this.setData({room:e.detail.value})},
 async join(){const{req}=require('../../utils/api');await req('/api/community/join','POST',{communityId:this.data.sel,building:this.data.building,room:this.data.room});
  wx.showToast({title:'注册成功'});wx.switchTab({url:'/pages/home/home'})}});
