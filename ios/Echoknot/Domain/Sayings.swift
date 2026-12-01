import Foundation

/// A well-known saying in the learning language, with its meaning. Built in: no AI, no network.
struct Saying: Equatable, Sendable {
    let text: String
    let english: String
    let simplified: String
    let traditional: String

    func meaning(for locale: LearnerLocale) -> String {
        switch locale {
        case .english: english
        case .simplifiedChinese: simplified
        case .traditionalChinese: traditional
        }
    }

    /// The same saying all day, the next one tomorrow.
    static func ofTheDay(for language: LearningLanguage, on date: Date = .now, calendar: Calendar = .current) -> Saying {
        let sayings = all(for: language)
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return sayings[day % sayings.count]
    }

    static func all(for language: LearningLanguage) -> [Saying] {
        switch language {
        case .dutch: dutch
        case .spanish: spanish
        case .french: french
        case .german: german
        case .japanese: japanese
        case .korean: korean
        case .italian: italian
        case .portuguese: portuguese
        case .chinese: chinese
        case .norwegian: norwegian
        case .swedish: swedish
        case .english: english
        }
    }
}

private func s(_ text: String, _ english: String, _ simplified: String, _ traditional: String) -> Saying {
    Saying(text: text, english: english, simplified: simplified, traditional: traditional)
}

private extension Saying {
    static let dutch = [
        s("Wie niet waagt, wie niet wint.", "Nothing ventured, nothing gained.", "不冒险，就不会有收获。", "不冒險，就不會有收穫。"),
        s("Oefening baart kunst.", "Practice makes perfect.", "熟能生巧。", "熟能生巧。"),
        s("Haastige spoed is zelden goed.", "More haste, less speed.", "欲速则不达。", "欲速則不達。"),
        s("Alle begin is moeilijk.", "Every beginning is hard.", "万事开头难。", "萬事開頭難。"),
        s("Oost west, thuis best.", "East or west, home is best.", "金窝银窝，不如自己的狗窝。", "金窩銀窩，不如自己的狗窩。"),
        s("Een goed begin is het halve werk.", "Well begun is half done.", "好的开始是成功的一半。", "好的開始是成功的一半。"),
        s("Na regen komt zonneschijn.", "After rain comes sunshine.", "雨过天晴。", "雨過天晴。"),
        s("Stille wateren hebben diepe gronden.", "Still waters run deep.", "静水流深。", "靜水流深。"),
        s("Wie a zegt, moet ook b zeggen.", "If you start something, see it through.", "既然开了头，就要做到底。", "既然開了頭，就要做到底。"),
        s("Over smaak valt niet te twisten.", "There's no arguing about taste.", "萝卜青菜，各有所爱。", "蘿蔔青菜，各有所愛。"),
        s("Hoge bomen vangen veel wind.", "Tall trees catch a lot of wind.", "树大招风。", "樹大招風。"),
        s("Twee weten meer dan één.", "Two heads are better than one.", "两个人想总比一个人想得周全。", "兩個人想總比一個人想得周全。"),
        s("Geen rook zonder vuur.", "No smoke without fire.", "无风不起浪。", "無風不起浪。"),
        s("Spreken is zilver, zwijgen is goud.", "Speech is silver, silence is golden.", "说话是银，沉默是金。", "說話是銀，沉默是金。"),
        s("Morgenstond heeft goud in de mond.", "The early hours are the most valuable.", "一日之计在于晨。", "一日之計在於晨。"),
        s("Ieder huisje heeft zijn kruisje.", "Every household has its troubles.", "家家有本难念的经。", "家家有本難唸的經。"),
        s("Beter laat dan nooit.", "Better late than never.", "迟做总比不做好。", "遲做總比不做好。"),
        s("Wie het laatst lacht, lacht het best.", "He who laughs last laughs best.", "笑到最后的人笑得最好。", "笑到最後的人笑得最好。"),
        s("Zachte heelmeesters maken stinkende wonden.", "Being too gentle with a problem makes it worse.", "对问题太手软，只会让它更糟。", "對問題太手軟，只會讓它更糟。"),
        s("Kleine potjes hebben grote oren.", "Little children hear everything.", "小孩子耳朵尖。", "小孩子耳朵尖。"),
    ]

    static let spanish = [
        s("Poco a poco se va lejos.", "Little by little, you go far.", "一步一步，也能走得很远。", "一步一步，也能走得很遠。"),
        s("Más vale tarde que nunca.", "Better late than never.", "迟做总比不做好。", "遲做總比不做好。"),
        s("Querer es poder.", "Where there's a will, there's a way.", "有志者事竟成。", "有志者事竟成。"),
        s("No hay mal que por bien no venga.", "Every cloud has a silver lining.", "塞翁失马，焉知非福。", "塞翁失馬，焉知非福。"),
        s("Dime con quién andas y te diré quién eres.", "You are the company you keep.", "近朱者赤，近墨者黑。", "近朱者赤，近墨者黑。"),
        s("A quien madruga, Dios le ayuda.", "The early bird catches the worm.", "早起的鸟儿有虫吃。", "早起的鳥兒有蟲吃。"),
        s("En boca cerrada no entran moscas.", "Sometimes it's wiser to say nothing.", "少说为妙。", "少說為妙。"),
        s("Ojos que no ven, corazón que no siente.", "What the eye doesn't see, the heart doesn't grieve over.", "眼不见，心不烦。", "眼不見，心不煩。"),
        s("Más vale prevenir que curar.", "Prevention is better than cure.", "防患于未然。", "防患於未然。"),
        s("Del dicho al hecho hay mucho trecho.", "Easier said than done.", "说起来容易，做起来难。", "說起來容易，做起來難。"),
        s("Camarón que se duerme se lo lleva la corriente.", "If you don't keep moving, you get left behind.", "不进则退。", "不進則退。"),
        s("Al mal tiempo, buena cara.", "Keep smiling when times are hard.", "逆境中也要保持笑容。", "逆境中也要保持笑容。"),
        s("El que busca, encuentra.", "Seek and you shall find.", "有心寻找，必有所得。", "有心尋找，必有所得。"),
    ]

    static let french = [
        s("Petit à petit, l'oiseau fait son nid.", "Little by little, the bird builds its nest.", "一点一滴，积少成多。", "一點一滴，積少成多。"),
        s("Qui ne risque rien n'a rien.", "Nothing ventured, nothing gained.", "不冒险，就不会有收获。", "不冒險，就不會有收穫。"),
        s("L'habit ne fait pas le moine.", "Don't judge by appearances.", "人不可貌相。", "人不可貌相。"),
        s("Après la pluie, le beau temps.", "After rain comes fine weather.", "雨过天晴。", "雨過天晴。"),
        s("Il faut battre le fer pendant qu'il est chaud.", "Strike while the iron is hot.", "趁热打铁。", "趁熱打鐵。"),
        s("Qui va lentement va sûrement.", "Slow and steady goes safely.", "稳扎稳打。", "穩紮穩打。"),
        s("C'est en forgeant qu'on devient forgeron.", "Practice makes perfect.", "熟能生巧。", "熟能生巧。"),
        s("Vouloir, c'est pouvoir.", "Where there's a will, there's a way.", "有志者事竟成。", "有志者事竟成。"),
        s("Les murs ont des oreilles.", "The walls have ears.", "隔墙有耳。", "隔牆有耳。"),
        s("Chacun son goût.", "To each their own.", "各有所好。", "各有所好。"),
        s("Loin des yeux, loin du cœur.", "Out of sight, out of mind.", "离久情疏。", "離久情疏。"),
        s("Tout vient à point à qui sait attendre.", "Good things come to those who wait.", "耐心等待，水到渠成。", "耐心等待，水到渠成。"),
        s("Mieux vaut tard que jamais.", "Better late than never.", "迟做总比不做好。", "遲做總比不做好。"),
    ]

    static let german = [
        s("Übung macht den Meister.", "Practice makes perfect.", "熟能生巧。", "熟能生巧。"),
        s("Aller Anfang ist schwer.", "Every beginning is hard.", "万事开头难。", "萬事開頭難。"),
        s("Ende gut, alles gut.", "All's well that ends well.", "结果好，一切都好。", "結果好，一切都好。"),
        s("Morgenstund hat Gold im Mund.", "The early hours are the most valuable.", "一日之计在于晨。", "一日之計在於晨。"),
        s("Steter Tropfen höhlt den Stein.", "Constant dripping wears away the stone.", "滴水穿石。", "滴水穿石。"),
        s("Wer A sagt, muss auch B sagen.", "If you start something, see it through.", "既然开了头，就要做到底。", "既然開了頭，就要做到底。"),
        s("Reden ist Silber, Schweigen ist Gold.", "Speech is silver, silence is golden.", "说话是银，沉默是金。", "說話是銀，沉默是金。"),
        s("Was du heute kannst besorgen, das verschiebe nicht auf morgen.", "Don't put off until tomorrow what you can do today.", "今日事，今日毕。", "今日事，今日畢。"),
        s("Kommt Zeit, kommt Rat.", "Answers come with time.", "时间会带来办法。", "時間會帶來辦法。"),
        s("Wer rastet, der rostet.", "If you rest, you rust.", "不用则废。", "不用則廢。"),
        s("Lügen haben kurze Beine.", "Lies don't get far.", "谎言走不远。", "謊言走不遠。"),
        s("Viele Köche verderben den Brei.", "Too many cooks spoil the broth.", "人多手杂反误事。", "人多手雜反誤事。"),
        s("Der Apfel fällt nicht weit vom Stamm.", "The apple doesn't fall far from the tree.", "有其父必有其子。", "有其父必有其子。"),
        s("Besser spät als nie.", "Better late than never.", "迟做总比不做好。", "遲做總比不做好。"),
    ]

    static let japanese = [
        s("七転び八起き", "Fall seven times, get up eight.", "屡败屡战。", "屢敗屢戰。"),
        s("猿も木から落ちる", "Even monkeys fall from trees.", "智者千虑，必有一失。", "智者千慮，必有一失。"),
        s("石の上にも三年", "Perseverance pays off.", "坚持就会有回报。", "堅持就會有回報。"),
        s("急がば回れ", "More haste, less speed.", "欲速则不达。", "欲速則不達。"),
        s("塵も積もれば山となる", "Even dust, piled up, becomes a mountain.", "积少成多。", "積少成多。"),
        s("花より団子", "Substance over style.", "重实惠，轻虚名。", "重實惠，輕虛名。"),
        s("井の中の蛙大海を知らず", "The frog in the well knows nothing of the sea.", "井底之蛙。", "井底之蛙。"),
        s("百聞は一見に如かず", "Seeing once beats hearing a hundred times.", "百闻不如一见。", "百聞不如一見。"),
        s("継続は力なり", "Persistence is power.", "坚持就是力量。", "堅持就是力量。"),
        s("笑う門には福来る", "Fortune comes to those who smile.", "笑口常开，福气自来。", "笑口常開，福氣自來。"),
        s("雨降って地固まる", "After the rain, the ground grows firm.", "风雨过后，地基更稳。", "風雨過後，地基更穩。"),
        s("案ずるより産むが易し", "Doing is easier than worrying.", "做起来比担心容易。", "做起來比擔心容易。"),
        s("良薬は口に苦し", "Good medicine tastes bitter.", "良药苦口。", "良藥苦口。"),
        s("一期一会", "Treasure every meeting; it won't come again.", "一生一次的相遇，珍惜当下。", "一生一次的相遇，珍惜當下。"),
    ]

    static let korean = [
        s("시작이 반이다.", "Well begun is half done.", "好的开始是成功的一半。", "好的開始是成功的一半。"),
        s("천 리 길도 한 걸음부터.", "A journey of a thousand miles begins with one step.", "千里之行，始于足下。", "千里之行，始於足下。"),
        s("낮말은 새가 듣고 밤말은 쥐가 듣는다.", "The walls have ears.", "隔墙有耳。", "隔牆有耳。"),
        s("가는 말이 고와야 오는 말이 곱다.", "Speak kindly and you'll be spoken to kindly.", "你对人客气，人也对你客气。", "你對人客氣，人也對你客氣。"),
        s("백지장도 맞들면 낫다.", "Even a sheet of paper is lighter when two lift it.", "众人拾柴火焰高。", "眾人拾柴火焰高。"),
        s("티끌 모아 태산.", "Gather dust and it becomes a mountain.", "积少成多。", "積少成多。"),
        s("원숭이도 나무에서 떨어진다.", "Even monkeys fall from trees.", "智者千虑，必有一失。", "智者千慮，必有一失。"),
        s("고생 끝에 낙이 온다.", "After hardship comes joy.", "苦尽甘来。", "苦盡甘來。"),
        s("등잔 밑이 어둡다.", "It's darkest under the lamp.", "灯下黑：越近越看不见。", "燈下黑：越近越看不見。"),
        s("세 살 버릇 여든까지 간다.", "Habits formed young last a lifetime.", "三岁看老。", "三歲看老。"),
        s("백 번 듣는 것이 한 번 보는 것만 못하다.", "Seeing once beats hearing a hundred times.", "百闻不如一见。", "百聞不如一見。"),
        s("뜻이 있는 곳에 길이 있다.", "Where there's a will, there's a way.", "有志者事竟成。", "有志者事竟成。"),
    ]

    static let italian = [
        s("Chi va piano va sano e va lontano.", "Slow and steady goes far.", "慢慢走，走得稳也走得远。", "慢慢走，走得穩也走得遠。"),
        s("Chi dorme non piglia pesci.", "You can't catch fish while you sleep.", "不劳无获。", "不勞無獲。"),
        s("L'appetito vien mangiando.", "Appetite comes with eating.", "越做越有兴致。", "越做越有興致。"),
        s("Roma non fu fatta in un giorno.", "Rome wasn't built in a day.", "罗马不是一天建成的。", "羅馬不是一天建成的。"),
        s("Chi cerca trova.", "Seek and you shall find.", "有心寻找，必有所得。", "有心尋找，必有所得。"),
        s("Paese che vai, usanza che trovi.", "When in Rome, do as the Romans do.", "入乡随俗。", "入鄉隨俗。"),
        s("Tra il dire e il fare c'è di mezzo il mare.", "Easier said than done.", "说起来容易，做起来难。", "說起來容易，做起來難。"),
        s("Il tempo è denaro.", "Time is money.", "时间就是金钱。", "時間就是金錢。"),
        s("Non tutte le ciambelle riescono col buco.", "Things don't always turn out as planned.", "事情不会总是尽如人意。", "事情不會總是盡如人意。"),
        s("Ride bene chi ride ultimo.", "He who laughs last laughs best.", "笑到最后的人笑得最好。", "笑到最後的人笑得最好。"),
        s("Volere è potere.", "Where there's a will, there's a way.", "有志者事竟成。", "有志者事竟成。"),
        s("Meglio tardi che mai.", "Better late than never.", "迟做总比不做好。", "遲做總比不做好。"),
    ]

    static let portuguese = [
        s("Devagar se vai ao longe.", "Slowly, you go far.", "慢慢走也能走得很远。", "慢慢走也能走得很遠。"),
        s("Água mole em pedra dura, tanto bate até que fura.", "Constant dripping wears away the stone.", "滴水穿石。", "滴水穿石。"),
        s("Quem não arrisca não petisca.", "Nothing ventured, nothing gained.", "不冒险，就不会有收获。", "不冒險，就不會有收穫。"),
        s("De grão em grão, a galinha enche o papo.", "Grain by grain, the hen fills up.", "积少成多。", "積少成多。"),
        s("Quem espera sempre alcança.", "Good things come to those who wait.", "耐心等待，终有所得。", "耐心等待，終有所得。"),
        s("A pressa é inimiga da perfeição.", "Haste is the enemy of perfection.", "欲速则不达。", "欲速則不達。"),
        s("Cada macaco no seu galho.", "Everyone to their own place.", "各司其职。", "各司其職。"),
        s("Em terra de cego, quem tem um olho é rei.", "In the land of the blind, the one-eyed man is king.", "山中无老虎，猴子称大王。", "山中無老虎，猴子稱大王。"),
        s("Diz-me com quem andas, dir-te-ei quem és.", "You are the company you keep.", "近朱者赤，近墨者黑。", "近朱者赤，近墨者黑。"),
        s("Depois da tempestade vem a bonança.", "After the storm comes the calm.", "雨过天晴。", "雨過天晴。"),
        s("Quem tem boca vai a Roma.", "If you can ask, you can get anywhere.", "路在嘴边，开口就能到。", "路在嘴邊，開口就能到。"),
        s("Mais vale tarde do que nunca.", "Better late than never.", "迟做总比不做好。", "遲做總比不做好。"),
    ]

    static let chinese = [
        s("千里之行，始于足下。", "A journey of a thousand miles begins with one step.", "再远的路也从第一步开始。", "再遠的路也從第一步開始。"),
        s("熟能生巧。", "Practice makes perfect.", "练得多了，自然就做得好。", "練得多了，自然就做得好。"),
        s("三人行，必有我师。", "Among any three people, one can teach me something.", "处处都有值得学习的人。", "處處都有值得學習的人。"),
        s("学而时习之，不亦说乎？", "Isn't it a joy to learn and practise often?", "学了常常温习，是件快乐的事。", "學了常常溫習，是件快樂的事。"),
        s("活到老，学到老。", "Keep learning as long as you live.", "学习没有终点。", "學習沒有終點。"),
        s("滴水穿石。", "Dripping water wears through stone.", "坚持不懈，必有成效。", "堅持不懈，必有成效。"),
        s("百闻不如一见。", "Seeing once beats hearing a hundred times.", "亲眼看到比听说更可靠。", "親眼看到比聽說更可靠。"),
        s("一寸光阴一寸金。", "An inch of time is an inch of gold.", "时间很宝贵。", "時間很寶貴。"),
        s("温故而知新。", "Review the old to learn the new.", "复习旧知识，能有新体会。", "複習舊知識，能有新體會。"),
        s("有志者事竟成。", "Where there's a will, there's a way.", "有决心就能成功。", "有決心就能成功。"),
        s("知之为知之，不知为不知。", "Know what you know, and admit what you don't.", "诚实面对自己知道多少。", "誠實面對自己知道多少。"),
        s("万事开头难。", "Every beginning is hard.", "开始总是最难的。", "開始總是最難的。"),
    ]

    static let norwegian = [
        s("Øvelse gjør mester.", "Practice makes perfect.", "熟能生巧。", "熟能生巧。"),
        s("Borte bra, men hjemme best.", "Away is good, but home is best.", "出门虽好，还是家最好。", "出門雖好，還是家最好。"),
        s("Det finnes ikke dårlig vær, bare dårlige klær.", "There's no bad weather, only bad clothes.", "没有坏天气，只有不合适的衣服。", "沒有壞天氣，只有不合適的衣服。"),
        s("Den som venter på noe godt, venter ikke forgjeves.", "Good things are worth waiting for.", "好事值得等待。", "好事值得等待。"),
        s("Morgenstund har gull i munn.", "The early hours are the most valuable.", "一日之计在于晨。", "一日之計在於晨。"),
        s("Alle gode ting er tre.", "All good things come in threes.", "好事成三。", "好事成三。"),
        s("Liten tue kan velte stort lass.", "Small things can upset big plans.", "小事也能坏大事。", "小事也能壞大事。"),
        s("Man skal ikke skue hunden på hårene.", "Don't judge by appearances.", "人不可貌相。", "人不可貌相。"),
        s("Ingen roser uten torner.", "No rose without thorns.", "没有不带刺的玫瑰。", "沒有不帶刺的玫瑰。"),
        s("Den som intet våger, intet vinner.", "Nothing ventured, nothing gained.", "不冒险，就不会有收获。", "不冒險，就不會有收穫。"),
        s("Ut på tur, aldri sur.", "Out on a hike, never in a bad mood.", "出去走走，心情就好。", "出去走走，心情就好。"),
        s("Bedre sent enn aldri.", "Better late than never.", "迟做总比不做好。", "遲做總比不做好。"),
    ]

    static let swedish = [
        s("Övning ger färdighet.", "Practice makes perfect.", "熟能生巧。", "熟能生巧。"),
        s("Borta bra men hemma bäst.", "Away is good, but home is best.", "出门虽好，还是家最好。", "出門雖好，還是家最好。"),
        s("Det finns inget dåligt väder, bara dåliga kläder.", "There's no bad weather, only bad clothes.", "没有坏天气，只有不合适的衣服。", "沒有壞天氣，只有不合適的衣服。"),
        s("Den som väntar på något gott väntar aldrig för länge.", "Good things are worth waiting for.", "好事值得等待。", "好事值得等待。"),
        s("Morgonstund har guld i mund.", "The early hours are the most valuable.", "一日之计在于晨。", "一日之計在於晨。"),
        s("Liten tuva stjälper ofta stort lass.", "Small things can upset big plans.", "小事也能坏大事。", "小事也能壞大事。"),
        s("Ingen ros utan törnen.", "No rose without thorns.", "没有不带刺的玫瑰。", "沒有不帶刺的玫瑰。"),
        s("Man ska inte sälja skinnet förrän björnen är skjuten.", "Don't count your chickens before they hatch.", "别高兴得太早。", "別高興得太早。"),
        s("Delad glädje är dubbel glädje, delad sorg är halv sorg.", "Shared joy is double joy; shared sorrow is half a sorrow.", "分享的快乐加倍，分担的悲伤减半。", "分享的快樂加倍，分擔的悲傷減半。"),
        s("Lagom är bäst.", "Just enough is best.", "恰到好处最好。", "恰到好處最好。"),
        s("Den som gapar efter mycket mister ofta hela stycket.", "Grasp at too much and you lose it all.", "贪多必失。", "貪多必失。"),
        s("Bättre sent än aldrig.", "Better late than never.", "迟做总比不做好。", "遲做總比不做好。"),
    ]

    static let english = [
        s("Practice makes perfect.", "Doing something often is how you get good at it.", "熟能生巧。", "熟能生巧。"),
        s("Actions speak louder than words.", "What you do says more than what you say.", "行动胜于言语。", "行動勝於言語。"),
        s("Every cloud has a silver lining.", "Something good comes out of most bad things.", "塞翁失马，焉知非福。", "塞翁失馬，焉知非福。"),
        s("The early bird catches the worm.", "Starting early gives you an advantage.", "早起的鸟儿有虫吃。", "早起的鳥兒有蟲吃。"),
        s("Rome wasn't built in a day.", "Big things take time.", "罗马不是一天建成的。", "羅馬不是一天建成的。"),
        s("Where there's a will, there's a way.", "If you want it enough, you'll find a way.", "有志者事竟成。", "有志者事竟成。"),
        s("Don't judge a book by its cover.", "Don't judge by appearances.", "人不可貌相。", "人不可貌相。"),
        s("Slow and steady wins the race.", "Steady effort beats rushing.", "稳扎稳打才能赢。", "穩紮穩打才能贏。"),
        s("Two heads are better than one.", "Problems are easier to solve together.", "三个臭皮匠，顶个诸葛亮。", "三個臭皮匠，頂個諸葛亮。"),
        s("Practise what you preach.", "Do what you tell others to do.", "以身作则。", "以身作則。"),
        s("Every little helps.", "Even small amounts make a difference.", "积少成多。", "積少成多。"),
        s("Better late than never.", "Doing it late beats not doing it at all.", "迟做总比不做好。", "遲做總比不做好。"),
    ]
}
