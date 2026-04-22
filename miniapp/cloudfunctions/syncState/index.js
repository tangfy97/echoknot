"use strict";

const cloud = require("wx-server-sdk");

cloud.init({ env: cloud.DYNAMIC_CURRENT_ENV });
const db = cloud.database();

const DEFAULT_SETTINGS = {
  targetLanguage: "English",
  onboardingSeen: false,
  showRecentPreview: true,
  recentKnotsVisibleCount: 3,
  allKnotsCollapsedCount: 10,
  proficiencyLevel: "beginnerA2",
  echoSentenceLimit: 5,
  dailyAutoFillCount: 0,
  dailyEchoCount: 0,
  dailyAICallDate: "",
  streakCount: 0,
  lastKnotDateString: "",
  lastMutationAtMs: 0,
  lastCloudSyncAtMs: 0
};

function nowMs() {
  return Date.now();
}

function normalizeState(state) {
  const input = state && typeof state === "object" ? state : {};
  return {
    vocab: Array.isArray(input.vocab) ? input.vocab : [],
    settings: {
      ...DEFAULT_SETTINGS,
      ...(input.settings || {})
    },
    recentEchos: Array.isArray(input.recentEchos) ? input.recentEchos : [],
    favoriteEchos: Array.isArray(input.favoriteEchos) ? input.favoriteEchos : []
  };
}

function hasMeaningfulState(state) {
  const next = normalizeState(state);
  return (
    next.vocab.length > 0 ||
    next.recentEchos.length > 0 ||
    next.favoriteEchos.length > 0 ||
    next.settings.onboardingSeen ||
    next.settings.targetLanguage !== DEFAULT_SETTINGS.targetLanguage ||
    next.settings.streakCount > 0 ||
    next.settings.dailyAutoFillCount > 0 ||
    next.settings.dailyEchoCount > 0
  );
}

function effectiveMutationAtMs(state) {
  const next = normalizeState(state);
  if (next.settings.lastMutationAtMs > 0) return next.settings.lastMutationAtMs;
  const timestamps = []
    .concat(next.vocab.map((item) => Number(item.createdAt) || 0))
    .concat(next.recentEchos.map((item) => Number(item.createdAt) || 0))
    .concat(next.favoriteEchos.map((item) => Number(item.createdAt) || 0))
    .filter(Boolean);
  return timestamps.length ? Math.max(...timestamps) : nowMs();
}

function withCloudSyncTimestamp(state, timestamp) {
  const next = normalizeState(state);
  next.settings.lastCloudSyncAtMs = timestamp;
  if (!next.settings.lastMutationAtMs) {
    next.settings.lastMutationAtMs = timestamp;
  }
  return next;
}

function shouldPreferLocal(local, remoteUpdatedAtMs) {
  const localState = normalizeState(local);
  if (!hasMeaningfulState(localState)) return false;
  if (!localState.settings.lastCloudSyncAtMs) return true;
  const localMutation = effectiveMutationAtMs(localState);
  return (
    localMutation > localState.settings.lastCloudSyncAtMs &&
    localMutation >= remoteUpdatedAtMs
  );
}

async function userRefs(userId) {
  const userRef = db.collection("users").doc(userId);
  const stateRef = db.collection("user_states").doc(userId);
  return { userRef, stateRef };
}

async function readRemoteState(userId) {
  const { stateRef } = await userRefs(userId);
  const snapshot = await stateRef.get().catch(() => ({ data: null }));
  if (!snapshot || !snapshot.data) return null;
  return normalizeState(snapshot.data.state);
}

async function upsertUserMeta(userId, context) {
  const { userRef } = await userRefs(userId);
  await userRef.set({
    data: {
      userId,
      lastSeenAtMs: nowMs(),
      appId: context.APPID || "",
      openId: context.OPENID || "",
      unionId: context.UNIONID || "",
      updatedAtMs: nowMs()
    }
  });
}

async function writeRemoteState(userId, state) {
  const timestamp = Math.max(nowMs(), effectiveMutationAtMs(state));
  const normalized = withCloudSyncTimestamp(state, timestamp);
  const { stateRef } = await userRefs(userId);
  await stateRef.set({
    data: {
      userId,
      schemaVersion: 1,
      updatedAtMs: timestamp,
      state: normalized
    }
  });
  return normalized;
}

exports.main = async (event) => {
  const context = cloud.getWXContext();
  const userId = context.OPENID;
  const action = event && event.action;

  if (!userId) {
    return {
      ok: false,
      error: {
        code: "UNAUTHORIZED",
        message: "无法识别当前微信用户"
      }
    };
  }

  await upsertUserMeta(userId, context);

  try {
    const localState = normalizeState(event.state);

    if (action === "pull") {
      const remote = await readRemoteState(userId);
      return {
        ok: true,
        serverTimeMs: nowMs(),
        state: remote || localState,
        syncDecision: remote ? "pull_remote" : "keep_local",
        profile: { userId }
      };
    }

    if (action === "push") {
      const pushed = await writeRemoteState(userId, localState);
      return {
        ok: true,
        serverTimeMs: nowMs(),
        state: pushed,
        syncDecision: "push_local",
        profile: { userId }
      };
    }

    if (action === "sync") {
      const remote = await readRemoteState(userId);
      if (!remote || !hasMeaningfulState(remote)) {
        if (hasMeaningfulState(localState)) {
          const pushed = await writeRemoteState(userId, localState);
          return {
            ok: true,
            serverTimeMs: nowMs(),
            state: pushed,
            syncDecision: "push_local",
            profile: { userId }
          };
        }

        return {
          ok: true,
          serverTimeMs: nowMs(),
          state: localState,
          syncDecision: "keep_local",
          profile: { userId }
        };
      }

      const remoteUpdatedAtMs = Number(remote.settings.lastCloudSyncAtMs) || 0;
      if (shouldPreferLocal(localState, remoteUpdatedAtMs)) {
        const pushed = await writeRemoteState(userId, localState);
        return {
          ok: true,
          serverTimeMs: nowMs(),
          state: pushed,
          syncDecision: "push_local",
          profile: { userId }
        };
      }

      return {
        ok: true,
        serverTimeMs: nowMs(),
        state: remote,
        syncDecision: "pull_remote",
        profile: { userId }
      };
    }

    return {
      ok: false,
      error: {
        code: "INVALID_ACTION",
        message: "不支持的同步动作"
      }
    };
  } catch (error) {
    return {
      ok: false,
      error: {
        code: "SYNC_FAILED",
        message: error instanceof Error ? error.message : "同步失败"
      }
    };
  }
};
