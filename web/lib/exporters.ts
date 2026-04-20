import { Locale } from "../i18n";
import { EchoStory, PersistedState, WordEntry } from "../types";
import { formatDate, formatTime, learningLanguageLabel } from "./uiHelpers";

const downloadBlob = (blob: Blob, filename: string) => {
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement("a");
  anchor.href = url;
  anchor.download = filename;
  anchor.click();
  URL.revokeObjectURL(url);
};

const printableKnot = (entry: WordEntry, locale: Locale) => `
  <section style="margin-bottom: 24px; padding-bottom: 24px; border-bottom: 1px solid #e5e7eb;">
    <h2 style="margin: 0 0 6px; font-size: 22px;">${entry.word}</h2>
    <p style="margin: 0 0 8px; color: #9a3412; font-weight: 600;">${entry.translation}</p>
    <p style="margin: 0 0 10px; color: #6b7280; font-size: 13px;">${learningLanguageLabel(entry.language, locale)} · ${formatDate(entry.createdAt, locale)} · ${formatTime(entry.createdAt, locale)}</p>
    ${entry.sampleUsage ? `<p style="margin: 0 0 8px;"><strong>Usage:</strong> ${entry.sampleUsage}</p>` : ""}
    ${entry.sampleUsageTranslation ? `<p style="margin: 0 0 8px;"><strong>Translation:</strong> ${entry.sampleUsageTranslation}</p>` : ""}
    ${entry.context ? `<p style="margin: 0;"><strong>Anchor:</strong> ${entry.context}</p>` : ""}
  </section>
`;

const printableEcho = (echo: EchoStory, locale: Locale) => `
  <section style="margin-bottom: 24px; padding-bottom: 24px; border-bottom: 1px solid #e5e7eb;">
    <h2 style="margin: 0 0 6px; font-size: 22px;">Saved echo</h2>
    <p style="margin: 0 0 10px; color: #6b7280; font-size: 13px;">${learningLanguageLabel(echo.language, locale)} · ${formatDate(echo.createdAt, locale)} · ${formatTime(echo.createdAt, locale)}</p>
    <p style="white-space: pre-wrap; margin: 0 0 10px;">${echo.sourceStory}</p>
    ${echo.englishStory ? `<p style="white-space: pre-wrap; margin: 0 0 10px; color: #374151;"><strong>English</strong><br/>${echo.englishStory}</p>` : ""}
    ${echo.selectedWords.length ? `<p style="margin: 0; color: #6b7280;"><strong>Knots:</strong> ${echo.selectedWords.join(", ")}</p>` : ""}
  </section>
`;

export const exportStateAsJson = (state: PersistedState) => {
  const blob = new Blob([JSON.stringify(state, null, 2)], { type: "application/json" });
  downloadBlob(blob, "echoknot-export.json");
};

export const exportStateAsPdf = (state: PersistedState, locale: Locale) => {
  const printable = window.open("", "_blank", "noopener,noreferrer,width=900,height=1200");
  if (!printable) return false;

  printable.document.write(`
    <html>
      <head>
        <title>Echoknot export</title>
        <style>
          body { font-family: Georgia, serif; margin: 40px; color: #111827; line-height: 1.6; }
          h1 { margin-bottom: 6px; }
          .meta { margin-bottom: 30px; color: #6b7280; }
        </style>
      </head>
      <body>
        <h1>Echoknot export</h1>
        <p class="meta">${state.vocab.length} knots · ${state.favoriteEchos.length} favorite echos</p>
        ${state.vocab.map((entry) => printableKnot(entry, locale)).join("")}
        ${state.favoriteEchos.length ? `<h1 style="margin-top: 40px;">Favorite echos</h1>` : ""}
        ${state.favoriteEchos.map((echo) => printableEcho(echo, locale)).join("")}
      </body>
    </html>
  `);
  printable.document.close();
  printable.focus();
  printable.print();
  return true;
};
