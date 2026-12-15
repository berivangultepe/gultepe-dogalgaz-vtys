'use strict';
// Veritabanı hatalarını (constraint ihlalleri) kullanıcı dostu Türkçe mesajlara çevirir.

class GirisHatasi extends Error {
  constructor(mesaj) { super(mesaj); this.name = 'GirisHatasi'; }
}
class BulunamadiHatasi extends Error {
  constructor(mesaj) { super(mesaj); this.name = 'BulunamadiHatasi'; }
}

const KURAL = {
  UQ_DAIRE_ABONENO: 'Bu abone numarası başka bir tesisat biriminde kullanılıyor (İK-01).',
  UQ_DAIRE_TESISATNO: 'Bu tesisat numarası başka bir tesisat biriminde kullanılıyor (İK-01).',
  UQ_PROJE_KESIF: 'Bu keşif için zaten bir proje dosyası var (İK-09).',
  UQ_PROJE_TAKIPNO: 'Bu dağıtım takip numarası başka bir projede kullanılıyor.',
  UX_RANDEVU_AKTIF_TARIHSAAT: 'Bu tarih ve saatte zaten aktif (Bekliyor) bir randevu var; tek mühendis olduğu için çakışma kabul edilmez (İK-15).',
  CK_MUSTERI_ADSOYAD: 'Ad soyad boş olamaz.',
  CK_MUSTERI_TELEFON: 'Telefon numarası en az 10 karakter olmalıdır.',
  CK_DAIRE_TESISATTURU: 'Tesisat türü Bireysel, Bina Kolon veya Ticari olmalıdır (İK-03).',
  CK_KESIF_PETEK: 'Petek metrajı negatif olamaz (İK-05).',
  CK_KESIF_KOMBITIPI: 'Kombi tipi Yoğuşmalı, Klasik veya Yok olmalıdır (İK-04).',
  CK_KESIF_ONERILEN: 'Önerilen bedel negatif olamaz.',
  CK_KESIF_TAHMINI: 'Tahmini iş bedeli negatif olamaz.',
  CK_KESIF_TEKLIF: 'Teklif durumu Teklif Verildi, Kabul Edildi veya Reddedildi olmalıdır.',
  CK_KESIF_REVIZE: 'Nihai bedel önerilen bedelden farklıysa bedel revize nedeni girilmelidir (İK-07).',
  CK_RANDEVU_TURU: 'Randevu türü Keşif veya Gaz Açım olmalıdır.',
  CK_RANDEVU_SONUC: 'Randevu sonucu Bekliyor, Yapıldı, Ertelendi veya İptal olmalıdır.',
  CK_RANDEVU_PROJE: 'Gaz Açım randevusunda proje numarası zorunludur, Keşif randevusunda boş olmalıdır (İK-16).'
};

// Yabancı anahtar ihlalleri: işlem türüne göre mesaj (silme / ekleme-güncelleme)
const FK_SILME = {
  FK_DAIRE_MUSTERI: 'Bu müşteriye bağlı tesisat birimleri var; önce onları silmelisiniz (İK-02).',
  FK_KESIF_DAIRE: 'Bu tesisat birimine bağlı keşifler var; önce onları silmelisiniz (İK-02).',
  FK_RANDEVU_DAIRE: 'Bu tesisat birimine bağlı randevular var; önce onları silmelisiniz (İK-02).',
  FK_PROJE_KESIF: 'Bu keşfe bağlı bir proje dosyası var; keşif silinemez (İK-02).',
  FK_RANDEVU_PROJE: 'Bu projeye bağlı randevular var; proje silinemez.',
  FK_LOG_PROJE: 'Bu projeye ait revizyon kayıtları var; proje silinemez (İK-17).'
};
const FK_YAZMA = {
  FK_DAIRE_MUSTERI: 'Seçilen müşteri bulunamadı.',
  FK_KESIF_DAIRE: 'Seçilen tesisat birimi bulunamadı.',
  FK_RANDEVU_DAIRE: 'Seçilen tesisat birimi bulunamadı.',
  FK_RANDEVU_PROJE: 'Girilen proje numarası bulunamadı.'
};

function kuralAdi(mesaj) {
  const m = /(?:constraint|index) ["']([^"']+)["']/i.exec(mesaj || '');
  return m ? m[1].toUpperCase() : null;
}

function hataYanit(res, err) {
  if (err instanceof GirisHatasi) return res.status(400).json({ hata: err.message });
  if (err instanceof BulunamadiHatasi) return res.status(404).json({ hata: err.message });

  const no = err.number || (err.originalError && err.originalError.number);
  const mesaj = err.message || '';
  const ad = kuralAdi(mesaj);

  // Trigger ve saklı yordamların THROW ile verdiği iş kuralı hataları (50000-59999): mesaj olduğu gibi iletilir.
  if (no >= 50000 && no < 60000) {
    return res.status(409).json({ hata: mesaj, kural: 'ERR' + no });
  }

  if (no === 2601 || no === 2627) {
    return res.status(409).json({ hata: KURAL[ad] || 'Bu değer zaten kayıtlı (benzersizlik kuralı).', kural: ad });
  }
  if (no === 547) {
    if (/DELETE statement/i.test(mesaj)) {
      return res.status(409).json({ hata: FK_SILME[ad] || 'Bu kayda bağlı başka kayıtlar var; silinemez.', kural: ad });
    }
    if (ad && ad.startsWith('FK_')) {
      return res.status(400).json({ hata: FK_YAZMA[ad] || 'İlişkili kayıt bulunamadı.', kural: ad });
    }
    return res.status(400).json({ hata: KURAL[ad] || 'Girilen değer bir veri kuralına uymuyor.', kural: ad });
  }
  if (['ELOGIN', 'ESOCKET', 'ETIMEOUT', 'ECONNCLOSED', 'ENOTOPEN', 'EINSTLOOKUP'].includes(err.code)) {
    console.error('Bağlantı hatası:', err.message);
    return res.status(503).json({ hata: 'Veritabanına bağlanılamadı. Bağlantı ayarlarını (.env) ve SQL Server hizmetini kontrol edin.' });
  }
  console.error('Beklenmeyen hata:', err);
  return res.status(500).json({ hata: 'Beklenmeyen bir veritabanı hatası oluştu.' });
}

module.exports = { GirisHatasi, BulunamadiHatasi, hataYanit };
