-- =====================================================================
-- CRUD örnek işlemleri (SSMS): listeleme, ekleme, güncelleme, silme.
-- Script kendi eklediği kayıtları sonunda siler; yeniden çalıştırılabilir.
-- Her bölümün sonucu ayrı "Results" sekmesinde, mesajlar "Messages" sekmesinde görünür.
-- =====================================================================
USE GultepeDogalgaz;
GO

DECLARE @m INT, @d INT, @k INT, @r INT;

PRINT N'=== 1. LİSTELEME: işlem öncesi kayıt sayıları ===';
SELECT N'MUSTERI' AS Tablo, COUNT(*) AS Kayit FROM MUSTERI
UNION ALL SELECT N'DAIRE',   COUNT(*) FROM DAIRE
UNION ALL SELECT N'KESIF',   COUNT(*) FROM KESIF
UNION ALL SELECT N'RANDEVU', COUNT(*) FROM RANDEVU;

PRINT N'=== 2. EKLEME: müşteri, tesisat birimi, keşif, randevu ===';
INSERT INTO MUSTERI (AdSoyad, Telefon) VALUES (N'Örnek CRUD Müşterisi', N'0500 111 22 33');
SET @m = SCOPE_IDENTITY();

INSERT INTO DAIRE (MusteriID, Adres, Ilce, TesisatTuru, AboneNo, TesisatNo)
VALUES (@m, N'Örnek Sok. No:1 D:2', N'Kadıköy', N'Bireysel', N'90000001', N'91000001');
SET @d = SCOPE_IDENTITY();

INSERT INTO KESIF (DaireID, KesifTarihi, PetekMetraji, KombiTipi, KombiModeli, TahminiIsBedeli, TeklifDurumu)
VALUES (@d, '2026-12-10', 14.50, N'Yoğuşmalı', N'Model A 24 kW', 27875.00, N'Teklif Verildi');
SET @k = SCOPE_IDENTITY();

INSERT INTO RANDEVU (DaireID, RandevuTuru, RandevuTarihSaat, Sonuc)
VALUES (@d, N'Keşif', '2026-12-15 10:00', N'Bekliyor');
SET @r = SCOPE_IDENTITY();

SELECT m.MusteriID, m.AdSoyad, m.Telefon, d.DaireID, d.Adres, k.KesifID, k.TahminiIsBedeli, k.TeklifDurumu,
       r.RandevuID, r.RandevuTarihSaat, r.Sonuc
FROM MUSTERI m
JOIN DAIRE d   ON d.MusteriID = m.MusteriID
JOIN KESIF k   ON k.DaireID = d.DaireID
JOIN RANDEVU r ON r.DaireID = d.DaireID
WHERE m.MusteriID = @m;

PRINT N'=== 3. GÜNCELLEME: telefon, teklif durumu, randevu sonucu ===';
UPDATE MUSTERI SET Telefon = N'0500 999 88 77' WHERE MusteriID = @m;
UPDATE KESIF   SET TeklifDurumu = N'Kabul Edildi' WHERE KesifID = @k;
UPDATE RANDEVU SET Sonuc = N'Yapıldı' WHERE RandevuID = @r;

SELECT m.MusteriID, m.AdSoyad, m.Telefon, k.KesifID, k.TeklifDurumu, r.RandevuID, r.Sonuc
FROM MUSTERI m
JOIN DAIRE d   ON d.MusteriID = m.MusteriID
JOIN KESIF k   ON k.DaireID = d.DaireID
JOIN RANDEVU r ON r.DaireID = d.DaireID
WHERE m.MusteriID = @m;

PRINT N'=== 4. KURAL KONTROLÜ: bağlı kaydı olan müşteri silinemez (İK-02) ===';
BEGIN TRY
    DELETE FROM MUSTERI WHERE MusteriID = @m;
    PRINT N'BEKLENMEYEN: silme başarılı oldu';
END TRY
BEGIN CATCH
    PRINT N'Beklenen hata: ' + ERROR_MESSAGE();
END CATCH;

PRINT N'=== 5. SİLME: bağımlı kayıtlardan başlayarak ===';
DELETE FROM RANDEVU WHERE RandevuID = @r;
DELETE FROM KESIF   WHERE KesifID = @k;
DELETE FROM DAIRE   WHERE DaireID = @d;
DELETE FROM MUSTERI WHERE MusteriID = @m;

PRINT N'=== 6. LİSTELEME: işlem sonrası kayıt sayıları (başlangıçla aynı olmalı) ===';
SELECT N'MUSTERI' AS Tablo, COUNT(*) AS Kayit FROM MUSTERI
UNION ALL SELECT N'DAIRE',   COUNT(*) FROM DAIRE
UNION ALL SELECT N'KESIF',   COUNT(*) FROM KESIF
UNION ALL SELECT N'RANDEVU', COUNT(*) FROM RANDEVU;
GO
