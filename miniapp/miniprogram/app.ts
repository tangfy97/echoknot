// @ts-nocheck
import { cloudEnvId, enableCloud } from "./services/config";
import { echoknotStore } from "./services/store";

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
