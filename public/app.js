'use strict';

const API = '/api';
const TESISAT = ['Bireysel', 'Bina Kolon', 'Ticari'];
const KOMBI = ['Yoğuşmalı', 'Klasik', 'Yok'];
const TEKLIF = ['Teklif Verildi', 'Kabul Edildi', 'Reddedildi'];
const RANDEVU_TURU = ['Keşif', 'Gaz Açım'];
const SONUC = ['Bekliyor', 'Yapıldı', 'Ertelendi', 'İptal'];

// ------------------------------------------------------------ yardımcılar
function el(etiket, ozellikler = {}, ...cocuklar) {
  const e = document.createElement(etiket);
  for (const [ad, deger] of Object.entries(ozellikler)) {
    if (ad === 'onclick' || ad === 'onsubmit' || ad === 'onchange') e[ad] = deger;
    else if (deger !== undefined && deger !== null && deger !== false) e.setAttribute(ad, deger === true ? '' : deger);
  }
  for (const c of cocuklar.flat()) e.append(c instanceof Node ? c : document.createTextNode(String(c)));
  return e;
}
const gun = (v) => (v ? String(v).slice(0, 10) : '');
const gunSaat = (v) => (v ? String(v).slice(0, 16).replace('T', ' ') : '');
const para = (v) => (v === null || v === undefined ? '' : Number(v).toLocaleString('tr-TR', { minimumFractionDigits: 2 }));
const bicimler = { gun, gunSaat, para };
const bugun = () => new Date().toISOString().slice(0, 10);

async function api(yol, yontem = 'GET', govde) {
  const secenekler = { method: yontem, headers: {} };
  if (govde !== undefined) {
    secenekler.headers['Content-Type'] = 'application/json';
    secenekler.body = JSON.stringify(govde);
  }
  const yanit = await fetch(API + yol, secenekler);
  const veri = await yanit.json().catch(() => ({}));
  if (!yanit.ok) throw new Error(veri.hata || 'İşlem başarısız oldu.');
  return veri;
}

function mesaj(metin, tur = 'tamam') {
  const kutu = document.getElementById('mesaj');
  kutu.textContent = metin;
  kutu.className = tur;
  kutu.hidden = false;
}
const mesajiGizle = () => { document.getElementById('mesaj').hidden = true; };

// ------------------------------------------------------------ kaynak tanımları
const musteriSecimi = { yol: '/musteri', deger: 'MusteriID', etiket: (r) => `#${r.MusteriID} – ${r.AdSoyad}` };
const daireSecimi = { yol: '/daire', deger: 'DaireID', etiket: (r) => `#${r.DaireID} – ${r.Adres} (${r.MusteriAdSoyad})` };

const KAYNAKLAR = {
  musteri: {
    baslik: 'Müşteriler', yol: '/musteri', id: 'MusteriID',
    filtreler: [{ ad: 'ara', etiket: 'Ara (ad veya telefon)', tip: 'text' }],
    alanlar: [
      { ad: 'adSoyad', kolon: 'AdSoyad', etiket: 'Ad soyad', tip: 'text', zorunlu: true },
      { ad: 'telefon', kolon: 'Telefon', etiket: 'Telefon', tip: 'text', zorunlu: true },
      { ad: 'kayitTarihi', kolon: 'KayitTarihi', etiket: 'Kayıt tarihi', tip: 'date', varsayilan: bugun }
    ],
    kolonlar: [['No', 'MusteriID'], ['Ad soyad', 'AdSoyad'], ['Telefon', 'Telefon'], ['Kayıt tarihi', 'KayitTarihi', 'gun']]
  },
  daire: {
    baslik: 'Tesisat birimleri', yol: '/daire', id: 'DaireID',
    filtreler: [
      { ad: 'ara', etiket: 'Ara (adres, abone/tesisat no, müşteri)', tip: 'text' },
      { ad: 'tesisatTuru', etiket: 'Tesisat türü', tip: 'secim', secenekler: TESISAT }
    ],
    alanlar: [
      { ad: 'musteriId', kolon: 'MusteriID', etiket: 'Müşteri', tip: 'secim', kaynak: musteriSecimi, zorunlu: true },
      { ad: 'adres', kolon: 'Adres', etiket: 'Adres', tip: 'text', zorunlu: true },
      { ad: 'ilce', kolon: 'Ilce', etiket: 'İlçe', tip: 'text' },
      { ad: 'tesisatTuru', kolon: 'TesisatTuru', etiket: 'Tesisat türü', tip: 'secim', secenekler: TESISAT, varsayilan: () => 'Bireysel', zorunlu: true },
      { ad: 'aboneNo', kolon: 'AboneNo', etiket: 'Abone no', tip: 'text' },
      { ad: 'tesisatNo', kolon: 'TesisatNo', etiket: 'Tesisat no', tip: 'text' }
    ],
    kolonlar: [['No', 'DaireID'], ['Müşteri', 'MusteriAdSoyad'], ['Adres', 'Adres'], ['İlçe', 'Ilce'], ['Tür', 'TesisatTuru'], ['Abone no', 'AboneNo'], ['Tesisat no', 'TesisatNo']]
  },
  kesif: {
    baslik: 'Keşifler', yol: '/kesif', id: 'KesifID',
    filtreler: [{ ad: 'teklifDurumu', etiket: 'Teklif durumu', tip: 'secim', secenekler: TEKLIF }],
    alanlar: [
      { ad: 'daireId', kolon: 'DaireID', etiket: 'Tesisat birimi', tip: 'secim', kaynak: daireSecimi, zorunlu: true },
      { ad: 'kesifTarihi', kolon: 'KesifTarihi', etiket: 'Keşif tarihi', tip: 'date', varsayilan: bugun, zorunlu: true },
      { ad: 'petekMetraji', kolon: 'PetekMetraji', etiket: 'Petek metrajı (m)', tip: 'number', zorunlu: true },
      { ad: 'kombiTipi', kolon: 'KombiTipi', etiket: 'Kombi tipi', tip: 'secim', secenekler: KOMBI, zorunlu: true },
      { ad: 'kombiModeli', kolon: 'KombiModeli', etiket: 'Kombi modeli', tip: 'text' },
      { ad: 'tahminiIsBedeli', kolon: 'TahminiIsBedeli', etiket: 'Tahmini iş bedeli (TL)', tip: 'number', zorunlu: true },
      { ad: 'bedelRevizeNedeni', kolon: 'BedelRevizeNedeni', etiket: 'Bedel revize nedeni', tip: 'text' },
      { ad: 'teklifDurumu', kolon: 'TeklifDurumu', etiket: 'Teklif durumu', tip: 'secim', secenekler: TEKLIF, varsayilan: () => 'Teklif Verildi', zorunlu: true },
      { ad: 'notlar', kolon: 'Notlar', etiket: 'Notlar', tip: 'text' }
    ],
    kolonlar: [['No', 'KesifID'], ['Müşteri', 'MusteriAdSoyad'], ['Adres', 'DaireAdres'], ['Tarih', 'KesifTarihi', 'gun'], ['Petek (m)', 'PetekMetraji'], ['Kombi', 'KombiTipi'],
      ['Önerilen', 'OnerilenBedel', 'para'], ['Nihai bedel', 'TahminiIsBedeli', 'para'], ['Teklif', 'TeklifDurumu']]
  },
  randevu: {
    baslik: 'Randevular', yol: '/randevu', id: 'RandevuID',
    filtreler: [
      { ad: 'tur', etiket: 'Randevu türü', tip: 'secim', secenekler: RANDEVU_TURU },
      { ad: 'sonuc', etiket: 'Sonuç', tip: 'secim', secenekler: SONUC }
    ],
    alanlar: [
      { ad: 'daireId', kolon: 'DaireID', etiket: 'Tesisat birimi', tip: 'secim', kaynak: daireSecimi, zorunlu: true },
      { ad: 'randevuTuru', kolon: 'RandevuTuru', etiket: 'Randevu türü', tip: 'secim', secenekler: RANDEVU_TURU, varsayilan: () => 'Keşif', zorunlu: true },
      { ad: 'projeId', kolon: 'ProjeID', etiket: 'Proje no (yalnızca Gaz Açım)', tip: 'number' },
      { ad: 'randevuTarihSaat', kolon: 'RandevuTarihSaat', etiket: 'Tarih ve saat', tip: 'datetime-local', zorunlu: true },
      { ad: 'sonuc', kolon: 'Sonuc', etiket: 'Sonuç', tip: 'secim', secenekler: SONUC, varsayilan: () => 'Bekliyor', zorunlu: true },
      { ad: 'notlar', kolon: 'Notlar', etiket: 'Notlar', tip: 'text' }
    ],
    kolonlar: [['No', 'RandevuID'], ['Müşteri', 'MusteriAdSoyad'], ['Adres', 'DaireAdres'], ['Tür', 'RandevuTuru'], ['Proje', 'ProjeID'], ['Tarih ve saat', 'RandevuTarihSaat', 'gunSaat'], ['Sonuç', 'Sonuc']]
  }
};

// ------------------------------------------------------------ arayüz
let aktif = 'musteri';
let duzenlenen = null;

async function ozetYukle() {
  const kutu = document.getElementById('ozet');
  try {
    const satirlar = await api('/ozet');
    kutu.replaceChildren(...satirlar.map((s) => el('div', {}, el('strong', {}, s.Kayit), el('span', {}, s.Tablo))));
  } catch (hata) {
    kutu.replaceChildren(el('div', {}, hata.message));
  }
}

function sekmeleriCiz() {
  const nav = document.getElementById('sekmeler');
  nav.replaceChildren(...Object.entries(KAYNAKLAR).map(([anahtar, k]) =>
    el('button', { class: anahtar === aktif ? 'aktif' : '', onclick: () => { aktif = anahtar; duzenlenen = null; mesajiGizle(); sekmeleriCiz(); ekraniCiz(); } }, k.baslik)));
}

function alanGirdisi(alan, secenekListesi) {
  const ortak = { name: alan.ad, required: alan.zorunlu };
  if (alan.tip === 'secim') {
    const s = el('select', ortak);
    if (!alan.zorunlu || alan.kaynak) s.append(el('option', { value: '' }, '— seçiniz —'));
    for (const o of secenekListesi || []) s.append(el('option', { value: o.deger }, o.etiket));
    return s;
  }
  if (alan.tip === 'number') return el('input', { ...ortak, type: 'number', step: '0.01', min: '0' });
  return el('input', { ...ortak, type: alan.tip });
}

async function secenekleriGetir(alan) {
  if (alan.secenekler) return alan.secenekler.map((s) => ({ deger: s, etiket: s }));
  if (alan.kaynak) {
    const satirlar = await api(alan.kaynak.yol);
    return satirlar.map((r) => ({ deger: String(r[alan.kaynak.deger]), etiket: alan.kaynak.etiket(r) }));
  }
  return [];
}

async function ekraniCiz() {
  const k = KAYNAKLAR[aktif];
  const icerik = document.getElementById('icerik');
  icerik.replaceChildren(el('p', { class: 'bos' }, 'Yükleniyor…'));

  let secenekler;
  try {
    secenekler = await Promise.all(k.alanlar.map(secenekleriGetir));
  } catch (hata) {
    mesaj(hata.message, 'hata');
    icerik.replaceChildren();
    return;
  }

  // --- form
  const girdiler = k.alanlar.map((a, i) => alanGirdisi(a, secenekler[i]));
  const form = el('form', { onsubmit: (olay) => { olay.preventDefault(); kaydet(form); } },
    el('h2', {}, duzenlenen === null ? `Yeni kayıt – ${k.baslik}` : `Kaydı düzenle (No ${duzenlenen})`),
    el('div', { class: 'alanlar' }, k.alanlar.map((a, i) => el('label', {}, a.etiket + (a.zorunlu ? ' *' : ''), girdiler[i]))),
    el('div', { class: 'eylemler' },
      el('button', { type: 'submit', class: 'birincil' }, duzenlenen === null ? 'Ekle' : 'Güncelle'),
      duzenlenen === null ? '' : el('button', { type: 'button', class: 'ikincil', onclick: () => { duzenlenen = null; ekraniCiz(); } }, 'Vazgeç')));

  // varsayılan değerler (yeni kayıt)
  k.alanlar.forEach((a, i) => { if (a.varsayilan && duzenlenen === null) girdiler[i].value = a.varsayilan(); });

  // --- filtreler
  const filtreGirdileri = (k.filtreler || []).map((f) => {
    const g = f.tip === 'secim'
      ? el('select', { name: f.ad }, el('option', { value: '' }, 'Tümü'), f.secenekler.map((s) => el('option', { value: s }, s)))
      : el('input', { name: f.ad, type: 'search', placeholder: 'Yazın…' });
    return { f, g };
  });
  const filtre = el('div', { class: 'filtre' },
    filtreGirdileri.map(({ f, g }) => el('label', {}, f.etiket, g)),
    el('button', { type: 'button', class: 'ikincil', onclick: () => listeyiYukle(tabloKutu, filtreGirdileri) }, 'Listele'));

  const tabloKutu = el('div', { class: 'tablo-kutu' });
  icerik.replaceChildren(form, filtre, tabloKutu);

  if (duzenlenen !== null) await formuDoldur(girdiler, k);
  await listeyiYukle(tabloKutu, filtreGirdileri);
}

async function formuDoldur(girdiler, k) {
  const kayit = await api(`${k.yol}`).then((l) => l.find((r) => r[k.id] === duzenlenen));
  if (!kayit) return;
  k.alanlar.forEach((a, i) => {
    let v = kayit[a.kolon];
    if (v === null || v === undefined) v = '';
    if (a.tip === 'date') v = gun(v);
    if (a.tip === 'datetime-local') v = gunSaat(v).replace(' ', 'T');
    girdiler[i].value = String(v);
  });
}

async function listeyiYukle(kutu, filtreGirdileri) {
  const k = KAYNAKLAR[aktif];
  const sorgu = new URLSearchParams();
  for (const { f, g } of filtreGirdileri) if (g.value) sorgu.set(f.ad, g.value);
  try {
    const satirlar = await api(k.yol + (sorgu.toString() ? '?' + sorgu : ''));
    if (!satirlar.length) { kutu.replaceChildren(el('p', { class: 'bos' }, 'Kayıt bulunamadı.')); return; }
    const tablo = el('table', {},
      el('thead', {}, el('tr', {}, k.kolonlar.map((c) => el('th', {}, c[0])), el('th', {}, 'İşlem'))),
      el('tbody', {}, satirlar.map((r) => el('tr', {},
        k.kolonlar.map((c) => el('td', {}, (c[2] ? bicimler[c[2]](r[c[1]]) : (r[c[1]] ?? '')))),
        el('td', { class: 'islem' },
          el('button', { class: 'duzenle', onclick: () => { duzenlenen = r[k.id]; mesajiGizle(); ekraniCiz(); } }, 'Düzenle'),
          el('button', { class: 'sil', onclick: () => sil(r[k.id]) }, 'Sil'))))));
    kutu.replaceChildren(tablo);
  } catch (hata) {
    kutu.replaceChildren();
    mesaj(hata.message, 'hata');
  }
}

async function kaydet(form) {
  const k = KAYNAKLAR[aktif];
  const veri = {};
  for (const a of k.alanlar) veri[a.ad] = form.elements[a.ad].value;
  try {
    if (duzenlenen === null) {
      const yeni = await api(k.yol, 'POST', veri);
      mesaj(`Kayıt eklendi (No ${yeni[k.id]}).`);
    } else {
      await api(`${k.yol}/${duzenlenen}`, 'PUT', veri);
      mesaj(`Kayıt güncellendi (No ${duzenlenen}).`);
      duzenlenen = null;
    }
    ozetYukle();
    ekraniCiz();
  } catch (hata) {
    mesaj(hata.message, 'hata');
  }
}

async function sil(id) {
  const k = KAYNAKLAR[aktif];
  if (!confirm(`No ${id} numaralı kaydı silmek istediğinize emin misiniz?`)) return;
  try {
    await api(`${k.yol}/${id}`, 'DELETE');
    mesaj(`Kayıt silindi (No ${id}).`);
    ozetYukle();
    ekraniCiz();
  } catch (hata) {
    mesaj(hata.message, 'hata');
  }
}

sekmeleriCiz();
ozetYukle();
ekraniCiz();
