const { cloudEnvId, enableCloud } = require("./services/config");
const { echoknotStore } = require("./services/store");

App({
  globalData: {
    store: echoknotStore
  },

  onLaunch() {
    if (enableCloud && typeof wx.cloud !== "undefined") {
      wx.cloud.init({
        env: cloudEnvId,
        traceUser: true
      });
    }
    echoknotStore.init();
  },

  onShow() {
    echoknotStore.handleAppShow();
  },

  onHide() {
    echoknotStore.handleAppHide();
  }
});
