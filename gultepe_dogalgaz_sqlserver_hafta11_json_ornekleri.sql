-- =====================================================================
-- 11. Hafta: NoSQL değerlendirmesi - SQL Server'da JSON (hibrit yaklaşım) örnekleri
-- Veritabanı şemasını DEĞİŞTİRMEZ; yalnızca okuma ve geçici (#) tablo kullanır.
-- Microsoft SQL Server 2016 ve üzeri
-- =====================================================================
USE GultepeDogalgaz;
GO
SET NOCOUNT ON;
GO

-- A. İlişkisel veriden belge üretme: bir proje dosyası, müşteri/tesisat/keşif/dağıtım bilgisi ve
--    revizyon geçmişiyle tek JSON belgesi olarak (FOR JSON PATH). NULL alanlar belgeye yazılmaz.
DECLARE @ProjeID INT = 4;

DECLARE @json NVARCHAR(MAX) =
(SELECT p.ProjeID            AS projeId,
        p.Durum              AS durum,
        m.AdSoyad            AS [musteri.adSoyad],
        m.Telefon            AS [musteri.telefon],
        d.Adres              AS [tesisat.adres],
        d.Ilce               AS [tesisat.ilce],
        d.TesisatTuru        AS [tesisat.tur],
        k.KesifTarihi        AS [kesif.kesifTarihi],
        k.PetekMetraji       AS [kesif.petekMetraji],
        k.KombiTipi          AS [kesif.kombiTipi],
        k.KombiModeli        AS [kesif.kombiModeli],
        k.OnerilenBedel      AS [kesif.onerilenBedel],
        k.TahminiIsBedeli    AS [kesif.nihaiBedel],
        k.BedelRevizeNedeni  AS [kesif.bedelRevizeNedeni],
        k.TeklifDurumu       AS [kesif.teklifDurumu],
        p.DagitimSirketi     AS [dagitim.sirket],
        p.DagitimTakipNo     AS [dagitim.takipNo],
        p.BasvuruTarihi      AS [dagitim.basvuruTarihi],
        JSON_QUERY((SELECT l.EskiDurum    AS eskiDurum,
                           l.YeniDurum    AS yeniDurum,
                           l.RetGerekcesi AS retGerekcesi,
                           l.IslemTarihi  AS islemTarihi,
                           l.IslemYapan   AS islemYapan
                    FROM PROJE_REVIZYON_LOG l
                    WHERE l.ProjeID = p.ProjeID
                    ORDER BY l.LogID
                    FOR JSON PATH)) AS revizyonGecmisi
 FROM PROJE_DOSYASI p
 JOIN KESIF  k ON k.KesifID  = p.KesifID
 JOIN DAIRE  d ON d.DaireID  = k.DaireID
 JOIN MUSTERI m ON m.MusteriID = d.MusteriID
 WHERE p.ProjeID = @ProjeID
 FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);

PRINT N'=== A. Üretilen proje dosyası belgesi (Proje 4) ===';
SELECT @json AS ProjeBelgesi;

-- B. Belgeyi okuma: geçerlilik, alan okuma ve dizi elemanlarını satırlara açma
PRINT N'=== B. Belgeden okuma (beklenen: GecerliJson 1, Durum Ret, TakipNo IGD-2026-00160, RetSayisi 2) ===';
SELECT ISJSON(@json)                               AS GecerliJson,
       JSON_VALUE(@json, '$.durum')                AS Durum,
       JSON_VALUE(@json, '$.musteri.adSoyad')      AS Musteri,
       JSON_VALUE(@json, '$.dagitim.takipNo')      AS TakipNo,
       (SELECT COUNT(*)
        FROM OPENJSON(@json, '$.revizyonGecmisi') WITH (yeniDurum NVARCHAR(15) '$.yeniDurum')
        WHERE yeniDurum = N'Ret')                  AS RetSayisi;

PRINT N'=== B2. Revizyon geçmişi satırlara açıldı (beklenen: 6 satır) ===';
SELECT eskiDurum, yeniDurum, retGerekcesi, islemTarihi
FROM OPENJSON(@json, '$.revizyonGecmisi')
     WITH (eskiDurum    NVARCHAR(15)  '$.eskiDurum',
           yeniDurum    NVARCHAR(15)  '$.yeniDurum',
           retGerekcesi NVARCHAR(500) '$.retGerekcesi',
           islemTarihi  DATETIME2(0)  '$.islemTarihi');
GO

-- C. Esnek şemalı alan örneği: keşfin tesisat türüne göre değişen teknik detayları JSON sütununda.
--    Kalıcı tabloyu değiştirmemek için geçici tablo kullanılır.
CREATE TABLE #KesifTeknikDetay (
    KesifID     INT           NOT NULL PRIMARY KEY,
    TeknikDetay NVARCHAR(MAX) NOT NULL CHECK (ISJSON(TeknikDetay) = 1)
);

INSERT INTO #KesifTeknikDetay (KesifID, TeknikDetay)
VALUES (14, N'{"kesifId":14,"tesisatTuru":"Bina Kolon","notlar":"A blok kolon hattı yenileme","kolonHatti":{"blok":"A","katSayisi":5,"bagimsizBolumSayisi":10,"mevcutBoruCapi":"1 inç","yeniBoruCapi":"1 1/4 inç","tahminiUzunlukMetre":42},"sayacGruplari":[{"konum":"Zemin kat giriş","sayacAdedi":5},{"konum":"Bodrum","sayacAdedi":5}]}');

PRINT N'=== C. JSON sütunundan okuma (beklenen: KatSayisi 5, MevcutBoruCapi 1 inç, ToplamSayac 10) ===';
SELECT t.KesifID,
       JSON_VALUE(t.TeknikDetay, '$.kolonHatti.katSayisi')      AS KatSayisi,
       JSON_VALUE(t.TeknikDetay, '$.kolonHatti.mevcutBoruCapi') AS MevcutBoruCapi,
       (SELECT SUM(sayacAdedi)
        FROM OPENJSON(t.TeknikDetay, '$.sayacGruplari') WITH (sayacAdedi INT '$.sayacAdedi')) AS ToplamSayac
FROM #KesifTeknikDetay t;

PRINT N'=== C2. Geçersiz JSON reddedilir ===';
BEGIN TRY
    INSERT INTO #KesifTeknikDetay (KesifID, TeknikDetay) VALUES (15, N'{bozuk json');
    PRINT N'C2 KALDI: geçersiz JSON kabul edildi';
END TRY
BEGIN CATCH
    PRINT N'C2 GEÇTİ: Geçersiz JSON CHECK kısıtıyla reddedildi -> ' + ERROR_MESSAGE();
END CATCH;

DROP TABLE #KesifTeknikDetay;
GO

-- D. ÖNERİ (UYGULANMADI): Esnek teknik detayların kalıcı olarak saklanması gerekirse KESIF tablosuna
--    tek bir JSON sütunu eklenir; ek veritabanı ve senkronizasyon gerekmez.
-- ALTER TABLE KESIF ADD TeknikDetay NVARCHAR(MAX) NULL
--     CONSTRAINT CK_KESIF_TeknikDetay_Json CHECK (TeknikDetay IS NULL OR ISJSON(TeknikDetay) = 1);