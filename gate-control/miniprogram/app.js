App({globalData:{baseUrl:'http://localhost:3000',token:''},onLaunch(){this.globalData.token=wx.getStorageSync('token')||''}})
