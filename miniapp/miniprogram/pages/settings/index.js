const core = require("../../lib/core");
const { echoknotStore } = require("../../services/store");
const {
  proficiencyOptions,
  sentenceLimitOptions,
  relativeSyncLabel
} = require("../../utils/view");

let unsubscribe = null;

Page({
  data: {
    languageOptions: core.LEARNING_LANGUAGE_OPTIONS,
    proficiencyOptions,
    sentenceLimitOptions,
    languageIndex: 0,
    proficiencyIndex: 0,
    sentenceLimitIndex: 1,
    syncLabel: "尚未同步",
    profileUserId: "",
    currentLanguageLabel: "",
    currentProficiencyLabel: "",
    autoFillRemaining: 0,
    echoRemaining: 0
  },

  onLoad() {
    unsubscribe = echoknotStore.subscribe((snapshot) => {
      this.setData({
        languageIndex: Math.max(
          0,
          core.LEARNING_LANGUAGE_OPTIONS.findIndex((item) => item.value === snapshot.state.settings.targetLanguage)
        ),
        proficiencyIndex: Math.max(
          0,
          proficiencyOptions.findIndex((item) => item.value === snapshot.state.settings.proficiencyLevel)
        ),
        sentenceLimitIndex: Math.max(
          0,
          sentenceLimitOptions.findIndex((item) => item === snapshot.state.settings.echoSentenceLimit)
        ),
        syncLabel: relativeSyncLabel(snapshot),
        profileUserId: snapshot.profile && snapshot.profile.userId ? snapshot.profile.userId : "",
        autoFillRemaining: core.getRemainingDailyAutoFills(snapshot.state),
        echoRemaining: core.getRemainingDailyEchos(snapshot.state)
      });
    });
  },

  onUnload() {
    if (unsubscribe) unsubscribe();
  },

  onChangeLanguage(event) {
    echoknotStore.updateSettings({
      targetLanguage: core.LEARNING_LANGUAGE_OPTIONS[Number(event.detail.value)]
        ? core.LEARNING_LANGUAGE_OPTIONS[Number(event.detail.value)].value
        : "English"
    });
  },

  onChangeProficiency(event) {
    echoknotStore.updateSettings({
      proficiencyLevel: proficiencyOptions[Number(event.detail.value)]
        ? proficiencyOptions[Number(event.detail.value)].value
        : "beginnerA2"
    });
  },

  onChangeSentenceLimit(event) {
    echoknotStore.updateSettings({
      echoSentenceLimit: sentenceLimitOptions[Number(event.detail.value)] || 5
    });
  },

  onSyncNow() {
    echoknotStore.syncNow(true);
  },

  onExportJson() {
    echoknotStore.exportJson().then((filePath) => {
      wx.showToast({
        title: filePath ? "已导出" : "已复制到剪贴板",
        icon: "success"
      });
    }).catch(() => {
      wx.showToast({ title: "导出失败", icon: "none" });
    });
  },

  onResetAllData() {
    wx.showModal({
      title: "清空全部数据",
      content: "会删除本地和当前同步状态中的所有词结与回声，确认继续吗？",
      success: (res) => {
        if (res.confirm) {
          echoknotStore.resetAllData();
          wx.reLaunch({ url: "/pages/onboarding/index" });
        }
      }
    });
  }
});
