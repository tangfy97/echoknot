const navItems = [
  { key: "dashboard", label: "首页", path: "/pages/dashboard/index", icon: "⌂" },
  { key: "dictionary", label: "词库", path: "/pages/dictionary/index", icon: "⌕" },
  { key: "add", label: "添加", path: "/pages/add-word/index", icon: "+" },
  { key: "echo", label: "回声", path: "/pages/echo/index", icon: "≈" },
  { key: "settings", label: "设置", path: "/pages/settings/index", icon: "⚙" }
];

Component({
  properties: {
    active: {
      type: String,
      value: "dashboard"
    }
  },

  data: {
    navItems
  },

  methods: {
    onTapItem(event) {
      const { path, key } = event.currentTarget.dataset;
      if (!path || key === this.data.active) return;
      wx.redirectTo({ url: path });
    }
  }
});
