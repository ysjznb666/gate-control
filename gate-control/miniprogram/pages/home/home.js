Page({data:{gates:[],sel:'',community:null,opening:false},
 async onShow(){const{req}=require('../../utils/api');try{const r=await req('/api/gates');
  this.setData({gates:r.list,community:r.community,sel:r.list[0]&&r.list[0].id});
  if(!r.list.length)wx.redirectTo({url:'/pages/community/community'})}catch(e){wx.redirectTo({url:'/pages/login/login'})}},
 bluetooth(){wx.navigateTo({url:'/pages/bluetooth/bluetooth'})},
 pick(e){this.setData({sel:e.currentTarget.dataset.id})},
 async open(){if(this.data.opening||!this.data.sel)return;this.setData({opening:true});
  const{req}=require('../../utils/api');
  try{await req('/api/gates/'+this.data.sel+'/open','POST',{});wx.showToast({title:'开门成功',icon:'success'})}
  catch(e){} this.setData({opening:false})}});
