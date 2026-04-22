Component({
  properties: {
    word: {
      type: Object,
      value: null
    },
    selected: {
      type: Boolean,
      value: false
    },
    selectable: {
      type: Boolean,
      value: false
    },
    showActions: {
      type: Boolean,
      value: false
    },
    compact: {
      type: Boolean,
      value: false
    },
    dense: {
      type: Boolean,
      value: false
    },
    highlightLabel: {
      type: String,
      value: ""
    }
  },

  methods: {
    noop() {},

    onTapCard() {
      this.triggerEvent("tap", this.properties.word);
    },

    onEditTap() {
      this.triggerEvent("edit", this.properties.word);
    },

    onDeleteTap() {
      this.triggerEvent("delete", this.properties.word);
    }
  }
});
