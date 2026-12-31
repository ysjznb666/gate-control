Page({data:{gates:[],sel:'',name:'',hours:4,result:null},
 async onLoad(){const{req}=require('../../utils/api');const r=await req('/api/gates');this.setData({gates:r.list,sel:r.list[0]&&r.list[0].id})},
 pick(e){this.setData({sel:e.currentTarget.dataset.id})},
 onName(e){this.setData({name:e.detail.value})},onHours(e){this.setData({hours:e.detail.value})},
 async create(){const{req}=require('../../utils/api');
  const r=await req('/api/visitor','POST',{gateId:this.data.sel,name:this.data.name,hours:Number(this.data.hours)});
  this.setData({result:r})},
 copy(){wx.setClipboardData({data:'访客开门码：'+this.data.result.visitor.code+'，有效期至 '+this.data.result.expireAt})}});
