# Echoknot privacy policy

Effective date: 22 December 2026 (Echoknot 2.2)

Echoknot keeps your words on your iPhone. A few things leave it, only for the reasons below.

## On your iPhone

Your knots (word, meaning, examples, where you met it, tags, grammar), your stories and your
settings are stored on your iPhone, in a database protected by iOS file encryption. You can export
them as JSON or PDF, import them again, or delete them all in Settings.

## Words from a photo

When you pick words from a photo, your iPhone reads its text. The photo isn't sent anywhere, and
Echoknot doesn't keep it. A word you add is treated like any other: its sentence is kept on your
iPhone as where you met it, and only the word goes to AI, if you allow AI.

## AI features

AI fills in words, writes stories and practice, and checks your sentences only after you allow it
(on first launch, or later in Settings → AI). You can turn it off at any time.

When you use an AI feature, Echoknot sends the word or words, the language you're learning, your
level and your app language to Echoknot's server (tang-spark.no). The server sends a request to
Alibaba Cloud's Qwen model and returns the result. When you ask Echoknot to check a sentence you
wrote with a word, that sentence is sent too. Notes such as where you met a word and your tags are
not sent, and stories are sent only to be read aloud (see Listening). The server doesn't keep what
you send.

To keep daily AI limits fair, every installation signs in to Firebase Authentication anonymously.
This gives the device a random ID with no name or email attached. The server keeps a count of AI
requests per ID and per day. To check that requests come from the real app, the app uses Apple's
App Attest through Firebase App Check. If you have Premium, the app sends its App Store
subscription receipt (and, during a billing grace period, the subscription's renewal status) so the
server can apply Premium limits.

## Premium backup

With Premium you can sign in with Apple to back up your library. Your knots, stories and settings
are then stored in Google Firebase Cloud Firestore under your account, along with your name and
email if Apple shares them. Backup runs only while you're signed in with Premium.

## Deleting your data

Settings → Backup → Delete account removes your cloud backup and your account, and revokes Echoknot's
Sign in with Apple access. Knots on your iPhone stay until you delete them. Settings → Your data →
Delete all knots and stories removes them from your iPhone, and from your backup if you're signed in.

## Listening

Without Premium, words, examples and stories are read aloud by your iPhone's own voices, and nothing
is sent for this. Only the sample in the Premium screen is read in a natural voice, as below.

With Premium and AI allowed, they are read in the natural voice you pick in Settings → Voice. The
app sends the text you play and the voice's name to Echoknot's server, which has Microsoft Azure AI
Speech read it and returns the audio. So the same text isn't read twice, the server keeps the audio
for each text and voice, with nothing that identifies you, and your iPhone keeps recent readings.
Choose your iPhone's own voice in Settings → Voice to send nothing. Trying a voice in that list plays
a recording that comes with the app.

## What Echoknot doesn't do

No advertising, no tracking across apps or websites, no selling or sharing of your data, no
analytics.

## Services used

- Echoknot server on Netlify (tang-spark.no): AI and read-aloud requests, daily counts, and read-aloud audio
- Alibaba Cloud Model Studio (Qwen): writing meanings, examples, stories and practice, and checking
  your sentences
- Microsoft Azure AI Speech: reading text aloud in natural voices (Premium)
- Google Firebase: anonymous and Apple sign-in, App Check, Premium backup (Firestore)
- Apple: App Store purchases, Sign in with Apple, App Attest

## Contact

hello@tang-spark.no
