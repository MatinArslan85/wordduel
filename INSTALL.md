# WordDuel — öz iPhone-una yüklə (pulsuz Apple ID ilə)

Lazım olanlar: **Mac**, **Xcode** (App Store-dan, pulsuz), **iPhone** + USB kabel, **Apple ID** (pulsuz kifayətdir).

## 1. Layihəni götür
Repo private olduğu üçün əvvəl GitHub dəvətini qəbul et (e-poçta gələn "collaborator" dəvəti), sonra:
```
git clone https://github.com/MatinArslan85/wordduel.git
cd wordduel
```
(Git yoxdursa: GitHub səhifəsində **Code ▸ Download ZIP**, sonra aç.)

## 2. Skripti işə sal (bir dəfə)
Terminalda layihə qovluğunda, adını yaz (yalnız hərf/rəqəm):
```
./scripts/setup_my_build.sh rufat
```
Bu, tətbiqə **sənə məxsus unikal identifikatorlar** verir (müəllifin Apple hesabına aid olanları əvəz edir).
Debug quraşdırmanda Premium həmişə açıq olur. Adi versiya istəyirsənsə sonuna `--standard` əlavə et.

## 3. Xcode-da
1. `ios/SozDuel.xcodeproj` faylını iki dəfə kliklə.
2. Xcode ▸ **Settings ▸ Accounts** ▸ **+** ▸ Apple ID-ni əlavə et.
3. Solda mavi **SozDuel** layihəsi ▸ **Signing & Capabilities**. **Hər iki target üçün** (`SozDuel` və `SozDuelWidgets`) *Automatically manage signing* işarəli olsun və **Team** olaraq `Adın (Personal Team)` seç.
4. iPhone-u Mac-ə qoş, "Bu kompüterə güvən" de. Telefonda **Ayarlar ▸ Məxfilik və Təhlükəsizlik ▸ Developer Mode** aç (telefon yenidən başlayacaq).
5. Xcode-un yuxarısında cihaz olaraq **öz iPhone-unu** seç, **⌘R** bas.
6. İlk açılışda "Untrusted Developer" çıxsa: **Ayarlar ▸ Ümumi ▸ VPN və Cihaz İdarəetməsi ▸ Apple ID-n ▸ Güvən**.

## Bilməli olduqların
* Pulsuz hesabla tətbiq **7 gündən sonra** açılmır: telefonu qoşub yenidən **⌘R** bas (məlumatın silinmir).
* Eyni anda ən çox 3 tətbiq yüklənə bilər.
* "Bundle identifier is not available" çıxsa, skripti başqa adla yenidən işlət (`git checkout .` ilə qaytar).
* Onlayn duel və liqa hamı ilə eyni serveri istifadə edir (internet lazımdır).
* Apple/Google ilə giriş və abunə alışı bu quraşdırmada işləmir; istifadəçi adı/e-poçt ilə qeydiyyat işləyir.

---
**English (short):** install Xcode, accept the repo invite, clone, run `./scripts/setup_my_build.sh yourname`, open
`ios/SozDuel.xcodeproj`, choose your Personal Team for both targets, plug in your iPhone (enable Developer Mode), pick it as the
destination and press ⌘R. Free-account builds expire after 7 days (just run again).
