import type { EchodkStore } from "./services/store";

declare global {
  interface IAppOption {
    globalData: {
      store: EchodkStore;
    };
  }

  const wx: any;
  const getApp: <T = IAppOption>() => T;
  const Page: any;
  const Component: any;
  const App: any;
}

export {};
