# Fills a simulator's Echoknot library with example Dutch words and two stories for App Store
# screenshots: python3 scripts/storeshot-seed.py <path to library.sqlite>. Quit the app first.

import json, sqlite3, sys, uuid, datetime as dt
db = sqlite3.connect(sys.argv[1])
now = dt.datetime.now().astimezone()
today9 = now.replace(hour=8, minute=0, second=0, microsecond=0)
def ms(days_ago, minutes=0):
    return int((today9 - dt.timedelta(days=days_ago) + dt.timedelta(minutes=minutes)).timestamp() * 1000)
def g(pos, article="", hint="", plural="", dim="", present="", past="", pp="", comp="", sup="", notes=()):
    return {"partOfSpeech": pos, "article": article, "headlineInfo": (f"{article} " if article else ""), "briefHint": hint,
            "pluralForm": plural, "diminutiveForm": dim, "presentForm": present, "pastForm": past, "pastParticiple": pp,
            "comparativeForm": comp, "superlativeForm": sup, "paradigm": [], "notes": [{"label": l, "value": v} for l, v in notes]}
K = [
 # word, translation, example, exampleTr, context, grammar, details, days_ago, minutes
 ("uitnodigen", "to invite", "Wij nodigen jullie uit voor ons etentje.", "We're inviting you to our dinner.", "A message from Sanne",
  g("verb", hint="A separable verb: uit moves to the end of the sentence.", present="nodigt uit", past="nodigde uit", pp="uitgenodigd",
    notes=[("usage", "Often with voor: iemand uitnodigen voor een feest.")]),
  {"exampleClauses": ["iemand uitnodigen voor een feest", "je bent van harte uitgenodigd", "een vriend uitnodigen"],
   "etymology": "From uit (out) and the older verb nodigen, to urge or invite.", "synonyms": ["vragen", "inviteren"]}, 0, 95),
 ("afspraak", "appointment; agreement", "Ik heb morgen een afspraak bij de tandarts.", "I have a dentist appointment tomorrow.", "Email from the dentist",
  g("noun", "de", plural="afspraken", dim="afspraakje"),
  {"exampleClauses": ["een afspraak maken", "een afspraak afzeggen", "afspraak is afspraak"], "etymology": "", "synonyms": ["afspreken"]}, 0, 60),
 ("eigenlijk", "actually; really", "Eigenlijk heb ik vandaag geen tijd.", "Actually, I don't have time today.", None,
  g("adverb"), None, 0, 20),
 ("gezellig", "cosy; pleasant; sociable", "Het was een gezellige avond bij jullie.", "It was a lovely evening at your place.", "Dinner at Sanne's",
  g("adjective", comp="gezelliger", sup="gezelligst", hint="Describes a warm, friendly atmosphere."),
  {"exampleClauses": ["een gezellige avond", "het is hier gezellig", "gezellig samen eten"], "etymology": "From gezel, companion.", "synonyms": ["knus", "prettig"]}, 1, 0),
 ("vergeten", "to forget", "Ik ben mijn sleutels weer vergeten.", "I forgot my keys again.", None,
  g("verb", present="vergeet", past="vergat", pp="vergeten"), None, 1, 30),
 ("fiets", "bicycle", "Ik ga elke dag met de fiets naar mijn werk.", "I cycle to work every day.", "Station Utrecht",
  g("noun", "de", plural="fietsen", dim="fietsje"),
  {"exampleClauses": ["op de fiets", "met de fiets gaan"], "etymology": "Origin uncertain; first recorded in the 1870s.", "synonyms": ["rijwiel"]}, 1, 60),
 ("trein", "train", "De trein naar Amsterdam heeft vertraging.", "The train to Amsterdam is delayed.", "Station Utrecht",
  g("noun", "de", plural="treinen", dim="treintje"), None, 1, 90),
 ("lekker", "tasty; nice", "De soep is echt lekker.", "The soup is really tasty.", None,
  g("adjective", comp="lekkerder", sup="lekkerst"), None, 2, 0),
 ("buurman", "neighbour", "Mijn buurman helpt me met de verhuizing.", "My neighbour is helping me move.", None,
  g("noun", "de", plural="buren"), None, 2, 30),
 ("regen", "rain", "Er komt morgen veel regen.", "There will be a lot of rain tomorrow.", "Weather app",
  g("noun", "de", plural="regens"), None, 2, 60),
 ("misschien", "maybe; perhaps", "Misschien gaan we zaterdag naar het strand.", "Maybe we'll go to the beach on Saturday.", None,
  g("adverb"), None, 3, 0),
 ("ontbijt", "breakfast", "Het ontbijt staat om acht uur klaar.", "Breakfast is ready at eight.", None,
  g("noun", "het", plural="ontbijten", dim="ontbijtje"), None, 3, 30),
 ("langzaam", "slow; slowly", "Kun je iets langzamer praten?", "Could you speak a little more slowly?", None,
  g("adjective", comp="langzamer", sup="langzaamst"), None, 4, 0),
 ("huren", "to rent", "We huren een huisje aan zee.", "We're renting a little house by the sea.", None,
  g("verb", present="huurt", past="huurde", pp="gehuurd"), None, 5, 0),
 ("boodschap", "errand; message", "Ik doe even boodschappen bij de supermarkt.", "I'm just getting groceries at the supermarket.", None,
  g("noun", "de", plural="boodschappen", dim="boodschapje"), None, 6, 0),
 ("koffie", "coffee", "Zullen we koffie drinken?", "Shall we get a coffee?", None,
  g("noun", "de", plural="koffies"), None, 7, 0),
 ("zon", "sun", "De zon schijnt vandaag.", "The sun is shining today.", None, g("noun", "de", plural="zonnen", dim="zonnetje"), None, 8, 0),
 ("werken", "to work", "Ik werk vandaag thuis.", "I'm working from home today.", None, g("verb", present="werkt", past="werkte", pp="gewerkt"), None, 9, 0),
 ("brood", "bread", "We halen vers brood bij de bakker.", "We get fresh bread from the baker.", None, g("noun", "het", plural="broden", dim="broodje"), None, 10, 0),
 ("duur", "expensive", "Dit restaurant is te duur.", "This restaurant is too expensive.", None, g("adjective", comp="duurder", sup="duurst"), None, 11, 0),
]
db.execute("delete from knot"); db.execute("delete from echo")
ids = {}
for word, tr, ex, ext, ctx, gram, det, days, mins in K:
    i = str(uuid.uuid4()).upper(); ids[word] = i; t = ms(days, mins)
    p = {"id": i, "word": word, "language": "nl", "translation": tr, "example": ex, "exampleTranslation": ext, "tags": [],
         "grammar": gram, "createdAt": t, "updatedAt": t}
    if ctx: p["context"] = ctx
    if det: p["details"] = det
    db.execute("insert into knot(id,payload,updatedAt,dirty) values(?,?,?,0)", (i, json.dumps(p).encode(), t))
echoes = [
 ("Vanochtend fiets ik langzaam naar het station. Het regent een beetje, maar dat vind ik niet erg. In de trein drink ik koffie met mijn buurman. Hij nodigt me uit voor een gezellige avond. Eigenlijk heb ik geen tijd, maar ik zeg toch ja.",
  "This morning I cycle slowly to the station. It's raining a little, but I don't mind. On the train I have coffee with my neighbour. He invites me to a cosy evening. Actually I don't have time, but I say yes anyway.",
  ["fiets", "langzaam", "regen", "trein", "koffie", "buurman", "uitnodigen", "gezellig", "eigenlijk"], True, 0, 120),
 ("Mijn buurman vergeet altijd zijn sleutels. Vandaag staat hij weer voor de deur. Ik zet koffie en we eten een lekker ontbijt. Misschien moet hij een extra sleutel bij mij laten.",
  "My neighbour always forgets his keys. Today he's at the door again. I make coffee and we have a nice breakfast. Maybe he should leave a spare key with me.",
  ["buurman", "vergeten", "koffie", "lekker", "ontbijt", "misschien"], False, 3, 60),
]
for story, tr, words, fav, days, mins in echoes:
    i = str(uuid.uuid4()).upper(); t = ms(days, mins)
    p = {"id": i, "language": "nl", "story": story, "translation": tr, "knotIDs": [ids[w] for w in words], "words": words,
         "isFavorite": fav, "createdAt": t, "updatedAt": t}
    db.execute("insert into echo(id,payload,updatedAt,dirty) values(?,?,?,0)", (i, json.dumps(p).encode(), t))
prefs = {"learningLanguage": "nl", "echoSentences": 5, "level": "beginnerA2", "theme": "system", "aiConsent": "granted",
         "onboardingCompleted": True, "updatedAt": ms(12)}
db.execute("delete from preferences")
db.execute("insert into preferences(id,payload,updatedAt,dirty) values(1,?,?,0)", (json.dumps(prefs).encode(), ms(12)))
db.commit(); print("seeded", len(K), "knots")
