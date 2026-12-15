-- =====================================================================
-- Gültepe Doğalgaz Mühendislik - VTYS II 10. Hafta: Trigger ve Transaction
-- Microsoft SQL Server 2016 SP1+ (CREATE OR ALTER; yeniden çalıştırılabilir)
-- Çalıştırma sırası: gultepe_dogalgaz_sqlserver.sql -> hafta9_view_sp.sql -> bu dosya
-- Not: gultepe_dogalgaz_sqlserver.sql yeniden çalıştırılırsa tablolarla birlikte trigger'lar da silinir;
--      bu dosya yeniden çalıştırılmalıdır.
-- =====================================================================
USE GultepeDogalgaz;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- =====================================================================
-- 1. TRIGGER'LAR
-- Kural ihlalinde: ROLLBACK TRANSACTION (işlemi geri al) + THROW (hatayı ilet).
-- Hata kodları: 50030-50034 proje, 50040-50046 keşif/daire/randevu, 50050 log
-- =====================================================================

-- İK-09: Proje dosyası yalnızca teklifi kabul edilmiş keşif için açılır.
-- Gerçek sorun: kabul edilmeyen teklif için çizim ve dağıtım başvurusu yapılıp emek boşa gitmesin.
CREATE OR ALTER TRIGGER trg_ProjeDosyasiAcilis
ON PROJE_DOSYASI
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN KESIF k ON k.KesifID = i.KesifID
               WHERE k.TeklifDurumu <> N'Kabul Edildi')
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50034, N'Proje dosyası yalnızca teklifi Kabul Edildi olan keşif için açılabilir (İK-09).', 1;
    END;
END;
GO

-- İK-10, 12, 13, 17, 18: Proje durumu değişikliğinin tek denetim ve kayıt noktası.
--  * Durum yalnızca sp_ProjeDurumGuncelle üzerinden değişebilir (prosedür SESSION_CONTEXT'e rolü yazar).
--  * Geçiş sırası denetlenir; Ret için gerekçe, Gaz Açıldı için Yapıldı sonuçlu randevu aranır.
--  * Her durum değişikliği log tablosuna otomatik yazılır (elle log girişine gerek yoktur).
-- Gerçek sorun: tabloya doğrudan UPDATE yazan biri kuralları atlayamasın, log asla eksik kalmasın.
CREATE OR ALTER TRIGGER trg_ProjeDurumDegisimi
ON PROJE_DOSYASI
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(Durum) RETURN;

    IF NOT EXISTS (SELECT 1 FROM inserted i JOIN deleted d ON d.ProjeID = i.ProjeID WHERE i.Durum <> d.Durum)
        RETURN;

    DECLARE @yapan NVARCHAR(20) = CAST(SESSION_CONTEXT(N'IslemYapan') AS NVARCHAR(20));
    DECLARE @ret   NVARCHAR(500) = CAST(SESSION_CONTEXT(N'RetGerekcesi') AS NVARCHAR(500));

    IF @yapan IS NULL
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50030, N'Proje durumu yalnızca sp_ProjeDurumGuncelle prosedürüyle değiştirilebilir (İK-17, İK-18).', 1;
    END;

    IF EXISTS (SELECT 1
               FROM inserted i JOIN deleted d ON d.ProjeID = i.ProjeID
               WHERE i.Durum <> d.Durum
                 AND NOT EXISTS (SELECT 1
                                 FROM (VALUES (N'Çizimde',   N'Dağıtımda'),
                                              (N'Dağıtımda', N'Onaylandı'),
                                              (N'Dağıtımda', N'Ret'),
                                              (N'Ret',       N'Çizimde'),
                                              (N'Onaylandı', N'Gaz Açıldı')) AS g (Eski, Yeni)
                                 WHERE g.Eski = d.Durum AND g.Yeni = i.Durum))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50031, N'Geçersiz durum geçişi (İK-10).', 1;
    END;

    IF EXISTS (SELECT 1
               FROM inserted i JOIN deleted d ON d.ProjeID = i.ProjeID
               WHERE i.Durum <> d.Durum AND i.Durum = N'Gaz Açıldı'
                 AND NOT EXISTS (SELECT 1 FROM RANDEVU r
                                 WHERE r.ProjeID = i.ProjeID AND r.RandevuTuru = N'Gaz Açım' AND r.Sonuc = N'Yapıldı'))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50032, N'Gaz Açıldı için sonucu Yapıldı olan bir gaz açım randevusu gereklidir (İK-13).', 1;
    END;

    IF (@ret IS NULL OR LEN(LTRIM(RTRIM(@ret))) = 0)
       AND EXISTS (SELECT 1 FROM inserted i JOIN deleted d ON d.ProjeID = i.ProjeID
                   WHERE i.Durum <> d.Durum AND i.Durum = N'Ret')
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50033, N'Ret durumu için ret gerekçesi zorunludur (İK-12).', 1;
    END;

    INSERT INTO PROJE_REVIZYON_LOG (ProjeID, EskiDurum, YeniDurum, RetGerekcesi, IslemYapan)
    SELECT i.ProjeID, d.Durum, i.Durum,
           CASE WHEN i.Durum = N'Ret' THEN @ret END, @yapan
    FROM inserted i JOIN deleted d ON d.ProjeID = i.ProjeID
    WHERE i.Durum <> d.Durum;
END;
GO

-- İK-17: Log kayıtları değiştirilemez ve silinemez (denetim izi).
CREATE OR ALTER TRIGGER trg_LogDegistirilemez
ON PROJE_REVIZYON_LOG
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 50050, N'Revizyon log kayıtları değiştirilemez ve silinemez (İK-17).', 1;
END;
GO

-- İK-04, 05, 06, 08: Keşif kuralları.
--  * Bina Kolon işinde kombi tipi Yok olmalı; Bireysel işte petek metrajı > 0 olmalı.
--  * Otomatik öneri bedeli yalnızca Bireysel türde bulunabilir.
--  * Teklif Kabul Edildikten sonra nihai bedel değiştirilemez (müşteriye verilen fiyat sabit kalır).
CREATE OR ALTER TRIGGER trg_KesifKurallari
ON KESIF
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted i JOIN DAIRE d ON d.DaireID = i.DaireID
               WHERE d.TesisatTuru = N'Bina Kolon' AND i.KombiTipi <> N'Yok')
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50040, N'Bina Kolon işlerinde kombi tipi Yok olmalıdır (İK-04).', 1;
    END;

    IF EXISTS (SELECT 1 FROM inserted i JOIN DAIRE d ON d.DaireID = i.DaireID
               WHERE d.TesisatTuru = N'Bireysel' AND i.PetekMetraji <= 0)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50041, N'Bireysel tesisatta petek metrajı sıfırdan büyük olmalıdır (İK-05).', 1;
    END;

    IF EXISTS (SELECT 1 FROM inserted i JOIN DAIRE d ON d.DaireID = i.DaireID
               WHERE d.TesisatTuru <> N'Bireysel' AND i.OnerilenBedel IS NOT NULL)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50042, N'Otomatik bedel önerisi yalnızca Bireysel tesisat için üretilir (İK-06).', 1;
    END;

    IF EXISTS (SELECT 1 FROM inserted i JOIN deleted dl ON dl.KesifID = i.KesifID
               WHERE dl.TeklifDurumu = N'Kabul Edildi' AND i.TahminiIsBedeli <> dl.TahminiIsBedeli)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50043, N'Teklif kabul edildikten sonra bedel değiştirilemez (İK-08).', 1;
    END;
END;
GO

-- Tesisat türü sonradan değiştirilirse mevcut keşiflerle çelişmemelidir (İK-04, 05, 06).
CREATE OR ALTER TRIGGER trg_DaireTesisatTuruKontrol
ON DAIRE
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(TesisatTuru) RETURN;

    IF EXISTS (SELECT 1 FROM inserted i JOIN KESIF k ON k.DaireID = i.DaireID
               WHERE (i.TesisatTuru = N'Bina Kolon' AND k.KombiTipi <> N'Yok')
                  OR (i.TesisatTuru = N'Bireysel'   AND k.PetekMetraji <= 0)
                  OR (i.TesisatTuru <> N'Bireysel'  AND k.OnerilenBedel IS NOT NULL))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50044, N'Tesisat türü, birime ait mevcut keşiflerle çelişiyor (İK-04, 05, 06).', 1;
    END;
END;
GO

-- İK-16 ve İK-19: Randevu kuralları (uygulama veya elle yapılan doğrudan INSERT/UPDATE için güvenlik ağı).
--  * Bekleyen gaz açım randevusu yalnızca Onaylandı durumundaki projeye verilir.
--  * Randevudaki tesisat birimi, projenin keşfindeki tesisat birimiyle aynı olmalıdır.
CREATE OR ALTER TRIGGER trg_RandevuKurallari
ON RANDEVU
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted i
               WHERE i.RandevuTuru = N'Gaz Açım' AND i.Sonuc = N'Bekliyor'
                 AND NOT EXISTS (SELECT 1 FROM PROJE_DOSYASI p
                                 WHERE p.ProjeID = i.ProjeID AND p.Durum = N'Onaylandı'))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50045, N'Bekleyen gaz açım randevusu yalnızca Onaylandı durumundaki projeye verilebilir (İK-16).', 1;
    END;

    IF EXISTS (SELECT 1 FROM inserted i
               JOIN PROJE_DOSYASI p ON p.ProjeID = i.ProjeID
               JOIN KESIF k ON k.KesifID = p.KesifID
               WHERE k.DaireID <> i.DaireID)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50046, N'Randevudaki tesisat birimi, projenin tesisat birimiyle aynı olmalıdır (İK-19).', 1;
    END;
END;
GO

-- =====================================================================
-- 2. STORED PROCEDURE GÜNCELLEMESİ: log yazımı trigger'a taşındı
-- sp_ProjeDurumGuncelle artık log yazmaz; rolü ve ret gerekçesini SESSION_CONTEXT ile trigger'a iletir.
-- =====================================================================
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

        -- Rol ve gerekçe trigger'a iletilir; log kaydını trg_ProjeDurumDegisimi yazar
        EXEC sp_set_session_context @key = N'IslemYapan',   @value = @IslemYapan;
        EXEC sp_set_session_context @key = N'RetGerekcesi', @value = @RetGerekcesi;

        UPDATE PROJE_DOSYASI
        SET Durum = @YeniDurum, DagitimSirketi = @Sirket, DagitimTakipNo = @TakipNo,
            BasvuruTarihi = @Basvuru, OnayTarihi = @Onay
        WHERE ProjeID = @ProjeID;

        EXEC sp_set_session_context @key = N'IslemYapan',   @value = NULL;
        EXEC sp_set_session_context @key = N'RetGerekcesi', @value = NULL;

        IF @sahip = 1 COMMIT TRANSACTION;

        IF @sahip = 1
            SELECT ProjeID, Durum, DagitimSirketi, DagitimTakipNo, BasvuruTarihi, OnayTarihi
            FROM PROJE_DOSYASI WHERE ProjeID = @ProjeID;
    END TRY
    BEGIN CATCH
        IF @sahip = 1 AND @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        EXEC sp_set_session_context @key = N'IslemYapan',   @value = NULL;
        EXEC sp_set_session_context @key = N'RetGerekcesi', @value = NULL;
        THROW;
    END CATCH;
END;
GO

-- =====================================================================
-- 3. TRANSACTION SENARYOSU: yeni müşteri + tesisat birimi + keşif randevusu bir bütündür.
-- Üç kayıttan biri başarısız olursa (ör. abone no tekrarı, randevu çakışması) hiçbiri kaydedilmez;
-- böylece telefonda alınan bir iş talebi yarım kalıp "yetim müşteri" kaydı bırakmaz.
-- =====================================================================
CREATE OR ALTER PROCEDURE sp_YeniKesifKaydiAc
    @AdSoyad           NVARCHAR(100),
    @Telefon           NVARCHAR(20),
    @Adres             NVARCHAR(250),
    @RandevuTarihSaat  DATETIME2(0),
    @Ilce              NVARCHAR(50)  = NULL,
    @TesisatTuru       NVARCHAR(15)  = N'Bireysel',
    @AboneNo           NVARCHAR(20)  = NULL,
    @TesisatNo         NVARCHAR(20)  = NULL,
    @Notlar            NVARCHAR(500) = NULL,
    @MusteriID         INT = NULL OUTPUT,
    @DaireID           INT = NULL OUTPUT,
    @RandevuID         INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @sahip BIT = CASE WHEN @@TRANCOUNT = 0 THEN 1 ELSE 0 END;

    BEGIN TRY
        IF @sahip = 1 BEGIN TRANSACTION;

        INSERT INTO MUSTERI (AdSoyad, Telefon) VALUES (@AdSoyad, @Telefon);
        SET @MusteriID = CAST(SCOPE_IDENTITY() AS INT);

        INSERT INTO DAIRE (MusteriID, Adres, Ilce, TesisatTuru, AboneNo, TesisatNo)
        VALUES (@MusteriID, @Adres, @Ilce, @TesisatTuru, @AboneNo, @TesisatNo);
        SET @DaireID = CAST(SCOPE_IDENTITY() AS INT);

        EXEC sp_RandevuOlustur @DaireID = @DaireID, @RandevuTuru = N'Keşif',
                               @RandevuTarihSaat = @RandevuTarihSaat, @Notlar = @Notlar,
                               @YeniRandevuID = @RandevuID OUTPUT;

        IF @sahip = 1 COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @sahip = 1 AND @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @MusteriID = NULL; SET @DaireID = NULL; SET @RandevuID = NULL;
        THROW;
    END CATCH;
END;
GO