# Sürüm çıkarma

Her sürümde (beta ya da normal) aynı adımlar. Etiket `v*` olunca CI
(`.github/workflows/packages.yml`) paketleri derler ve GitHub sürümünü açar;
adında `-` olan etiket (`v0.1.0-beta.12`) ön sürüm, olmayan (`v1.0.0`)
normal sürüm olur.

## 1. Hazırlık

- [ ] `main` temiz; bütün testler geçiyor:
  - `cd packages/inken_core && dart test`
  - `cd packages/inken_pdf && flutter test`
  - `cd apps/inken && flutter test`
  - `cd apps/inken && flutter test integration_test -d linux` (yerelde;
    `android_saf`, `content_uri`, `showcase`, `store_shots` hariç)
- [ ] Her pakette `dart analyze` / `flutter analyze` temiz.
- [ ] Arayüz değiştiyse tasarım sistemi notu ve Başlarken kılavuzu
  (`docs/baslarken/build.sh`) güncel.

## 2. Sürüm numarası ve notlar

- [ ] `apps/inken/pubspec.yaml`: `version: X.Y.Z+N`; `N` her sürümde bir
  artar (Android versionCode, Windows ve paket sürümleri buradan).
- [ ] Sürüm notu: `packaging/release-notes/<etiket>.md` (önceki notun
  düzeniyle: Yenilikler, Düzeltmeler, Not, Kurulum). Kullanıcının
  diliyle, kısa.
- [ ] Değişiklik günlüğü: `python3 packaging/changelog.py --next <etiket>`
  → `CHANGELOG.md`.

## 3. Yayın

```
git add apps/inken/pubspec.yaml packaging/release-notes/<etiket>.md CHANGELOG.md
git commit -m "Inken PDF <sürüm>"
git tag <etiket>
git push origin main <etiket>
```

- [ ] Actions'ta "Paketler" ve "Testler" başarılı; sürüm sayfasında dosyalar
  var (Windows kurulum + taşınabilir, .deb, .pkg.tar.zst, iki APK).
- [ ] Paketleri yerele indir: `packaging/releases.sh <çalıştırma-no>`.

## 4. Mağazalar

- [ ] **Microsoft Store:** `windows/InkenPDF-Store-<msix>.msix` yeni gönderim
  olarak (Packages; eski paket kendiliğinden düşer). Sürüm eşlemesi
  `(major+1).minor.build.0`: `0.1.0+12` → `1.1.12.0`, `1.0.0+13` →
  `2.0.13.0` (büyüdüğü için kabul edilir). Restricted capabilities →
  `runFullTrust` gerekçesi `packaging/windows/README.md`'de. "What's new"
  alanına sürüm notunun Yenilikler'i.
- [ ] **Google Play:** `android/InkenPDF-<sürüm>.aab` (kapalı test ya da
  üretim kanalı); sürüm notu en çok 500 karakter.

## v1.0 öncesi ek kapılar

Normal sürüm (`v1.0.0`) bunlar tamamlanmadan çıkmaz:

- [ ] Google Play kapalı testi: en az 12 testçi, 14 gün (yeni kişisel
  hesap şartı); sonra üretime başvuru.
- [x] Elle denemeler (24 Kasım 2026, beta.12): bölge yakala → başka uygulamaya yapıştır (Linux X11 /
  Wayland, Windows, Android); Android paylaşma sayfası; dışa aktarılan PDF
  Adobe Reader'da; Windows'ta yazdırma.
- [x] Gerçek bir derste baştan sona kullanım (24 Kasım 2026).
- [ ] Özellik dondurma: son betadan sonra yalnızca hata düzeltmesi.
- [ ] Mağazalarda İngilizce ekran görüntüleri ve İngilizce görsel takımı.
- [ ] Sürüm notunda betalardan bu yana gelenlerin özeti; README'deki
  "Deneme sürümü" uyarısı ve Hakkında'daki "Deneme sürümüdür" metni
  gözden geçirilir.
