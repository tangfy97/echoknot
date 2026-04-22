// @ts-nocheck
import core = require("@echoknot/core");
import { echoknotStore } from "../../services/store";
import {
  proficiencyOptions,
  sentenceLimitOptions,
  languageLabel,
  proficiencyLabel,
  relativeSyncLabel
} from "../../utils/view";

let unsubscribe: (() => void) | null = null;

Page({
  data: {
    languageOptions: core.LEARNING_LANGUAGE_OPTIONS,
    proficiencyOptions,
    sentenceLimitOptions,
    languageIndex: 0,
    proficiencyIndex: 0,
    sentenceLimitIndex: 1,
    syncLabel: "尚未同步",
    profileUserId: ""
  },

  onLoad() {
    unsubscribe = echoknotStore.subscribe((snapshot) => {
      this.setData({
        languageIndex: Math.max(
          0,
          core.LEARNING_LANGUAGE_OPTIONS.findIndex(
            (item: { value: string }) => item.value === snapshot.state.settings.targetLanguage
          )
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
        profileUserId: snapshot.profile?.userId || "",
        currentLanguageLabel: languageLabel(snapshot.state.settings.targetLanguage),
        currentProficiencyLabel: proficiencyLabel(snapshot.state.settings.proficiencyLevel),
        autoFillRemaining: core.getRemainingDailyAutoFills(snapshot.state),
        echoRemaining: core.getRemainingDailyEchos(snapshot.state)
      });
    });
  },

  onUnload() {
    if (unsubscribe) unsubscribe();
  },

  onChangeLanguage(event: any) {
    echoknotStore.updateSettings({
      targetLanguage: core.LEARNING_LANGUAGE_OPTIONS[Number(event.detail.value)]?.value || "English"
    });
  },

  onChangeProficiency(event: any) {
    echoknotStore.updateSettings({
      proficiencyLevel: proficiencyOptions[Number(event.detail.value)]?.value || "beginnerA2"
    });
  },

  onChangeSentenceLimit(event: any) {
    echoknotStore.updateSettings({
      echoSentenceLimit: sentenceLimitOptions[Number(event.detail.value)] || 5
    });
  },

  async onSyncNow() {
    await echoknotStore.syncNow(true);
  },

  async onExportJson() {
    try {
      const filePath = await echoknotStore.exportJson();
      wx.showToast({
        title: filePath ? "已导出" : "已复制到剪贴板",
        icon: "success"
      });
    } catch (_error) {
      wx.showToast({ title: "导出失败", icon: "none" });
    }
  },

  onResetAllData() {
    wx.showModal({
      title: "清空全部数据",
      content: "会删除本地和当前同步状态中的所有词结与回声，确认继续吗？",
      success: (res: any) => {
        if (res.confirm) {
          echoknotStore.resetAllData();
          wx.reLaunch({ url: "/pages/onboarding/index" });
        }
      }
    });
  }
});
