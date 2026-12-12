-- =====================================================================
-- Gültepe Doğalgaz Mühendislik - VTYS II 9. Hafta: View ve Stored Procedure
-- Microsoft SQL Server 2016 SP1+ (CREATE OR ALTER kullanılır; yeniden çalıştırılabilir)
-- Önce gultepe_dogalgaz_sqlserver.sql çalıştırılmış olmalıdır.
-- =====================================================================
USE GultepeDogalgaz;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- =====================================================================
-- 1. VIEW'LAR
-- =====================================================================

-- İhtiyaç (R2): Dağıtım şirketinden cevap bekleyen projeler ve bekleme süresi.
-- Kullanıcı: Yetkili Mühendis (haftalık takip). Müşteriyi aramak için telefon da gösterilir.
CREATE OR ALTER VIEW vw_OnayBekleyenProjeler AS
SELECT p.ProjeID, p.DagitimSirketi, p.DagitimTakipNo, p.BasvuruTarihi,
       DATEDIFF(DAY, p.BasvuruTarihi, CAST(GETDATE() AS DATE)) AS BeklemeGunu,
       m.MusteriID, m.AdSoyad AS MusteriAdSoyad, m.Telefon,
       d.Adres, d.Ilce, d.TesisatTuru
FROM PROJE_DOSYASI p
JOIN KESIF  k ON k.KesifID  = p.KesifID
JOIN DAIRE  d ON d.DaireID  = k.DaireID
JOIN MUSTERI m ON m.MusteriID = d.MusteriID
WHERE p.Durum = N'Dağıtımda';
GO

-- İhtiyaç (R3, K4): Şu an Ret durumunda olan projeler, kaç kez reddedildiği ve son ret gerekçesi.
-- Kullanıcı: Yetkili Mühendis (revizyon önceliği). RetSayisi >= 2 olanlar tekrarlayan ret alıyor demektir.
CREATE OR ALTER VIEW vw_ReddedilenProjeler AS
SELECT p.ProjeID, p.DagitimSirketi, p.DagitimTakipNo,
       m.AdSoyad AS MusteriAdSoyad, m.Telefon, d.Adres, d.TesisatTuru,
       rs.RetSayisi, rs.SonRetTarihi, sr.RetGerekcesi AS SonRetGerekcesi
FROM PROJE_DOSYASI p
JOIN KESIF  k ON k.KesifID  = p.KesifID
JOIN DAIRE  d ON d.DaireID  = k.DaireID
JOIN MUSTERI m ON m.MusteriID = d.MusteriID
CROSS APPLY (SELECT COUNT(*) AS RetSayisi, MAX(l.IslemTarihi) AS SonRetTarihi
             FROM PROJE_REVIZYON_LOG l
             WHERE l.ProjeID = p.ProjeID AND l.YeniDurum = N'Ret') rs
CROSS APPLY (SELECT TOP (1) l.RetGerekcesi
             FROM PROJE_REVIZYON_LOG l
             WHERE l.ProjeID = p.ProjeID AND l.YeniDurum = N'Ret'
             ORDER BY l.IslemTarihi DESC, l.LogID DESC) sr
WHERE p.Durum = N'Ret';
GO

-- İhtiyaç (randevu çakışması/unutulma sorunu): Sonucu henüz girilmemiş (Bekliyor) randevular.
-- Zamanı geçmiş olanlar "Gecikmiş" işaretlenir; böylece unutulan randevu fark edilir.
-- Kullanıcı: Ofis Asistanı ve Yetkili Mühendis.
CREATE OR ALTER VIEW vw_AktifRandevular AS
SELECT r.RandevuID, r.RandevuTuru, r.RandevuTarihSaat,
       CASE WHEN r.RandevuTarihSaat < SYSDATETIME() THEN N'Gecikmiş' ELSE N'Planlı' END AS ZamanDurumu,
       m.AdSoyad AS MusteriAdSoyad, m.Telefon, d.Adres, d.Ilce, r.ProjeID, r.Notlar
FROM RANDEVU r
JOIN DAIRE  d ON d.DaireID  = r.DaireID
JOIN MUSTERI m ON m.MusteriID = d.MusteriID
WHERE r.Sonuc = N'Bekliyor';
GO

-- İhtiyaç (R5): Sistemin önerdiği bedel ile mühendisin verdiği nihai bedel arasındaki fark.
-- Yalnızca öneri üretilen (Bireysel) keşifleri kapsar. Kullanıcı: Yetkili Mühendis (fiyat politikası).
CREATE OR ALTER VIEW vw_BedelSapmaRaporu AS
SELECT k.KesifID, k.KesifTarihi, d.TesisatTuru, k.KombiTipi, k.PetekMetraji,
       k.OnerilenBedel, k.TahminiIsBedeli,
       k.TahminiIsBedeli - k.OnerilenBedel AS SapmaTutari,
       CAST(ROUND((k.TahminiIsBedeli - k.OnerilenBedel) * 100.0 / NULLIF(k.OnerilenBedel, 0), 1) AS DECIMAL(6,1)) AS SapmaYuzde,
       k.BedelRevizeNedeni, k.TeklifDurumu
FROM KESIF k
JOIN DAIRE d ON d.DaireID = k.DaireID
WHERE k.OnerilenBedel IS NOT NULL;
GO

-- =====================================================================
-- 2. STORED PROCEDURE'LER
-- Hata kodları (THROW): 50001-50008 randevu, 50010-50015 proje durumu, 50020-50022 gaz açımı
-- =====================================================================

-- Amaç: Randevuyu tüm iş kurallarını kontrol ederek oluşturmak (İK-15, 16, 19).
-- Kullanıcı: Ofis Asistanı. Parametreler: @DaireID, @RandevuTuru, @RandevuTarihSaat, @ProjeID, @Notlar.
CREATE OR ALTER PROCEDURE sp_RandevuOlustur
    @DaireID           INT,
    @RandevuTuru       NVARCHAR(10),
    @RandevuTarihSaat  DATETIME2(0),
    @ProjeID           INT = NULL,
    @Notlar            NVARCHAR(500) = NULL,
    @YeniRandevuID     INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM DAIRE WHERE DaireID = @DaireID)
        THROW 50001, N'Tesisat birimi bulunamadı.', 1;
    IF @RandevuTuru IS NULL OR @RandevuTuru NOT IN (N'Keşif', N'Gaz Açım')
        THROW 50002, N'Randevu türü Keşif veya Gaz Açım olmalıdır.', 1;
    IF @RandevuTarihSaat IS NULL
        THROW 50008, N'Randevu tarihi ve saati zorunludur.', 1;
    IF @RandevuTuru = N'Keşif' AND @ProjeID IS NOT NULL
        THROW 50003, N'Keşif randevusunda proje numarası boş olmalıdır.', 1;

    IF @RandevuTuru = N'Gaz Açım'
    BEGIN
        IF @ProjeID IS NULL
            THROW 50004, N'Gaz Açım randevusunda proje numarası zorunludur.', 1;
        IF NOT EXISTS (SELECT 1 FROM PROJE_DOSYASI WHERE ProjeID = @ProjeID AND Durum = N'Onaylandı')
            THROW 50005, N'Gaz açım randevusu yalnızca Onaylandı durumundaki projeye verilebilir (İK-16).', 1;
        IF NOT EXISTS (SELECT 1 FROM PROJE_DOSYASI p JOIN KESIF k ON k.KesifID = p.KesifID
                       WHERE p.ProjeID = @ProjeID AND k.DaireID = @DaireID)
            THROW 50006, N'Seçilen proje bu tesisat birimine ait değil (İK-19).', 1;
    END;

    IF EXISTS (SELECT 1 FROM RANDEVU WHERE Sonuc = N'Bekliyor' AND RandevuTarihSaat = @RandevuTarihSaat)
        THROW 50007, N'Bu tarih ve saatte zaten aktif bir randevu var (İK-15).', 1;

    INSERT INTO RANDEVU (DaireID, ProjeID, RandevuTuru, RandevuTarihSaat, Sonuc, Notlar)
    VALUES (@DaireID, @ProjeID, @RandevuTuru, @RandevuTarihSaat, N'Bekliyor', @Notlar);
    SET @YeniRandevuID = CAST(SCOPE_IDENTITY() AS INT);

    SELECT RandevuID, DaireID, ProjeID, RandevuTuru, RandevuTarihSaat, Sonuc, Notlar
    FROM RANDEVU WHERE RandevuID = @YeniRandevuID;
END;
GO

-- Amaç: Proje durumunu kurallara uygun değiştirmek ve her değişikliği log'a yazmak
-- (İK-10, 11, 12, 13, 17, 18). Durum güncellemesi ve log kaydı tek transaction'dadır.
-- Kullanıcı: Yetkili Mühendis. Başka bir prosedürün transaction'ı içinden de çağrılabilir.
CREATE OR ALTER PROCEDURE sp_ProjeDurumGuncelle
    @ProjeID         INT,
    @YeniDurum       NVARCHAR(15),
    @IslemYapan      NVARCHAR(20),
    @RetGerekcesi    NVARCHAR(500) = NULL,
    @DagitimSirketi  NVARCHAR(10)  = NULL,
    @DagitimTakipNo  NVARCHAR(30)  = NULL,
    @BasvuruTarihi   DATE          = NULL,
    @OnayTarihi      DATE          = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @sahip BIT = CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;
    DECLARE @EskiDurum NVARCHAR(15), @Sirket NVARCHAR(10), @TakipNo NVARCHAR(30), @Basvuru DATE, @Onay DATE;
    DECLARE @mesaj NVARCHAR(200);

    BEGIN TRY
        IF @sahip = 1 BEGIN TRANSACTION;

        IF ISNULL(@IslemYapan, N'') <> N'Yetkili Mühendis'
            THROW 50010, N'Proje durumunu yalnızca Yetkili Mühendis değiştirebilir (İK-18).', 1;

        -- Satırı kilitleyerek eşzamanlı değişikliği engelle
        SELECT @EskiDurum = Durum,
               @Sirket  = COALESCE(@DagitimSirketi, DagitimSirketi),
               @TakipNo = COALESCE(@DagitimTakipNo, DagitimTakipNo),
               @Basvuru = COALESCE(@BasvuruTarihi, BasvuruTarihi),
               @Onay    = COALESCE(@OnayTarihi, OnayTarihi)
        FROM PROJE_DOSYASI WITH (UPDLOCK, HOLDLOCK)
        WHERE ProjeID = @ProjeID;

        IF @EskiDurum IS NULL
            THROW 50011, N'Proje dosyası bulunamadı.', 1;

        IF NOT EXISTS (SELECT 1
                       FROM (VALUES (N'Çizimde',   N'Dağıtımda'),
                                    (N'Dağıtımda', N'Onaylandı'),
                                    (N'Dağıtımda', N'Ret'),
                                    (N'Ret',       N'Çizimde'),
                                    (N'Onaylandı', N'Gaz Açıldı')) AS g (Eski, Yeni)
                       WHERE g.Eski = @EskiDurum AND g.Yeni = @YeniDurum)
        BEGIN
            SET @mesaj = CONCAT(N'Geçersiz durum geçişi: ', @EskiDurum, N' → ', @YeniDurum, N' (İK-10).');
            THROW 50012, @mesaj, 1;
        END;

        IF @YeniDurum = N'Dağıtımda' AND (@Sirket IS NULL OR @TakipNo IS NULL OR @Basvuru IS NULL)
            THROW 50013, N'Dağıtımda durumu için dağıtım şirketi, takip numarası ve başvuru tarihi gereklidir (İK-11).', 1;

        IF @YeniDurum = N'Ret' AND (@RetGerekcesi IS NULL OR LEN(LTRIM(RTRIM(@RetGerekcesi))) = 0)
            THROW 50014, N'Ret durumu için ret gerekçesi zorunludur (İK-12).', 1;

        IF @YeniDurum = N'Onaylandı' AND @Onay IS NULL
            SET @Onay = CAST(GETDATE() AS DATE);

        IF @YeniDurum = N'Gaz Açıldı'
           AND NOT EXISTS (SELECT 1 FROM RANDEVU
                           WHERE ProjeID = @ProjeID AND RandevuTuru = N'Gaz Açım' AND Sonuc = N'Yapıldı')
            THROW 50015, N'Gaz Açıldı için sonucu Yapıldı olan bir gaz açım randevusu gereklidir (İK-13).', 1;

        UPDATE PROJE_DOSYASI
        SET Durum = @YeniDurum, DagitimSirketi = @Sirket, DagitimTakipNo = @TakipNo,
            BasvuruTarihi = @Basvuru, OnayTarihi = @Onay
        WHERE ProjeID = @ProjeID;

        INSERT INTO PROJE_REVIZYON_LOG (ProjeID, EskiDurum, YeniDurum, RetGerekcesi, IslemYapan)
        VALUES (@ProjeID, @EskiDurum, @YeniDurum,
                CASE WHEN @YeniDurum = N'Ret' THEN @RetGerekcesi END, @IslemYapan);

        IF @sahip = 1 COMMIT TRANSACTION;

        IF @sahip = 1
            SELECT ProjeID, Durum, DagitimSirketi, DagitimTakipNo, BasvuruTarihi, OnayTarihi
            FROM PROJE_DOSYASI WHERE ProjeID = @ProjeID;
    END TRY
    BEGIN CATCH
        IF @sahip = 1 AND @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- Amaç: Gaz açımını tek işlemde tamamlamak: randevu sonucu Yapıldı + proje durumu Gaz Açıldı + log.
-- Adımlardan biri başarısız olursa hepsi geri alınır (transaction). Kullanıcı: Yetkili Mühendis.
CREATE OR ALTER PROCEDURE sp_GazAcimiTamamla
    @RandevuID   INT,
    @IslemYapan  NVARCHAR(20),
    @Notlar      NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @sahip BIT = CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;
    DECLARE @ProjeID INT, @Tur NVARCHAR(10), @Sonuc NVARCHAR(10);

    BEGIN TRY
        IF @sahip = 1 BEGIN TRANSACTION;

        SELECT @ProjeID = ProjeID, @Tur = RandevuTuru, @Sonuc = Sonuc
        FROM RANDEVU WITH (UPDLOCK, HOLDLOCK)
        WHERE RandevuID = @RandevuID;

        IF @Tur IS NULL
            THROW 50020, N'Randevu bulunamadı.', 1;
        IF @Tur <> N'Gaz Açım'
            THROW 50021, N'Yalnızca Gaz Açım randevusu tamamlanabilir.', 1;
        IF @Sonuc <> N'Bekliyor'
            THROW 50022, N'Yalnızca Bekliyor durumundaki randevu tamamlanabilir.', 1;

        UPDATE RANDEVU SET Sonuc = N'Yapıldı', Notlar = COALESCE(@Notlar, Notlar)
        WHERE RandevuID = @RandevuID;

        EXEC sp_ProjeDurumGuncelle @ProjeID = @ProjeID, @YeniDurum = N'Gaz Açıldı', @IslemYapan = @IslemYapan;

        IF @sahip = 1 COMMIT TRANSACTION;

        SELECT p.ProjeID, p.Durum AS ProjeDurumu, r.RandevuID, r.Sonuc AS RandevuSonucu
        FROM PROJE_DOSYASI p JOIN RANDEVU r ON r.ProjeID = p.ProjeID
        WHERE r.RandevuID = @RandevuID;
    END TRY
    BEGIN CATCH
        IF @sahip = 1 AND @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO
