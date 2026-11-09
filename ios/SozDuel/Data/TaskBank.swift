// Truth & dare prompts. Each row has 7 strings in Lang.allCases order: en, az, tr, ru, es, de, fr.
import Foundation

enum TaskBank {
    static let friendTruths: [[String]] = [
        ["What is the last lie you told, and to whom?", "Ən son kimə yalan danışmısan və nə barədə?", "En son kime ve ne hakkında yalan söyledin?", "Кому и о чём ты солгал в последний раз?", "¿Cuál fue la última mentira que dijiste y a quién?", "Wen hast du zuletzt angelogen und worüber?", "Quel est le dernier mensonge que tu as dit, et à qui ?"],
        ["What is the most embarrassing thing in your search history?", "Telefonunda ən utandırıcı axtarışın nə olub?", "Arama geçmişindeki en utanç verici şey nedir?", "Что самое неловкое в твоей истории поиска?", "¿Qué es lo más vergonzoso en tu historial de búsqueda?", "Was ist das Peinlichste in deinem Suchverlauf?", "Quelle est la chose la plus gênante dans ton historique de recherche ?"],
        ["What is a fear you have never told anyone?", "Heç kimə deməmisən, amma qorxduğun bir şey nə?", "Kimseye söylemediğin bir korkun nedir?", "Какой свой страх ты никому не рассказывал?", "¿Qué miedo nunca le has contado a nadie?", "Welche Angst hast du noch nie jemandem erzählt?", "Quelle peur n'as-tu jamais confiée à personne ?"],
        ["What is the naughtiest thing you did as a child?", "Uşaqlıqda etdiyin ən dəcəl hərəkət nə olub?", "Çocukken yaptığın en yaramaz şey neydi?", "Какая самая шалость была у тебя в детстве?", "¿Cuál fue la mayor travesura que hiciste de niño?", "Was war der frechste Streich deiner Kindheit?", "Quelle est la plus grosse bêtise que tu as faite enfant ?"],
        ["When was the last time you cried, and why?", "Ən son nə vaxt ağlamısan və niyə?", "En son ne zaman ağladın ve neden?", "Когда ты плакал в последний раз и почему?", "¿Cuándo fue la última vez que lloraste y por qué?", "Wann hast du zuletzt geweint und warum?", "Quand as-tu pleuré pour la dernière fois, et pourquoi ?"],
        ["What is a talent of yours that few people know about?", "Gizli bir istedadın varmı? Nədir?", "Pek kimsenin bilmediği bir yeteneğin var mı?", "Есть ли у тебя скрытый талант? Какой?", "¿Tienes algún talento oculto? ¿Cuál?", "Hast du ein verstecktes Talent? Welches?", "As-tu un talent caché ? Lequel ?"],
        ["What decision do you regret the most?", "Ən çox peşman olduğun bir qərar hansıdır?", "En çok pişman olduğun karar hangisi?", "О каком решении ты жалеешь больше всего?", "¿Qué decisión es la que más lamentas?", "Welche Entscheidung bereust du am meisten?", "Quelle décision regrettes-tu le plus ?"],
        ["What was your first impression of the person next to you?", "Rəqibin haqqında ilk fikrin nə olub?", "Yanındaki kişi hakkındaki ilk izlenimin neydi?", "Какое у тебя было первое впечатление о соседе рядом?", "¿Cuál fue tu primera impresión de la persona a tu lado?", "Welchen ersten Eindruck hattest du von der Person neben dir?", "Quelle a été ta première impression de la personne à côté de toi ?"],
    ]
    static let friendDares: [[String]] = [
        ["Make chicken noises and walk like a chicken for 10 seconds.", "10 saniyə toyuq kimi səs çıxar və gəz.", "10 saniye tavuk gibi ses çıkar ve yürü.", "Десять секунд кудахчи и ходи как курица.", "Haz ruidos de gallina y camina como una gallina durante 10 segundos.", "Gackere und laufe 10 Sekunden lang wie ein Huhn.", "Fais le cri de la poule et marche comme une poule pendant 10 secondes."],
        ["Give each other player three sincere compliments.", "Rəqibinə 3 dənə səmimi kompliment de.", "Diğer oyunculara üç samimi iltifat et.", "Сделай каждому игроку три искренних комплимента.", "Dile tres cumplidos sinceros a cada jugador.", "Mach jedem Mitspieler drei ehrliche Komplimente.", "Fais trois compliments sincères à chaque joueur."],
        ["Sing the chorus of a song out loud.", "Bir mahnının nəqarətini yüksək səslə oxu.", "Bir şarkının nakaratını yüksek sesle söyle.", "Громко спой припев любой песни.", "Canta en voz alta el estribillo de una canción.", "Singe laut den Refrain eines Liedes.", "Chante à voix haute le refrain d'une chanson."],
        ["Jump 20 times on the spot.", "20 dəfə yerində tullan.", "Olduğun yerde 20 kez zıpla.", "Прыгни 20 раз на месте.", "Salta 20 veces en el sitio.", "Hüpfe 20 Mal auf der Stelle.", "Saute 20 fois sur place."],
        ["Speak with a fake foreign accent for one minute.", "1 dəqiqə ərzində ingilis aksenti ilə danış.", "Bir dakika boyunca yabancı bir aksanla konuş.", "Целую минуту говори с иностранным акцентом.", "Habla con un acento extranjero inventado durante un minuto.", "Sprich eine Minute lang mit einem erfundenen ausländischen Akzent.", "Parle pendant une minute avec un faux accent étranger."],
        ["Show the last photo in your gallery to everyone.", "Telefonundakı son şəkli hamıya göstər.", "Galerindeki son fotoğrafı herkese göster.", "Покажи всем последнее фото в галерее.", "Enséñale a todos la última foto de tu galería.", "Zeig allen das letzte Foto in deiner Galerie.", "Montre à tout le monde la dernière photo de ta galerie."],
        ["Do your worst dance for 15 seconds.", "Ən pis rəqsini 15 saniyə göstər.", "15 saniye boyunca en kötü dansını yap.", "Станцуй свой худший танец 15 секунд.", "Baila tu peor baile durante 15 segundos.", "Tanze 15 Sekunden lang deinen schlechtesten Tanz.", "Danse ta pire danse pendant 15 secondes."],
        ["Say the alphabet backwards from Z to A.", "Əlifbanı tərsinə Z-dən A-ya söylə.", "Alfabeyi Z'den A'ya tersten say.", "Назови алфавит задом наперёд.", "Di el abecedario al revés, de la Z a la A.", "Sage das Alphabet rückwärts von Z bis A auf.", "Récite l'alphabet à l'envers, de Z à A."],
    ]
    static let familyTruths: [[String]] = [
        ["What is your favourite cartoon and why?", "Ən sevdiyin cizgi filmi hansıdır və niyə?", "En sevdiğin çizgi film hangisi ve neden?", "Какой твой любимый мультфильм и почему?", "¿Cuál es tu dibujo animado favorito y por qué?", "Was ist dein Lieblingszeichentrickfilm und warum?", "Quel est ton dessin animé préféré et pourquoi ?"],
        ["What do you want to be when you grow up?", "Böyüyəndə nə olmaq istəyirsən?", "Büyüyünce ne olmak istiyorsun?", "Кем ты хочешь стать, когда вырастешь?", "¿Qué quieres ser cuando seas mayor?", "Was willst du werden, wenn du groß bist?", "Que veux-tu faire quand tu seras grand ?"],
        ["What is your happiest memory?", "Ən xoşbəxt xatirən hansıdır?", "En mutlu anın hangisi?", "Какое твоё самое счастливое воспоминание?", "¿Cuál es tu recuerdo más feliz?", "Was ist deine glücklichste Erinnerung?", "Quel est ton souvenir le plus heureux ?"],
        ["If you had a magic power for one day, what would you do?", "Bir günlük sehrli gücün olsaydı, nə edərdin?", "Bir günlüğüne sihirli bir gücün olsaydı ne yapardın?", "Если бы на один день у тебя появилась магическая сила, что бы ты сделал?", "Si tuvieras un poder mágico por un día, ¿qué harías?", "Was würdest du tun, wenn du einen Tag lang Zauberkräfte hättest?", "Si tu avais un pouvoir magique pendant un jour, que ferais-tu ?"],
        ["What is your favourite food?", "Ən çox sevdiyin yemək nədir?", "En sevdiğin yemek nedir?", "Какое твоё любимое блюдо?", "¿Cuál es tu comida favorita?", "Was ist dein Lieblingsessen?", "Quel est ton plat préféré ?"],
        ["Which country would you most like to visit?", "Səyahət etmək istədiyin ilk ölkə hansıdır?", "En çok hangi ülkeyi görmek istersin?", "В какую страну ты больше всего хочешь поехать?", "¿Qué país te gustaría visitar más?", "Welches Land würdest du am liebsten besuchen?", "Quel pays aimerais-tu visiter le plus ?"],
    ]
    static let familyDares: [[String]] = [
        ["Act like your favourite animal for 30 seconds.", "30 saniyə sevdiyin heyvan kimi davran.", "30 saniye boyunca en sevdiğin hayvan gibi davran.", "30 секунд веди себя как твоё любимое животное.", "Actúa como tu animal favorito durante 30 segundos.", "Verhalte dich 30 Sekunden lang wie dein Lieblingstier.", "Comporte-toi comme ton animal préféré pendant 30 secondes."],
        ["Sing the first line of a song.", "Bir mahnının ilk misrasını oxu.", "Bir şarkının ilk dizesini söyle.", "Спой первую строчку любой песни.", "Canta la primera línea de una canción.", "Singe die erste Zeile eines Liedes.", "Chante la première ligne d'une chanson."],
        ["Make a funny face for everyone.", "Hamıya gülməli bir üz ifadəsi göstər.", "Herkese komik bir yüz ifadesi yap.", "Скорчи всем смешную рожицу.", "Pon una cara graciosa para todos.", "Zieh für alle ein lustiges Gesicht.", "Fais une grimace drôle pour tout le monde."],
        ["Spin around 10 times and try to walk in a straight line.", "Yerində 10 dəfə fırlan və düz xətt üzrə yeriməyə çalış.", "10 kez dön ve düz bir çizgide yürümeye çalış.", "Покрутись 10 раз и попробуй пройти по прямой.", "Da 10 vueltas e intenta caminar en línea recta.", "Dreh dich 10 Mal und versuche, geradeaus zu gehen.", "Tourne 10 fois sur toi-même et essaie de marcher droit."],
        ["Count from 1 to 20 in a language you are learning.", "Öyrəndiyin dildə 1-dən 20-yə qədər say.", "Öğrendiğin dilde 1'den 20'ye kadar say.", "Сосчитай от 1 до 20 на языке, который ты учишь.", "Cuenta del 1 al 20 en el idioma que estás aprendiendo.", "Zähle von 1 bis 20 in der Sprache, die du lernst.", "Compte de 1 à 20 dans la langue que tu apprends."],
        ["Say a sentence in a whisper and let everyone repeat it.", "Bir cümləni pıçıltı ilə de, digərləri təkrarlasın.", "Bir cümleyi fısıltıyla söyle, herkes tekrar etsin.", "Скажи фразу шёпотом, пусть все повторят.", "Di una frase susurrando y que todos la repitan.", "Flüstere einen Satz und lass alle ihn wiederholen.", "Dis une phrase en chuchotant et fais-la répéter à tous."],
    ]

    static func tasks(kind: TaskKind, pack: TaskPack, custom: [TaskItem], lang: Lang) -> [String] {
        let rows: [[String]]
        switch (kind, pack) {
        case (.truth, .friends): rows = friendTruths
        case (.truth, .family): rows = familyTruths
        case (.truth, .all): rows = friendTruths + familyTruths
        case (.dare, .friends): rows = friendDares
        case (.dare, .family): rows = familyDares
        case (.dare, .all): rows = friendDares + familyDares
        }
        var list = rows.map { $0[lang.index] }
        list += custom.filter { $0.kind == kind }.map(\.text)
        return list
    }
}
