const core = require("../../lib/core");
const { echoknotStore } = require("../../services/store");
const { proficiencyOptions } = require("../../utils/view");

let unsubscribe = null;

Page({
  data: {
    languageOptions: core.LEARNING_LANGUAGE_OPTIONS,
    proficiencyOptions,
    languageIndex: 0,
    proficiencyIndex: 0,
    initialized: false
  },

  onLoad() {
    unsubscribe = echoknotStore.subscribe((snapshot) => {
      const languageIndex = Math.max(
        0,
        core.LEARNING_LANGUAGE_OPTIONS.findIndex((item) => item.value === snapshot.state.settings.targetLanguage)
      );
      const proficiencyIndex = Math.max(
        0,
        proficiencyOptions.findIndex((item) => item.value === snapshot.state.settings.proficiencyLevel)
      );

      this.setData({
        initialized: snapshot.initialized,
        languageIndex,
        proficiencyIndex
      });

      if (snapshot.initialized && snapshot.state.settings.onboardingSeen) {
        wx.reLaunch({ url: "/pages/dashboard/index" });
      }
    });
  },

  onUnload() {
    if (unsubscribe) unsubscribe();
  },

  onChangeLanguage(event) {
    this.setData({ languageIndex: Number(event.detail.value) });
  },

  onChangeProficiency(event) {
    this.setData({ proficiencyIndex: Number(event.detail.value) });
  },

  onFinish() {
    const language = core.LEARNING_LANGUAGE_OPTIONS[this.data.languageIndex]
      ? core.LEARNING_LANGUAGE_OPTIONS[this.data.languageIndex].value
      : "English";
    const proficiency = proficiencyOptions[this.data.proficiencyIndex]
      ? proficiencyOptions[this.data.proficiencyIndex].value
      : "beginnerA2";
    echoknotStore.updateSettings({
      targetLanguage: language,
      proficiencyLevel: proficiency
    });
    echoknotStore.markOnboardingSeen();
    wx.reLaunch({ url: "/pages/dashboard/index" });
  }
});
