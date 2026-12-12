'use strict';
// Çalışan sunucuya karşı uçtan uca CRUD ve kural testi.
// Kullanım:  npm start   (bir terminalde)   →   npm run smoke   (diğer terminalde)
// Test kendi oluşturduğu kayıtları sonunda siler; mevcut örnek veriye dokunmaz.
const BASE = process.env.BASE_URL || 'http://localhost:3000';
let gecen = 0;
let kalan = 0;

async function istek(yontem, yol, govde) {
  const secenek = { method: yontem, headers: {} };
  if (govde !== undefined) {
    secenek.headers['Content-Type'] = 'application/json';
    secenek.body = JSON.stringify(govde);
  }
  const yanit = await fetch(BASE + '/api' + yol, secenek);
  const veri = await yanit.json().catch(() => ({}));
  return { durum: yanit.status, veri };
}

function kontrol(ad, kosul, ayrinti = '') {
  if (kosul) { gecen++; console.log('  GEÇTİ  ' + ad); }
  else { kalan++; console.log('  KALDI  ' + ad + (ayrinti ? '  → ' + ayrinti : '')); }
}

(async () => {
  const etiket = String(Date.now()).slice(-8);
  const olusanlar = [];                       // temizlik için (yol, id)
  const kayit = (yol, id) => olusanlar.unshift([yol, id]);
  const dakika = String(Math.floor(Math.random() * 59)).padStart(2, '0');
  const randevuZamani = `2031-03-15T10:${dakika}`;

  try {
    console.log('\n[0] Bağlantı');
    const saglik = await istek('GET', '/saglik');
    kontrol('Sunucu ve veritabanı bağlantısı', saglik.durum === 200, JSON.stringify(saglik.veri));
    if (saglik.durum !== 200) throw new Error('Veritabanına bağlanılamadı; .env ayarlarını kontrol edin.');
    const once = (await istek('GET', '/ozet')).veri;

    console.log('\n[1] EKLEME');
    const m = await istek('POST', '/musteri', { adSoyad: 'Test Müşteri ' + etiket, telefon: '0555 000 ' + etiket.slice(0, 4) });
    kontrol('Müşteri eklendi (201)', m.durum === 201 && m.veri.MusteriID > 0, JSON.stringify(m.veri));
    kayit('/musteri', m.veri.MusteriID);

    const d = await istek('POST', '/daire', { musteriId: m.veri.MusteriID, adres: 'Test Sok. No:1', ilce: 'Kadıköy', tesisatTuru: 'Bireysel', aboneNo: 'SMK-' + etiket, tesisatNo: 'SMT-' + etiket });
    kontrol('Tesisat birimi eklendi (201)', d.durum === 201 && d.veri.DaireID > 0, JSON.stringify(d.veri));
    kayit('/daire', d.veri.DaireID);

    const k = await istek('POST', '/kesif', { daireId: d.veri.DaireID, kesifTarihi: '2026-12-01', petekMetraji: '18,5', kombiTipi: 'Yoğuşmalı', kombiModeli: 'Model A 24 kW', tahminiIsBedeli: '30875', teklifDurumu: 'Teklif Verildi' });
    kontrol('Keşif eklendi (201)', k.durum === 201 && k.veri.KesifID > 0, JSON.stringify(k.veri));
    kontrol('Petek metrajı ondalık olarak kaydedildi (18,5)', Number(k.veri.PetekMetraji) === 18.5);
    kayit('/kesif', k.veri.KesifID);

    const r = await istek('POST', '/randevu', { daireId: d.veri.DaireID, randevuTuru: 'Keşif', randevuTarihSaat: randevuZamani, sonuc: 'Bekliyor' });
    kontrol('Randevu eklendi (201)', r.durum === 201 && r.veri.RandevuID > 0, JSON.stringify(r.veri));
    kayit('/randevu', r.veri.RandevuID);

    console.log('\n[2] LİSTELEME');
    const lm = await istek('GET', '/musteri?ara=' + encodeURIComponent('Test Müşteri ' + etiket));
    kontrol('Müşteri aramayla listelendi', lm.durum === 200 && lm.veri.some((x) => x.MusteriID === m.veri.MusteriID));
    const ld = await istek('GET', '/daire?musteriId=' + m.veri.MusteriID);
    kontrol('Tesisat birimi müşteriye göre listelendi', ld.veri.length === 1 && ld.veri[0].MusteriAdSoyad.includes(etiket));
    const lk = await istek('GET', '/kesif?daireId=' + d.veri.DaireID);
    kontrol('Keşif tesisat birimine göre listelendi', lk.veri.length === 1);
    const lr = await istek('GET', '/randevu?daireId=' + d.veri.DaireID + '&sonuc=Bekliyor');
    kontrol('Randevu sonuca göre listelendi', lr.veri.length === 1);
    const ozet = (await istek('GET', '/ozet')).veri;
    const sayi = (liste, ad) => liste.find((x) => x.Tablo === ad).Kayit;
    kontrol('Özet sayıları arttı (MUSTERI +1, RANDEVU +1)', sayi(ozet, 'MUSTERI') === sayi(once, 'MUSTERI') + 1 && sayi(ozet, 'RANDEVU') === sayi(once, 'RANDEVU') + 1);

    console.log('\n[3] GÜNCELLEME');
    const gm = await istek('PUT', '/musteri/' + m.veri.MusteriID, { adSoyad: 'Test Müşteri ' + etiket, telefon: '0555 999 99 99', kayitTarihi: String(m.veri.KayitTarihi).slice(0, 10) });
    kontrol('Müşteri telefonu güncellendi', gm.durum === 200 && gm.veri.Telefon === '0555 999 99 99', JSON.stringify(gm.veri));
    const gk = await istek('PUT', '/kesif/' + k.veri.KesifID, { daireId: d.veri.DaireID, kesifTarihi: '2026-12-01', petekMetraji: '18.5', kombiTipi: 'Yoğuşmalı', kombiModeli: 'Model A 24 kW', tahminiIsBedeli: '30875', teklifDurumu: 'Kabul Edildi' });
    kontrol('Keşif teklif durumu Kabul Edildi yapıldı', gk.durum === 200 && gk.veri.TeklifDurumu === 'Kabul Edildi', JSON.stringify(gk.veri));
    const gr = await istek('PUT', '/randevu/' + r.veri.RandevuID, { daireId: d.veri.DaireID, randevuTuru: 'Keşif', randevuTarihSaat: randevuZamani, sonuc: 'Yapıldı' });
    kontrol('Randevu sonucu Yapıldı yapıldı', gr.durum === 200 && gr.veri.Sonuc === 'Yapıldı', JSON.stringify(gr.veri));

    console.log('\n[4] KURAL VE HATA YÖNETİMİ');
    const t1 = await istek('POST', '/daire', { musteriId: m.veri.MusteriID, adres: 'Başka Sok.', tesisatTuru: 'Bireysel', aboneNo: 'SMK-' + etiket });
    kontrol('Tekrarlayan abone no reddedildi (409)', t1.durum === 409, t1.durum + ' ' + JSON.stringify(t1.veri));
    const t2 = await istek('POST', '/daire', { musteriId: m.veri.MusteriID, adres: 'Villa', tesisatTuru: 'Villa' });
    kontrol('Geçersiz tesisat türü reddedildi (400)', t2.durum === 400, t2.durum + ' ' + JSON.stringify(t2.veri));
    const t3 = await istek('POST', '/kesif', { daireId: d.veri.DaireID, kesifTarihi: '2026-12-02', petekMetraji: '-5', kombiTipi: 'Klasik', tahminiIsBedeli: '1000' });
    kontrol('Negatif petek metrajı reddedildi (400)', t3.durum === 400, t3.durum + ' ' + JSON.stringify(t3.veri));
    const t4 = await istek('POST', '/randevu', { daireId: d.veri.DaireID, randevuTuru: 'Keşif', randevuTarihSaat: randevuZamani, sonuc: 'Bekliyor' });
    const t4b = await istek('POST', '/randevu', { daireId: d.veri.DaireID, randevuTuru: 'Keşif', randevuTarihSaat: randevuZamani, sonuc: 'Bekliyor' });
    if (t4.durum === 201) kayit('/randevu', t4.veri.RandevuID);
    kontrol('Aynı tarih-saatte ikinci aktif randevu reddedildi (409)', t4b.durum === 409, t4b.durum + ' ' + JSON.stringify(t4b.veri));
    const t5 = await istek('POST', '/randevu', { daireId: d.veri.DaireID, randevuTuru: 'Gaz Açım', randevuTarihSaat: '2031-03-16T09:00' });
    kontrol('Projesiz Gaz Açım randevusu reddedildi (400)', t5.durum === 400, t5.durum + ' ' + JSON.stringify(t5.veri));
    const t6 = await istek('DELETE', '/musteri/' + m.veri.MusteriID);
    kontrol('Bağlı kaydı olan müşteri silinemedi (409)', t6.durum === 409, t6.durum + ' ' + JSON.stringify(t6.veri));
    const t7 = await istek('DELETE', '/kesif/999999999');
    kontrol('Olmayan kaydın silinmesi 404 döndü', t7.durum === 404, t7.durum + ' ' + JSON.stringify(t7.veri));
    const t8 = await istek('POST', '/musteri', { adSoyad: '', telefon: '0555 000 00 00' });
    kontrol('Boş ad soyad reddedildi (400)', t8.durum === 400, t8.durum + ' ' + JSON.stringify(t8.veri));
  } catch (hata) {
    kalan++;
    console.log('\nBeklenmeyen hata: ' + hata.message);
  } finally {
    console.log('\n[5] SİLME (test kayıtlarının temizliği)');
    for (const [yol, id] of olusanlar) {
      const s = await istek('DELETE', yol + '/' + id);
      kontrol(`${yol}/${id} silindi`, s.durum === 200, s.durum + ' ' + JSON.stringify(s.veri));
    }
    if (olusanlar.length) {
      const [yol, id] = olusanlar[olusanlar.length - 1];
      const kontrolIstegi = await istek('DELETE', yol + '/' + id);
      kontrol('Silinen kayıt tekrar silinemedi (404)', kontrolIstegi.durum === 404);
    }
  }

  console.log(`\nSonuç: ${gecen} geçti, ${kalan} kaldı.`);
  process.exit(kalan === 0 ? 0 : 1);
})();
