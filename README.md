<div align="center">
<img width="1200" height="475" alt="GHBanner" src="https://github.com/user-attachments/assets/0aa67016-6eaf-458a-adb2-6e31a0763ed6" />
</div>

# Run and deploy your AI Studio app

This contains everything you need to run your app locally.

View your app in AI Studio: https://ai.studio/apps/temp/1

## Run Locally

**Prerequisites:**  Node.js


1. Install dependencies:
   `npm install`
2. Create `.env.local` with your Gemini key:
   - `VITE_GEMINI_API_KEY=your_key_here`
3. Important: AI features (auto-fill, story generation) call Gemini API.
   - Free-tier quota can be exhausted.
   - Depending on your Google AI billing settings, charges may apply after free limits.
   - When quota is exhausted, this app disables AI action buttons until quota resets.
4. Run the app:
   `npm run dev`
