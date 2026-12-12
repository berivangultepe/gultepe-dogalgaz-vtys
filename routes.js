'use strict';
// REST uç noktaları: MUSTERI, DAIRE, KESIF, RANDEVU için ekleme, listeleme, güncelleme, silme.
const express = require('express');
const db = require('./db');
const { GirisHatasi, BulunamadiHatasi, hataYanit } = require('./errors');

const router = express.Router();
const sarmala = (fn) => (req, res) => fn(req, res).catch((err) => hataYanit(res, err));

// Not: Yeni kimlik OUTPUT INSERTED yerine SCOPE_IDENTITY() ile alınır; çünkü 11. Hafta'da tablolara
// trigger eklenecek ve trigger'lı tablolarda INTO'suz OUTPUT kullanılamaz.

// ---------------------------------------------------------------- doğrulama
const TESISAT_TURLERI = ['Bireysel', 'Bina Kolon', 'Ticari'];
const KOMBI_TIPLERI = ['Yoğuşmalı', 'Klasik', 'Yok'];
const TEKLIF_DURUMLARI = ['Teklif Verildi', 'Kabul Edildi', 'Reddedildi'];
const RANDEVU_TURLERI = ['Keşif', 'Gaz Açım'];
const RANDEVU_SONUCLARI = ['Bekliyor', 'Yapıldı', 'Ertelendi', 'İptal'];

function metin(v) {
  if (v === undefined || v === null) return null;
  const s = String(v).trim();
  return s === '' ? null : s;
}
function zorunluMetin(v, ad) {
  const s = metin(v);
  if (!s) throw new GirisHatasi(`${ad} zorunludur.`);
  return s;
}
function tamsayi(v, ad, zorunlu = true) {
  const s = metin(v);
  if (s === null) {
    if (zorunlu) throw new GirisHatasi(`${ad} zorunludur.`);
    return null;
  }
  if (!/^\d+$/.test(s)) throw new GirisHatasi(`${ad} geçerli bir sayı olmalıdır.`);
  return parseInt(s, 10);
}
function pozitifSayi(v, ad) {
  const s = metin(v);
  if (s === null) throw new GirisHatasi(`${ad} zorunludur.`);
  const n = Number(s.replace(',', '.'));
  if (!Number.isFinite(n)) throw new GirisHatasi(`${ad} geçerli bir sayı olmalıdır.`);
  if (n < 0) throw new GirisHatasi(`${ad} negatif olamaz.`);
  return n;
}
function tarih(v, ad, zorunlu = true) {
  const s = metin(v);
  if (s === null) {
    if (zorunlu) throw new GirisHatasi(`${ad} zorunludur.`);
    return null;
  }
  const d = new Date(s + 'T00:00:00Z');
  if (!/^\d{4}-\d{2}-\d{2}$/.test(s) || Number.isNaN(d.getTime()) || d.toISOString().slice(0, 10) !== s) {
    throw new GirisHatasi(`${ad} geçerli bir tarih olmalıdır (YYYY-AA-GG).`);
  }
  return s;
}
function tarihSaat(v, ad) {
  const s = zorunluMetin(v, ad);
  const m = /^(\d{4}-\d{2}-\d{2})[T ](\d{2}):(\d{2})(?::(\d{2}))?$/.exec(s);
  if (!m) throw new GirisHatasi(`${ad} geçerli bir tarih ve saat olmalıdır.`);
  tarih(m[1], ad);
  if (Number(m[2]) > 23 || Number(m[3]) > 59) throw new GirisHatasi(`${ad} geçerli bir saat içermelidir.`);
  return `${m[1]} ${m[2]}:${m[3]}:${m[4] || '00'}`;
}
function secenek(v, liste, ad, varsayilan) {
  const s = metin(v) || varsayilan;
  if (!s) throw new GirisHatasi(`${ad} zorunludur.`);
  if (!liste.includes(s)) throw new GirisHatasi(`${ad} şunlardan biri olmalıdır: ${liste.join(', ')}.`);
  return s;
}
function kimlik(req) {
  if (!/^\d+$/.test(req.params.id)) throw new GirisHatasi('Geçersiz kayıt numarası.');
  return parseInt(req.params.id, 10);
}
const bugun = () => new Date().toISOString().slice(0, 10);

function kosullar(parcalar) {
  return parcalar.length ? ' WHERE ' + parcalar.join(' AND ') : '';
}

// ---------------------------------------------------------------- özet
router.get('/ozet', sarmala(async (req, res) => {
  const { rows } = await db.run(
    `SELECT 'MUSTERI' AS Tablo, COUNT(*) AS Kayit FROM MUSTERI
     UNION ALL SELECT 'DAIRE', COUNT(*) FROM DAIRE
     UNION ALL SELECT 'KESIF', COUNT(*) FROM KESIF
     UNION ALL SELECT 'PROJE_DOSYASI', COUNT(*) FROM PROJE_DOSYASI
     UNION ALL SELECT 'RANDEVU', COUNT(*) FROM RANDEVU
     UNION ALL SELECT 'PROJE_REVIZYON_LOG', COUNT(*) FROM PROJE_REVIZYON_LOG`);
  res.json(rows);
}));

// ---------------------------------------------------------------- MUSTERI
const MUSTERI_SECIM = 'SELECT MusteriID, AdSoyad, Telefon, KayitTarihi FROM MUSTERI';

async function musteriGetir(id) {
  const { rows } = await db.run(MUSTERI_SECIM + ' WHERE MusteriID = @id', { id });
  if (!rows.length) throw new BulunamadiHatasi('Müşteri bulunamadı.');
  return rows[0];
}

router.get('/musteri', sarmala(async (req, res) => {
  const k = [], p = {};
  const ara = metin(req.query.ara);
  if (ara) { k.push('(AdSoyad LIKE @ara OR Telefon LIKE @ara)'); p.ara = `%${ara}%`; }
  const { rows } = await db.run(MUSTERI_SECIM + kosullar(k) + ' ORDER BY MusteriID DESC', p);
  res.json(rows);
}));

router.post('/musteri', sarmala(async (req, res) => {
  const b = req.body || {};
  const p = {
    adSoyad: zorunluMetin(b.adSoyad, 'Ad soyad'),
    telefon: zorunluMetin(b.telefon, 'Telefon'),
    kayitTarihi: tarih(b.kayitTarihi, 'Kayıt tarihi', false) || bugun()
  };
  const { rows } = await db.run(
    `INSERT INTO MUSTERI (AdSoyad, Telefon, KayitTarihi)
     VALUES (@adSoyad, @telefon, @kayitTarihi);
     SELECT CAST(SCOPE_IDENTITY() AS INT) AS Id;`, p);
  res.status(201).json(await musteriGetir(rows[0].Id));
}));

router.put('/musteri/:id', sarmala(async (req, res) => {
  const id = kimlik(req);
  const b = req.body || {};
  const p = {
    id,
    adSoyad: zorunluMetin(b.adSoyad, 'Ad soyad'),
    telefon: zorunluMetin(b.telefon, 'Telefon'),
    kayitTarihi: tarih(b.kayitTarihi, 'Kayıt tarihi')
  };
  const { count } = await db.run(
    'UPDATE MUSTERI SET AdSoyad = @adSoyad, Telefon = @telefon, KayitTarihi = @kayitTarihi WHERE MusteriID = @id', p);
  if (!count) throw new BulunamadiHatasi('Müşteri bulunamadı.');
  res.json(await musteriGetir(id));
}));

router.delete('/musteri/:id', sarmala(async (req, res) => {
  const { count } = await db.run('DELETE FROM MUSTERI WHERE MusteriID = @id', { id: kimlik(req) });
  if (!count) throw new BulunamadiHatasi('Müşteri bulunamadı.');
  res.json({ mesaj: 'Müşteri silindi.' });
}));

// ---------------------------------------------------------------- DAIRE (tesisat birimi)
const DAIRE_SECIM =
  `SELECT d.DaireID, d.MusteriID, m.AdSoyad AS MusteriAdSoyad, d.Adres, d.Ilce, d.TesisatTuru, d.AboneNo, d.TesisatNo
   FROM DAIRE d JOIN MUSTERI m ON m.MusteriID = d.MusteriID`;

async function daireGetir(id) {
  const { rows } = await db.run(DAIRE_SECIM + ' WHERE d.DaireID = @id', { id });
  if (!rows.length) throw new BulunamadiHatasi('Tesisat birimi bulunamadı.');
  return rows[0];
}
function daireAlanlari(b) {
  return {
    musteriId: tamsayi(b.musteriId, 'Müşteri'),
    adres: zorunluMetin(b.adres, 'Adres'),
    ilce: metin(b.ilce),
    tesisatTuru: secenek(b.tesisatTuru, TESISAT_TURLERI, 'Tesisat türü', 'Bireysel'),
    aboneNo: metin(b.aboneNo),
    tesisatNo: metin(b.tesisatNo)
  };
}

router.get('/daire', sarmala(async (req, res) => {
  const k = [], p = {};
  const ara = metin(req.query.ara);
  if (ara) {
    k.push('(d.Adres LIKE @ara OR d.AboneNo LIKE @ara OR d.TesisatNo LIKE @ara OR m.AdSoyad LIKE @ara)');
    p.ara = `%${ara}%`;
  }
  if (metin(req.query.musteriId)) { k.push('d.MusteriID = @musteriId'); p.musteriId = tamsayi(req.query.musteriId, 'Müşteri'); }
  if (metin(req.query.tesisatTuru)) { k.push('d.TesisatTuru = @tesisatTuru'); p.tesisatTuru = req.query.tesisatTuru; }
  const { rows } = await db.run(DAIRE_SECIM + kosullar(k) + ' ORDER BY d.DaireID DESC', p);
  res.json(rows);
}));

router.post('/daire', sarmala(async (req, res) => {
  const p = daireAlanlari(req.body || {});
  const { rows } = await db.run(
    `INSERT INTO DAIRE (MusteriID, Adres, Ilce, TesisatTuru, AboneNo, TesisatNo)
     VALUES (@musteriId, @adres, @ilce, @tesisatTuru, @aboneNo, @tesisatNo);
     SELECT CAST(SCOPE_IDENTITY() AS INT) AS Id;`, p);
  res.status(201).json(await daireGetir(rows[0].Id));
}));

router.put('/daire/:id', sarmala(async (req, res) => {
  const id = kimlik(req);
  const p = { id, ...daireAlanlari(req.body || {}) };
  const { count } = await db.run(
    `UPDATE DAIRE SET MusteriID = @musteriId, Adres = @adres, Ilce = @ilce, TesisatTuru = @tesisatTuru,
                      AboneNo = @aboneNo, TesisatNo = @tesisatNo
     WHERE DaireID = @id`, p);
  if (!count) throw new BulunamadiHatasi('Tesisat birimi bulunamadı.');
  res.json(await daireGetir(id));
}));

router.delete('/daire/:id', sarmala(async (req, res) => {
  const { count } = await db.run('DELETE FROM DAIRE WHERE DaireID = @id', { id: kimlik(req) });
  if (!count) throw new BulunamadiHatasi('Tesisat birimi bulunamadı.');
  res.json({ mesaj: 'Tesisat birimi silindi.' });
}));

// ---------------------------------------------------------------- KESIF
// Not: OnerilenBedel bu hafta uygulamadan yazılmaz; 9. Hafta'da fn_TahminiBedelHesapla ile hesaplanacaktır.
const KESIF_SECIM =
  `SELECT k.KesifID, k.DaireID, d.Adres AS DaireAdres, m.AdSoyad AS MusteriAdSoyad, k.KesifTarihi, k.PetekMetraji,
          k.KombiTipi, k.KombiModeli, k.OnerilenBedel, k.TahminiIsBedeli, k.BedelRevizeNedeni, k.TeklifDurumu, k.Notlar
   FROM KESIF k
   JOIN DAIRE d ON d.DaireID = k.DaireID
   JOIN MUSTERI m ON m.MusteriID = d.MusteriID`;

async function kesifGetir(id) {
  const { rows } = await db.run(KESIF_SECIM + ' WHERE k.KesifID = @id', { id });
  if (!rows.length) throw new BulunamadiHatasi('Keşif bulunamadı.');
  return rows[0];
}
function kesifAlanlari(b) {
  return {
    daireId: tamsayi(b.daireId, 'Tesisat birimi'),
    kesifTarihi: tarih(b.kesifTarihi, 'Keşif tarihi'),
    petekMetraji: pozitifSayi(b.petekMetraji, 'Petek metrajı'),
    kombiTipi: secenek(b.kombiTipi, KOMBI_TIPLERI, 'Kombi tipi'),
    kombiModeli: metin(b.kombiModeli),
    tahminiIsBedeli: pozitifSayi(b.tahminiIsBedeli, 'Tahmini iş bedeli'),
    bedelRevizeNedeni: metin(b.bedelRevizeNedeni),
    teklifDurumu: secenek(b.teklifDurumu, TEKLIF_DURUMLARI, 'Teklif durumu', 'Teklif Verildi'),
    notlar: metin(b.notlar)
  };
}

router.get('/kesif', sarmala(async (req, res) => {
  const k = [], p = {};
  if (metin(req.query.daireId)) { k.push('k.DaireID = @daireId'); p.daireId = tamsayi(req.query.daireId, 'Tesisat birimi'); }
  if (metin(req.query.teklifDurumu)) { k.push('k.TeklifDurumu = @teklifDurumu'); p.teklifDurumu = req.query.teklifDurumu; }
  const { rows } = await db.run(KESIF_SECIM + kosullar(k) + ' ORDER BY k.KesifID DESC', p);
  res.json(rows);
}));

router.post('/kesif', sarmala(async (req, res) => {
  const p = kesifAlanlari(req.body || {});
  const { rows } = await db.run(
    `INSERT INTO KESIF (DaireID, KesifTarihi, PetekMetraji, KombiTipi, KombiModeli, TahminiIsBedeli,
                        BedelRevizeNedeni, TeklifDurumu, Notlar)
     VALUES (@daireId, @kesifTarihi, @petekMetraji, @kombiTipi, @kombiModeli, @tahminiIsBedeli,
             @bedelRevizeNedeni, @teklifDurumu, @notlar);
     SELECT CAST(SCOPE_IDENTITY() AS INT) AS Id;`, p);
  res.status(201).json(await kesifGetir(rows[0].Id));
}));

router.put('/kesif/:id', sarmala(async (req, res) => {
  const id = kimlik(req);
  const p = { id, ...kesifAlanlari(req.body || {}) };
  const { count } = await db.run(
    `UPDATE KESIF SET DaireID = @daireId, KesifTarihi = @kesifTarihi, PetekMetraji = @petekMetraji,
                      KombiTipi = @kombiTipi, KombiModeli = @kombiModeli, TahminiIsBedeli = @tahminiIsBedeli,
                      BedelRevizeNedeni = @bedelRevizeNedeni, TeklifDurumu = @teklifDurumu, Notlar = @notlar
     WHERE KesifID = @id`, p);
  if (!count) throw new BulunamadiHatasi('Keşif bulunamadı.');
  res.json(await kesifGetir(id));
}));

router.delete('/kesif/:id', sarmala(async (req, res) => {
  const { count } = await db.run('DELETE FROM KESIF WHERE KesifID = @id', { id: kimlik(req) });
  if (!count) throw new BulunamadiHatasi('Keşif bulunamadı.');
  res.json({ mesaj: 'Keşif silindi.' });
}));

// ---------------------------------------------------------------- RANDEVU
const RANDEVU_SECIM =
  `SELECT r.RandevuID, r.DaireID, d.Adres AS DaireAdres, m.AdSoyad AS MusteriAdSoyad, r.ProjeID,
          r.RandevuTuru, r.RandevuTarihSaat, r.Sonuc, r.Notlar
   FROM RANDEVU r
   JOIN DAIRE d ON d.DaireID = r.DaireID
   JOIN MUSTERI m ON m.MusteriID = d.MusteriID`;

async function randevuGetir(id) {
  const { rows } = await db.run(RANDEVU_SECIM + ' WHERE r.RandevuID = @id', { id });
  if (!rows.length) throw new BulunamadiHatasi('Randevu bulunamadı.');
  return rows[0];
}
function randevuAlanlari(b) {
  const turu = secenek(b.randevuTuru, RANDEVU_TURLERI, 'Randevu türü');
  const projeId = tamsayi(b.projeId, 'Proje numarası', false);
  if (turu === 'Gaz Açım' && projeId === null) throw new GirisHatasi('Gaz Açım randevusunda proje numarası zorunludur.');
  if (turu === 'Keşif' && projeId !== null) throw new GirisHatasi('Keşif randevusunda proje numarası boş olmalıdır.');
  return {
    daireId: tamsayi(b.daireId, 'Tesisat birimi'),
    projeId,
    randevuTuru: turu,
    randevuTarihSaat: tarihSaat(b.randevuTarihSaat, 'Randevu tarihi ve saati'),
    sonuc: secenek(b.sonuc, RANDEVU_SONUCLARI, 'Sonuç', 'Bekliyor'),
    notlar: metin(b.notlar)
  };
}

router.get('/randevu', sarmala(async (req, res) => {
  const k = [], p = {};
  if (metin(req.query.daireId)) { k.push('r.DaireID = @daireId'); p.daireId = tamsayi(req.query.daireId, 'Tesisat birimi'); }
  if (metin(req.query.sonuc)) { k.push('r.Sonuc = @sonuc'); p.sonuc = req.query.sonuc; }
  if (metin(req.query.tur)) { k.push('r.RandevuTuru = @tur'); p.tur = req.query.tur; }
  if (metin(req.query.baslangic)) { k.push('r.RandevuTarihSaat >= @baslangic'); p.baslangic = tarih(req.query.baslangic, 'Başlangıç'); }
  if (metin(req.query.bitis)) { k.push('r.RandevuTarihSaat < @bitis'); p.bitis = tarih(req.query.bitis, 'Bitiş'); }
  const { rows } = await db.run(RANDEVU_SECIM + kosullar(k) + ' ORDER BY r.RandevuTarihSaat DESC', p);
  res.json(rows);
}));

router.post('/randevu', sarmala(async (req, res) => {
  const p = randevuAlanlari(req.body || {});
  const { rows } = await db.run(
    `INSERT INTO RANDEVU (DaireID, ProjeID, RandevuTuru, RandevuTarihSaat, Sonuc, Notlar)
     VALUES (@daireId, @projeId, @randevuTuru, @randevuTarihSaat, @sonuc, @notlar);
     SELECT CAST(SCOPE_IDENTITY() AS INT) AS Id;`, p);
  res.status(201).json(await randevuGetir(rows[0].Id));
}));

router.put('/randevu/:id', sarmala(async (req, res) => {
  const id = kimlik(req);
  const p = { id, ...randevuAlanlari(req.body || {}) };
  const { count } = await db.run(
    `UPDATE RANDEVU SET DaireID = @daireId, ProjeID = @projeId, RandevuTuru = @randevuTuru,
                        RandevuTarihSaat = @randevuTarihSaat, Sonuc = @sonuc, Notlar = @notlar
     WHERE RandevuID = @id`, p);
  if (!count) throw new BulunamadiHatasi('Randevu bulunamadı.');
  res.json(await randevuGetir(id));
}));

router.delete('/randevu/:id', sarmala(async (req, res) => {
  const { count } = await db.run('DELETE FROM RANDEVU WHERE RandevuID = @id', { id: kimlik(req) });
  if (!count) throw new BulunamadiHatasi('Randevu bulunamadı.');
  res.json({ mesaj: 'Randevu silindi.' });
}));

module.exports = router;
