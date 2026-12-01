import Foundation

/// Bir hareketin çalıştırdığı kaslar ve yapılış ipuçları.
struct HareketBilgisi {
    let ana: [String]
    let yardimci: [String]
    let ipuclari: [String]
    var esAdlar: [String] = []
}

enum HareketKutuphanesi {
    static let kasGruplari = ["Göğüs", "Sırt", "Omuz", "Pazu", "Arka kol", "Ön bacak", "Arka bacak", "Kalça", "Baldır", "Karın"]

    /// Ad eşleştirmek için sadeleştirir ("Bench Press" → "bench press", "ı" → "i").
    static func anahtar(_ ad: String) -> String {
        ad.lowercased(with: Bicim.tr)
            .replacingOccurrences(of: "ı", with: "i")
            .replacingOccurrences(of: "i̇", with: "i")
            .trimmingCharacters(in: .whitespaces)
    }

    private static let esAdIndeksi: [String: String] = {
        var s: [String: String] = [:]
        for (k, v) in veri { for e in v.esAdlar { s[anahtar(e)] = k } }
        return s
    }()

    /// Ada göre bilgi (eş adlar ve kısmi eşleşme dahil).
    static func bilgi(_ ad: String) -> HareketBilgisi? {
        let k = anahtar(ad)
        if let b = veri[k] { return b }
        if let a = esAdIndeksi[k], let b = veri[a] { return b }
        guard k.count > 3 else { return nil }
        if let hit = veri.keys.sorted().first(where: { k.contains($0) || $0.contains(k) }) { return veri[hit] }
        return nil
    }

    /// Kütüphanedeki görünen ad ("bench press" → "Bench Press").
    static func gorunenAd(_ anahtar: String) -> String {
        anahtar.split(separator: " ").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }

    /// Kas adını gruba çevirir ("Üst göğüs" → "Göğüs").
    static func kasGrubu(_ kas: String) -> String? {
        let m = kas.lowercased(with: Bicim.tr)
        if m.contains("göğüs") { return "Göğüs" }
        if m.contains("omuz") || m.contains("rotator") { return "Omuz" }
        if m.contains("kanat") || m.contains("sırt") || m.contains("trapez") { return "Sırt" }
        if m.hasPrefix("bel") { return "Bel" }
        if m.contains("pazu") || m.contains("brachialis") { return "Pazu" }
        if m.contains("arka kol") { return "Arka kol" }
        if m.contains("ön kol") { return "Ön kol" }
        if m.contains("ön bacak") || m.contains("quadriceps") { return "Ön bacak" }
        if m.contains("arka bacak") { return "Arka bacak" }
        if m.contains("kalça") { return "Kalça" }
        if m.contains("iç bacak") { return "İç bacak" }
        if m.contains("baldır") { return "Baldır" }
        if m.contains("karın") { return "Karın" }
        return nil
    }

    private static func B(_ ana: [String], _ yardimci: [String], _ ipuclari: [String], _ esAdlar: [String] = []) -> HareketBilgisi {
        HareketBilgisi(ana: ana, yardimci: yardimci, ipuclari: ipuclari, esAdlar: esAdlar)
    }

    static let veri: [String: HareketBilgisi] = [
        "bench press": B(["Göğüs"], ["Ön omuz", "Arka kol"], ["Kürek kemiklerini geriye ve aşağı sıkıştır, sırtında hafif kavis olsun.", "Barı göğüs ucunun hizasına kontrollü indir, dirsekler gövdeye ~45°.", "Ayaklarını yere bas, barı göğsünden yukarı ve hafif geriye it."]),
        "incline dumbbell press": B(["Üst göğüs"], ["Ön omuz", "Arka kol"], ["Sehpayı 30–45° ayarla, dambılları omuz hizasında tut.", "Dirsekleri hafif içeride tutarak dambılları yukarı it, tepede birbirine yaklaştır.", "Göğsünde gerilme hissedene kadar yavaşça indir."]),
        "cable fly": B(["Göğüs"], ["Ön omuz"], ["Makaraları omuz üstüne al, bir adım öne çık, gövde hafif eğik.", "Dirsekler hafif bükülü sabit; kolları kucaklar gibi önde birleştir.", "Ortada göğsünü sık, kontrollü şekilde açılarak geri dön."], ["kablo fly", "cable crossover"]),
        "shoulder press": B(["Ön ve yan omuz"], ["Arka kol", "Trapez"], ["Dik otur, dambıllar kulak hizasında, avuç içi önde.", "Karnını sıkıp ağırlıkları başının üstüne it, tepede dirsekleri kilitleme.", "Kulak hizasına kadar kontrollü indir."], ["omuz press", "dumbbell shoulder press"]),
        "lateral raise": B(["Yan omuz"], ["Trapez", "Ön omuz"], ["Dik dur, dambıllar yanda, dirsekler hafif bükülü.", "Kolları yana omuz hizasına kadar kaldır; dirsek bilekten biraz yukarıda olsun.", "Savurmadan yavaşça indir; omuzlarını kulağa doğru kaldırma."], ["yan kaldırış", "yana açış"]),
        "triceps pushdown": B(["Arka kol"], [], ["Bara üstten tut, dirsekleri gövdenin yanına sabitle.", "Sadece ön kolu hareket ettirerek barı aşağı it, en altta arka kolu sık.", "Dirsekler yerinden oynamadan barı göğüs hizasına geri bırak."], ["pushdown"]),
        "overhead triceps ext.": B(["Arka kol (uzun baş)"], [], ["Makaraya sırtını dön, halatı başının arkasından tut, bir ayak önde.", "Dirsekler başının yanında sabit; kolları öne-yukarı doğru tam aç.", "Arka kolda gerilme hissedene kadar kontrollü geri bük."], ["cable overhead triceps", "overhead triceps extension"]),
        "cable crunch": B(["Karın"], ["Yan karın"], ["Halatı başının yanında tutup makaranın önünde diz çök.", "Kalçanı sabit tutarak gövdeni dirseklerin dizlere yaklaşacak şekilde kıvır.", "Karnı sıkarak yavaşça geri açıl; kollarla çekme."]),
        "lat pulldown": B(["Kanat (latissimus)"], ["Pazu", "Orta sırt", "Arka omuz"], ["Barı omuzdan geniş tut, göğsünü hafif yukarı çıkar.", "Barı dirsekleri aşağı-geri çekerek üst göğsüne indir; kürekleri sık.", "Kollar tam açılana kadar kontrollü bırak."], ["barfiks / lat pulldown", "lat çekiş"]),
        "barbell row": B(["Orta sırt", "Kanat"], ["Arka omuz", "Pazu", "Bel"], ["Dizler hafif bükülü, gövde 45° öne eğik, sırt düz.", "Barı karnının alt kısmına doğru çek, dirsekler gövdeye yakın.", "Tepede kürekleri sık, sırtını bükmeden kontrollü indir."], ["barlı row", "bent over row"]),
        "seated row": B(["Orta sırt", "Kanat"], ["Arka omuz", "Pazu"], ["Dik otur, dizler hafif bükülü, göğüs açık.", "Tutacağı karnına çek, kürek kemiklerini birbirine yaklaştır.", "Gövdeyi sallamadan kolları öne uzatarak geri bırak."], ["oturarak row", "cable row"]),
        "face pull": B(["Arka omuz"], ["Trapez", "Rotator manşet"], ["Halatı göz hizasındaki makaraya tak, iki ucundan tut.", "Halatı yüzüne doğru çek, elleri kulakların yanına ayır; dirsekler yüksekte.", "Tepede bir an tut, kontrollü bırak."]),
        "z bar scott curl": B(["Pazu"], ["Ön kol"], ["Kollarını Scott sehpasının yastığına tam yasla, Z barı eğik yerlerinden tut.", "Barı omuzlarına doğru kaldır, tepede pazuyu sık.", "Kollar neredeyse düzleşene kadar yavaşça indir; en altta savurma."], ["scott curl", "preacher curl"]),
        "incline dumbbell curl": B(["Pazu (uzun baş)"], ["Ön kol"], ["45° sehpaya yaslan, kollar aşağı sarksın, avuçlar önde.", "Dirsekleri sabit tutarak dambılları omza doğru kaldır.", "Pazuda gerilmeyi hissederek yavaşça indir."]),
        "hammer curl": B(["Brachialis", "Ön kol"], ["Pazu"], ["Dambılları avuç içleri birbirine bakacak şekilde tut.", "Dirsekler gövdeye yapışık, dambılları omza doğru kaldır.", "Bileği çevirmeden kontrollü indir."], ["hammer curl (ön kol)", "çekiç curl"]),
        "squat": B(["Ön bacak (quadriceps)", "Kalça"], ["Arka bacak", "Bel", "İç bacak"], ["Barı trapez üstüne al, ayaklar omuz genişliğinde, parmaklar hafif dışarı.", "Kalçayı geriye ve aşağı gönder, dizler parmak yönünde; sırt düz, göğüs açık.", "En az uyluk yere paralel olana kadar in, topuklardan iterek kalk."], ["çömelme", "back squat"]),
        "leg press": B(["Ön bacak", "Kalça"], ["Arka bacak"], ["Sırtın ve kalçan minderde, ayaklar platformda omuz genişliğinde.", "Dizler göğsüne yaklaşana kadar kontrollü indir; bel minderden kalkmasın.", "Topuklardan it, tepede dizleri tam kilitleme."]),
        "leg extension": B(["Ön bacak (quadriceps)"], [], ["Dizin makinenin dönme noktasıyla hizalı otur, ped ayak bileği üstünde.", "Bacaklarını tam aç, tepede ön bacağı bir an sık.", "Ağırlığı düşürmeden yavaşça indir."]),
        "romanian deadlift": B(["Arka bacak", "Kalça"], ["Bel", "Trapez"], ["Barı kalça önünde tut, dizler hafif bükülü ve sabit.", "Kalçayı geriye iterek gövdeni öne eğ, bar bacaklarına yakın kaysın; sırt düz.", "Arka bacakta gerilme hissedince kalçayı öne sürerek doğrul."], ["rdl"]),
        "leg curl": B(["Arka bacak"], ["Baldır"], ["Yüzüstü uzan, ped ayak bileğinin hemen üstünde, dizler makinenin ucunda.", "Kalçayı yastıktan kaldırmadan topukları kalçana doğru çek.", "Tepede sık, kontrollü şekilde indir."], ["lying leg curl"]),
        "seated leg curl": B(["Arka bacak"], ["Baldır"], ["Otur, üst pedi uyluklarına sabitle, alt ped bileğin arkasında.", "Bacaklarını aşağı-geri doğru bük, en altta sık.", "Ağırlığı kontrol ederek bacakları geri aç."]),
        "calf raise": B(["Baldır"], [], ["Ayak uçların basamakta, topuklar boşta, dizler düz.", "Topuklarını olabildiğince yukarı kaldır, tepede 1 saniye tut.", "Topukları basamağın altına kadar yavaşça indirip tam esnet."], ["baldır kaldırma"]),
        "hanging leg raise": B(["Alt karın"], ["Kalça fleksörleri", "Yan karın"], ["Bara asıl, gövdeni sallanmayacak şekilde sabitle.", "Bacaklarını (ya da dizlerini) kalçanı hafif öne kıvırarak yukarı kaldır.", "Kontrollü indir; savurarak tekrar yapma."], ["asılı bacak kaldırma"]),
        "chest press makine": B(["Göğüs"], ["Ön omuz", "Arka kol"], ["Tutacaklar göğüs ortası hizasında olacak şekilde koltuğu ayarla.", "Sırtın yaslı, tutacakları öne it; dirsekleri tam kilitleme.", "Göğüste gerilme hissedene kadar yavaşça geri gel."], ["chest press"]),
        "rear delt fly": B(["Arka omuz"], ["Orta sırt", "Trapez"], ["Öne eğil ya da makinede göğsünü pede yasla, dirsekler hafif bükülü.", "Kolları yana açarak kürekleri hafifçe sık; hareketi omuz arkasıyla yap.", "Kontrollü şekilde başlangıca dön."], ["reverse fly"]),
        "rope pushdown": B(["Arka kol"], [], ["Halatı tut, dirsekler gövdenin yanında sabit.", "Halatı aşağı itip en altta uçları iki yana ayır, arka kolu sık.", "Dirsekleri oynatmadan kontrollü yukarı bırak."], ["halat pushdown"]),
        "z bar skull crusher": B(["Arka kol"], [], ["Düz sehpada sırtüstü yat, Z barı kollar dik olacak şekilde tut.", "Sadece dirsekleri bükerek barı alnına/başının arkasına doğru indir.", "Dirsekleri açmadan barı tekrar yukarı it."], ["skull crusher"]),
        "dumbbell curl": B(["Pazu"], ["Ön kol"], ["Dik dur, dambıllar yanda, avuç içi önde.", "Dirsekleri sabit tutarak dambılları omuza doğru kaldır.", "Gövdeyi sallamadan yavaşça indir."], ["dambıl curl", "biceps curl"]),
        "hack squat": B(["Ön bacak"], ["Kalça", "Arka bacak"], ["Sırtını ve omuzlarını pedlere yasla, ayaklar platformda omuz genişliğinde.", "Dizler parmak yönünde olacak şekilde derin in.", "Topuklardan iterek kalk, tepede dizleri kilitleme."]),
        "cable curl": B(["Pazu"], ["Ön kol"], ["Alt makaraya düz ya da Z bar tak, dirsekler gövdeye yakın.", "Barı omuza doğru kaldır, tepede pazuyu sık.", "Kablonun gerginliğini koruyarak yavaşça indir."]),
        "plank": B(["Karın"], ["Yan karın", "Bel", "Omuz"], ["Dirsekler omuzların altında, vücut baştan topuğa düz bir çizgi.", "Karnını ve kalçanı sık, belini çökertme ya da kalçanı kaldırma.", "Normal nefes alarak süre boyunca pozisyonu koru."]),
        "pec deck": B(["Göğüs"], ["Ön omuz"], ["Sırtını pede yasla, kolların göğüs hizasında, dirsekler hafif bükülü.", "Kolları önde birleştir, ortada göğsünü 1 saniye sık.", "Göğüste gerilme hissedene kadar yavaşça aç."], ["butterfly", "kelebek", "pec fly", "makine fly"]),
        "dips": B(["Alt göğüs", "Arka kol"], ["Ön omuz"], ["Paralel barda kollar düz başla, gövde hafif öne eğik.", "Omuz dirsek hizasına gelene kadar in, dirsekler hafif dışarı.", "Avuçlardan iterek yukarı çık, tepede kilitleme."], ["dip", "paralel bar", "göğüs dips"]),
        "triceps dips": B(["Arka kol"], ["Göğüs", "Ön omuz"], ["Gövdeni dik tut, dirsekler geriye baksın.", "Dirsekler 90°'ye gelene kadar in.", "Arka kolu sıkarak yukarı it."], ["dik dips"]),
        "bench dips": B(["Arka kol"], ["Göğüs", "Ön omuz"], ["Ellerini sehpanın kenarına koy, bacaklar önde.", "Dirsekleri geriye bükerek kalçanı aşağı indir.", "Avuçlardan iterek kolları düzleştir."], ["sehpa dips"]),
        "push up": B(["Göğüs"], ["Arka kol", "Ön omuz", "Karın"], ["Eller omuzdan biraz geniş, vücut baştan topuğa düz.", "Göğsün yere yaklaşana kadar in, dirsekler ~45°.", "Karnını sıkı tutarak yukarı it."], ["şınav", "pushup", "push-up"]),
        "deadlift": B(["Arka bacak", "Kalça", "Bel"], ["Ön bacak", "Trapez", "Ön kol"], ["Bar ayak ortasının üstünde, kalça geride, sırt düz, göğüs açık.", "Bacaklarla yeri iterek barı bacaklarına yakın kaldır.", "Tepede kalçayı öne sür, sırtı yuvarlamadan kontrollü indir."], ["ölü kaldırış", "barbell deadlift"]),
        "dumbbell lunge": B(["Ön bacak", "Kalça"], ["Arka bacak", "Baldır"], ["Dambıllar yanda, dik dur.", "Bir adım öne at, arka diz yere yaklaşana kadar in.", "Öndeki topuktan iterek başlangıca dön, bacak değiştir."], ["lunge", "hamle", "dambıl lunge"]),
        "walking lunge": B(["Ön bacak", "Kalça"], ["Arka bacak"], ["Barı sırtına al ya da dambıl tut.", "Öne adım atıp in, sonra arka ayağı öne alarak yürümeye devam et.", "Gövde dik, ön diz parmak hizasında."], ["yürüyerek lunge"]),
        "bulgarian split squat": B(["Ön bacak", "Kalça"], ["Arka bacak"], ["Arka ayağını sehpaya koy, ön ayak bir adım ileride.", "Ön diz parmak yönünde olacak şekilde dikine in.", "Ön topuktan iterek kalk."], ["bulgarian", "split squat", "bulgar"]),
        "hip thrust": B(["Kalça"], ["Arka bacak"], ["Sırtının üstünü sehpaya yasla, bar kalça kıvrımında.", "Topuklardan iterek kalçayı gövde düz olana kadar kaldır.", "Tepede kalçayı sık, kontrollü indir."], ["kalça itme", "glute bridge"]),
        "arnold press": B(["Ön ve yan omuz"], ["Arka kol"], ["Dambıllar göğüs önünde, avuç içi sana dönük.", "Yukarı iterken bileklerini dışa çevir.", "İnerken ters çevirerek başlangıca dön."], ["arnold"]),
        "front raise": B(["Ön omuz"], ["Göğüs"], ["Dambıllar uyluk önünde, dirsekler hafif bükülü.", "Kolları öne omuz hizasına kadar kaldır.", "Savurmadan yavaşça indir."], ["önden kaldırış", "ön omuz kaldırış"]),
        "dumbbell shrug": B(["Trapez"], [], ["Dambıllar yanda, kollar düz.", "Omuzlarını kulaklarına doğru dikine kaldır, tepede sık.", "Kontrollü indir, omuzları çevirme."], ["shrug", "silkme", "dambıl shrug"]),
        "barbell shrug": B(["Trapez"], [], ["Barı kalça önünde tut.", "Omuzları dikine yukarı kaldır.", "Tepede bekle, yavaşça indir."], ["barlı shrug"]),
        "upright row": B(["Yan omuz", "Trapez"], ["Pazu"], ["Barı omuz genişliğinde tut.", "Dirsekleri önde yukarı kaldırarak barı göğüs hizasına çek.", "Dirsek omuzdan yükseğe çıkmasın, yavaşça indir."], ["dik kürek", "çeneye çekiş"]),
        "t-bar row": B(["Orta sırt", "Kanat"], ["Arka omuz", "Pazu"], ["Gövde öne eğik, sırt düz, dizler hafif bükülü.", "Tutacağı göğsüne doğru çek, kürekleri sık.", "Sırtı yuvarlamadan kollar açılana kadar bırak."], ["t bar", "tbar"]),
        "one arm dumbbell row": B(["Kanat", "Orta sırt"], ["Arka omuz", "Pazu"], ["Bir diz ve el sehpada, sırt düz.", "Dambılı kalçana doğru çek, dirsek gövdeye yakın.", "Kanatta gerilme hissedecek kadar indir."], ["tek kol row", "dambıl row", "tek kol kürek"]),
        "chin up": B(["Kanat", "Pazu"], ["Orta sırt"], ["Bara avuç içleri sana dönük, omuz genişliğinde tut.", "Çenen barı geçene kadar çek.", "Kollar tam açılana kadar yavaş in."], ["chin-up", "ters barfiks"]),
        "pull up": B(["Kanat"], ["Pazu", "Orta sırt"], ["Bara omuzdan geniş, avuçlar önde tut.", "Göğsünü bara doğru çek, dirsekleri aşağı indir.", "Sallanmadan tam aşağı in."], ["barfiks", "pullup", "pull-up"]),
        "close grip bench press": B(["Arka kol"], ["Göğüs", "Ön omuz"], ["Barı omuz genişliğinde tut.", "Dirsekleri gövdeye yakın tutarak alt göğse indir.", "Arka kolla iterek kaldır."], ["dar tutuş bench", "close grip"]),
        "decline bench press": B(["Alt göğüs"], ["Arka kol", "Ön omuz"], ["Baş aşağı eğimli sehpada ayakları sabitle.", "Barı alt göğsüne kontrollü indir.", "Yukarı it, tepede kilitleme."], ["decline", "decline press"]),
        "dumbbell bench press": B(["Göğüs"], ["Ön omuz", "Arka kol"], ["Düz sehpada dambıllar göğüs yanında.", "Yukarı ve hafif içe doğru it.", "Göğüste gerilme hissedene kadar indir."], ["dambıl bench", "dumbbell press"]),
        "incline bench press": B(["Üst göğüs"], ["Ön omuz", "Arka kol"], ["Sehpa 30–45°, bar orta tutuş.", "Barı üst göğsüne indir.", "Göğüsten yukarı it."], ["incline barbell", "eğimli bench", "incline bar"]),
        "dumbbell fly": B(["Göğüs"], ["Ön omuz"], ["Düz sehpada dambıllar yukarıda, dirsekler hafif bükülü.", "Kolları yana açarak göğüste gerilme hissedene kadar indir.", "Kucaklar gibi yukarı topla."], ["dambıl fly", "flyes"]),
        "concentration curl": B(["Pazu"], [], ["Otur, dirseğini uyluğunun iç kısmına yasla.", "Dambılı omzuna doğru kaldır, tepede sık.", "Yavaşça tam aç."], ["konsantrasyon curl"]),
        "barbell curl": B(["Pazu"], ["Ön kol"], ["Barı omuz genişliğinde, avuçlar önde tut.", "Dirsekleri sabit tutarak omza kaldır.", "Gövdeyi sallamadan indir."], ["barlı curl", "düz bar curl"]),
        "triceps kickback": B(["Arka kol"], [], ["Öne eğil, üst kol gövdeye paralel.", "Ön kolu geriye düzleştir, tepede sık.", "Üst kolu oynatmadan geri bük."], ["kickback", "tricep kickback"]),
        "goblet squat": B(["Ön bacak", "Kalça"], ["Karın"], ["Dambılı göğsünün önünde dikey tut.", "Gövde dik, dirsekler dizlerin arasına gelene kadar in.", "Topuklardan iterek kalk."], ["goblet"]),
        "seated calf raise": B(["Baldır (soleus)"], [], ["Pedi dizlerinin üstüne yerleştir, ayak uçları basamakta.", "Topukları olabildiğince kaldır.", "Tam esneterek yavaş indir."], ["oturarak baldır"]),
        "russian twist": B(["Yan karın"], ["Karın"], ["Otur, gövde hafif geride, ayaklar yerde ya da havada.", "Ağırlığı iki yana döndürerek gövdeni çevir.", "Hareketi karınla yap, kollarla değil."], ["rus twist"]),
        "crunch": B(["Karın"], [], ["Sırtüstü yat, dizler bükülü.", "Omuzlarını yerden kaldırıp karnını sık.", "Boynu çekmeden yavaşça in."], ["mekik", "crunches"]),
        "ab wheel": B(["Karın"], ["Omuz", "Bel"], ["Dizlerin üstünde tekerleği tut.", "Belini çökertmeden tekerleği öne yuvarla.", "Karnını sıkarak geri çek."], ["ab roller", "tekerlek"]),
        "lying leg raise": B(["Alt karın"], ["Kalça fleksörleri"], ["Sehpada sırtüstü yat, sehpayı tut.", "Bacakları düz şekilde yukarı kaldır.", "Beli kaldırmadan yavaşça indir."], ["yatarak bacak kaldırma", "leg raise"]),
        "good morning": B(["Arka bacak"], ["Bel", "Kalça"], ["Barı sırtına al, dizler hafif bükülü.", "Kalçayı geriye iterek gövdeni öne eğ, sırt düz.", "Kalçayı öne sürerek doğrul."], ["günaydın"]),
        "back extension": B(["Bel"], ["Kalça", "Arka bacak"], ["Kalça pedin ucunda, ayaklar sabit.", "Gövdeni aşağı indir, sonra düz çizgiye kadar kaldır.", "Tepede belini fazla bükme."], ["hyperextension", "bel ekstansiyonu", "sırt ekstansiyonu"]),
        "straight arm pulldown": B(["Kanat"], ["Arka kol"], ["Makaraya karşı dur, kollar düz ve önde.", "Barı düz kollarla uyluklarına doğru çek.", "Kanatta gerilme hissederek yukarı bırak."], ["düz kol pulldown", "pullover"]),
        "machine shoulder press": B(["Ön ve yan omuz"], ["Arka kol"], ["Tutacaklar omuz hizasında olacak şekilde otur.", "Yukarı it, dirsekleri kilitleme.", "Kontrollü indir."], ["makine omuz press", "omuz makinesi"]),
        "military press": B(["Ön omuz"], ["Yan omuz", "Arka kol", "Karın"], ["Ayakta bar üst göğüste, karın ve kalça sıkı.", "Barı başının üstüne düz it, başını hafif geri çek.", "Kontrollü üst göğse indir."], ["overhead press", "ohp", "askeri press"]),
        "smith machine squat": B(["Ön bacak", "Kalça"], ["Arka bacak"], ["Barı omuzlarına al, ayaklar hafif önde.", "Uyluk paralel olana kadar in.", "Topuklardan iterek kalk."], ["smith squat"]),
        "smith machine bench press": B(["Göğüs"], ["Ön omuz", "Arka kol"], ["Bar göğüs ortası hizasında olacak şekilde yat.", "Barı göğsüne indir.", "Yukarı it."], ["smith bench"]),
        "hip adduction": B(["İç bacak"], [], ["Makinede pedler dizlerin iç tarafında.", "Bacakları içe doğru kapat.", "Kontrollü şekilde aç."], ["adduction", "iç bacak makinesi", "adductor"]),
        "hip abduction": B(["Kalça dışı"], [], ["Pedler dizlerin dış tarafında.", "Bacakları dışa doğru aç.", "Yavaşça kapat."], ["abduction", "dış bacak makinesi", "abductor"]),
        "glute kickback": B(["Kalça"], ["Arka bacak"], ["Dört ayak pozisyonuna geç.", "Bir bacağı arkaya ve yukarı it, kalçayı sık.", "Kontrollü geri getir."], ["kalça kickback", "kickback kalça"]),
        "wrist curl": B(["Ön kol"], [], ["Ön kolların sehpada, bilekler kenardan dışarıda.", "Barı sadece bileklerle yukarı kıvır.", "Yavaşça indir."], ["bilek curl", "ön kol curl"]),
        "cable lateral raise": B(["Yan omuz"], [], ["Alt makarayı karşı elle tut.", "Kolu yana omuz hizasına kaldır.", "Gerginliği koruyarak indir."], ["kablo yan kaldırış"])
    ]
}
