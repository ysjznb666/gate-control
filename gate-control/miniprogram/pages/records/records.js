const VIA={'app-remote':'远程开门','bluetooth':'蓝牙开门','qrcode':'动态码开门','visitor-code':'访客码开门','admin-manual':'物业手动开门'};
Page({data:{list:[]},async onShow(){const{req}=require('../../utils/api');const r=await req('/api/records');
 this.setData({list:r.list.map(x=>({...x,viaLabel:VIA[x.via]||x.via}))})}});
