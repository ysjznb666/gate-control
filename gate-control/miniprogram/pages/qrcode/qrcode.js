Page({data:{gates:[],sel:'',payload:'',left:0},
 async onShow(){const{req}=require('../../utils/api');const r=await req('/api/gates');
  this.setData({gates:r.list,sel:r.list[0]&&r.list[0].id});this.refresh();
  this.timer=setInterval(()=>{if(this.data.left<=1)this.refresh();else this.setData({left:this.data.left-1})},1000)},
 onHide(){clearInterval(this.timer)},onUnload(){clearInterval(this.timer)},
 pick(e){this.setData({sel:e.currentTarget.dataset.id});this.refresh()},
 async refresh(){if(!this.data.sel)return;const{req}=require('../../utils/api');
  const r=await req('/api/qrcode?gateId='+this.data.sel);this.setData({payload:r.payload,left:r.expireSeconds})}});
