-- =====================================================================
-- 10. Hafta: Trigger ve Transaction testleri (SQL Server)
-- Önce hafta10_trigger_transaction.sql çalıştırılmış olmalıdır.
-- İpucu: çıktının tek bölmede görünmesi için çalıştırmadan önce Ctrl+T (Results to Text) seçin.
-- Test kendi kayıtlarını oluşturur ve siler; örnek veriyi kalıcı olarak değiştirmez.
-- Bu dosya iki bölümdür: A (trigger testleri) ve B (transaction, COMMIT ve ROLLBACK testleri).
-- =====================================================================
USE GultepeDogalgaz;
GO
SET NOCOUNT ON;
DECLARE @gecen INT = 0, @kalan INT = 0;
DECLARE @m INT, @d INT, @k INT, @p INT, @sayi INT, @hata INT;
DECLARE @m0 INT, @d0 INT, @r0 INT, @m1 INT, @d1 INT, @r1 INT, @mt INT;

SELECT @m0 = COUNT(*) FROM MUSTERI;
SELECT @d0 = COUNT(*) FROM DAIRE;
SELECT @r0 = COUNT(*) FROM RANDEVU;

PRINT N'=== A. TRIGGER TESTLERİ ===';

BEGIN TRY
    INSERT INTO KESIF (DaireID, KesifTarihi, PetekMetraji, KombiTipi, TahminiIsBedeli) VALUES (16, '2026-12-05', 0, N'Klasik', 1000);
    PRINT N'A1 KALDI: hata bekleniyordu (İK-04 Bina Kolon işinde kombi tipi Yok dışında olamaz)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50040
    BEGIN PRINT N'A1 GEÇTİ: İK-04 Bina Kolon işinde kombi tipi Yok dışında olamaz -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A1 KALDI: beklenen hata 50040, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;


BEGIN TRY
    INSERT INTO KESIF (DaireID, KesifTarihi, PetekMetraji, KombiTipi, TahminiIsBedeli) VALUES (2, '2026-12-05', 0, N'Klasik', 1000);
    PRINT N'A2 KALDI: hata bekleniyordu (İK-05 Bireysel tesisatta petek metrajı 0 olamaz)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50041
    BEGIN PRINT N'A2 GEÇTİ: İK-05 Bireysel tesisatta petek metrajı 0 olamaz -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A2 KALDI: beklenen hata 50041, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;


BEGIN TRY
    INSERT INTO KESIF (DaireID, KesifTarihi, PetekMetraji, KombiTipi, OnerilenBedel, TahminiIsBedeli) VALUES (15, '2026-12-05', 10, N'Yok', 1000, 1000);
    PRINT N'A3 KALDI: hata bekleniyordu (İK-06 Ticari işte otomatik öneri bedeli olamaz)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50042
    BEGIN PRINT N'A3 GEÇTİ: İK-06 Ticari işte otomatik öneri bedeli olamaz -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A3 KALDI: beklenen hata 50042, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;


BEGIN TRY
    UPDATE KESIF SET TahminiIsBedeli = 28000 WHERE KesifID = 1;
    PRINT N'A4 KALDI: hata bekleniyordu (İK-08 Kabul edilmiş teklifte bedel değiştirilemez)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50043
    BEGIN PRINT N'A4 GEÇTİ: İK-08 Kabul edilmiş teklifte bedel değiştirilemez -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A4 KALDI: beklenen hata 50043, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;


BEGIN TRY
    UPDATE KESIF SET TahminiIsBedeli = 24000, BedelRevizeNedeni = N'Test' WHERE KesifID = 12;
    UPDATE KESIF SET TahminiIsBedeli = 25750, BedelRevizeNedeni = NULL WHERE KesifID = 12;
    PRINT N'A5 GEÇTİ: Teklif Verildi durumundaki keşifte bedel değiştirilebilir (sonra eski haline getirilir)'; SET @gecen = @gecen + 1;
END TRY
BEGIN CATCH
    PRINT N'A5 KALDI: Teklif Verildi durumundaki keşifte bedel değiştirilebilir (sonra eski haline getirilir) -> ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1;
END CATCH;


BEGIN TRY
    INSERT INTO PROJE_DOSYASI (KesifID) VALUES (12);
    PRINT N'A6 KALDI: hata bekleniyordu (İK-09 Kabul edilmemiş keşif için proje dosyası açılamaz)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50034
    BEGIN PRINT N'A6 GEÇTİ: İK-09 Kabul edilmemiş keşif için proje dosyası açılamaz -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A6 KALDI: beklenen hata 50034, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;


BEGIN TRY
    INSERT INTO RANDEVU (DaireID, ProjeID, RandevuTuru, RandevuTarihSaat, Sonuc) VALUES (11, 8, N'Gaz Açım', '2031-08-01 10:00', N'Bekliyor');
    PRINT N'A7 KALDI: hata bekleniyordu (İK-16 Onaylanmamış projeye bekleyen gaz açım randevusu eklenemez (doğrudan INSERT))'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50045
    BEGIN PRINT N'A7 GEÇTİ: İK-16 Onaylanmamış projeye bekleyen gaz açım randevusu eklenemez (doğrudan INSERT) -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A7 KALDI: beklenen hata 50045, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;


BEGIN TRY
    INSERT INTO RANDEVU (DaireID, ProjeID, RandevuTuru, RandevuTarihSaat, Sonuc) VALUES (1, 3, N'Gaz Açım', '2031-08-02 10:00', N'Bekliyor');
    PRINT N'A8 KALDI: hata bekleniyordu (İK-19 Randevudaki daire projenin dairesiyle aynı olmalı)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50046
    BEGIN PRINT N'A8 GEÇTİ: İK-19 Randevudaki daire projenin dairesiyle aynı olmalı -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A8 KALDI: beklenen hata 50046, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;


BEGIN TRY
    UPDATE PROJE_DOSYASI SET Durum = N'Ret' WHERE ProjeID = 5;
    PRINT N'A9 KALDI: hata bekleniyordu (İK-17/18 Proje durumu SP dışında doğrudan değiştirilemez)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50030
    BEGIN PRINT N'A9 GEÇTİ: İK-17/18 Proje durumu SP dışında doğrudan değiştirilemez -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A9 KALDI: beklenen hata 50030, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;


EXEC sp_set_session_context @key = N'IslemYapan', @value = N'Yetkili Mühendis';
BEGIN TRY
    UPDATE PROJE_DOSYASI SET Durum = N'Çizimde' WHERE ProjeID = 5;
    PRINT N'A10 KALDI: hata bekleniyordu (İK-10 Geçersiz durum geçişi trigger tarafından da reddedilir (Dağıtımda → Çizimde))'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50031
    BEGIN PRINT N'A10 GEÇTİ: İK-10 Geçersiz durum geçişi trigger tarafından da reddedilir (Dağıtımda → Çizimde) -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A10 KALDI: beklenen hata 50031, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;
EXEC sp_set_session_context @key = N'IslemYapan', @value = NULL;


EXEC sp_set_session_context @key = N'IslemYapan', @value = N'Yetkili Mühendis';
BEGIN TRY
    UPDATE PROJE_DOSYASI SET Durum = N'Ret' WHERE ProjeID = 5;
    PRINT N'A10b KALDI: hata bekleniyordu (İK-12 Gerekçesiz ret trigger tarafından da reddedilir)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50033
    BEGIN PRINT N'A10b GEÇTİ: İK-12 Gerekçesiz ret trigger tarafından da reddedilir -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A10b KALDI: beklenen hata 50033, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;
EXEC sp_set_session_context @key = N'IslemYapan', @value = NULL;


EXEC sp_set_session_context @key = N'IslemYapan', @value = N'Yetkili Mühendis';
BEGIN TRY
    UPDATE PROJE_DOSYASI SET Durum = N'Gaz Açıldı' WHERE ProjeID = 9;
    PRINT N'A10c KALDI: hata bekleniyordu (İK-13 Yapıldı sonuçlu randevu olmadan Gaz Açıldı olamaz)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50032
    BEGIN PRINT N'A10c GEÇTİ: İK-13 Yapıldı sonuçlu randevu olmadan Gaz Açıldı olamaz -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A10c KALDI: beklenen hata 50032, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;
EXEC sp_set_session_context @key = N'IslemYapan', @value = NULL;


BEGIN TRY
    UPDATE PROJE_REVIZYON_LOG SET RetGerekcesi = N'x' WHERE LogID = 1;
    PRINT N'A11 KALDI: hata bekleniyordu (İK-17 Log kaydı güncellenemez)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50050
    BEGIN PRINT N'A11 GEÇTİ: İK-17 Log kaydı güncellenemez -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A11 KALDI: beklenen hata 50050, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;


BEGIN TRY
    DELETE FROM PROJE_REVIZYON_LOG WHERE LogID = 1;
    PRINT N'A11b KALDI: hata bekleniyordu (İK-17 Log kaydı silinemez)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50050
    BEGIN PRINT N'A11b GEÇTİ: İK-17 Log kaydı silinemez -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A11b KALDI: beklenen hata 50050, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;


BEGIN TRY
    UPDATE DAIRE SET TesisatTuru = N'Bina Kolon' WHERE DaireID = 1;
    PRINT N'A12 KALDI: hata bekleniyordu (Tesisat türü, mevcut keşiflerle çelişecek şekilde değiştirilemez)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50044
    BEGIN PRINT N'A12 GEÇTİ: Tesisat türü, mevcut keşiflerle çelişecek şekilde değiştirilemez -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A12 KALDI: beklenen hata 50044, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;


-- A13: SP + trigger birlikte: durum değişikliği log'u otomatik oluşur, başarısız işlem log bırakmaz
INSERT INTO MUSTERI (AdSoyad, Telefon) VALUES (N'Trigger Test Müşterisi', N'0500 000 00 98');
SET @m = SCOPE_IDENTITY();
INSERT INTO DAIRE (MusteriID, Adres) VALUES (@m, N'Trigger Sok. No:1');
SET @d = SCOPE_IDENTITY();
INSERT INTO KESIF (DaireID, KesifTarihi, PetekMetraji, KombiTipi, TahminiIsBedeli, TeklifDurumu)
VALUES (@d, '2026-12-01', 10, N'Klasik', 20000, N'Kabul Edildi');
SET @k = SCOPE_IDENTITY();
INSERT INTO PROJE_DOSYASI (KesifID) VALUES (@k);
SET @p = SCOPE_IDENTITY();


BEGIN TRY
    EXEC sp_ProjeDurumGuncelle @ProjeID = @p, @YeniDurum = N'Dağıtımda', @IslemYapan = N'Yetkili Mühendis', @DagitimSirketi = N'İGDAŞ', @DagitimTakipNo = N'IGD-T10-01', @BasvuruTarihi = '2026-12-02';
    PRINT N'A13 GEÇTİ: SP ile Çizimde → Dağıtımda geçişi'; SET @gecen = @gecen + 1;
END TRY
BEGIN CATCH
    PRINT N'A13 KALDI: SP ile Çizimde → Dağıtımda geçişi -> ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1;
END CATCH;


IF (SELECT COUNT(*) FROM PROJE_REVIZYON_LOG WHERE ProjeID = @p AND EskiDurum = N'Çizimde' AND YeniDurum = N'Dağıtımda' AND IslemYapan = N'Yetkili Mühendis') = 1
BEGIN PRINT N'A13b GEÇTİ: Trigger log kaydını otomatik yazdı (1 satır, Çizimde → Dağıtımda, Yetkili Mühendis)'; SET @gecen = @gecen + 1; END
ELSE
BEGIN PRINT N'A13b KALDI: Trigger log kaydını otomatik yazdı (1 satır, Çizimde → Dağıtımda, Yetkili Mühendis)'; SET @kalan = @kalan + 1; END;


BEGIN TRY
    EXEC sp_ProjeDurumGuncelle @ProjeID = @p, @YeniDurum = N'Ret', @IslemYapan = N'Yetkili Mühendis';
    PRINT N'A13c KALDI: hata bekleniyordu (Gerekçesiz ret SP tarafından reddedilir)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50014
    BEGIN PRINT N'A13c GEÇTİ: Gerekçesiz ret SP tarafından reddedilir -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'A13c KALDI: beklenen hata 50014, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;


IF (SELECT COUNT(*) FROM PROJE_REVIZYON_LOG WHERE ProjeID = @p) = 1
BEGIN PRINT N'A13d GEÇTİ: Başarısız işlem log bırakmadı (log hâlâ 1 satır)'; SET @gecen = @gecen + 1; END
ELSE
BEGIN PRINT N'A13d KALDI: Başarısız işlem log bırakmadı (log hâlâ 1 satır)'; SET @kalan = @kalan + 1; END;


-- A13 temizliği (log değiştirilemez olduğu için trigger geçici olarak kapatılır, sonra açılır)
DISABLE TRIGGER trg_LogDegistirilemez ON PROJE_REVIZYON_LOG;
DELETE FROM PROJE_REVIZYON_LOG WHERE ProjeID = @p;
ENABLE TRIGGER trg_LogDegistirilemez ON PROJE_REVIZYON_LOG;
DELETE FROM PROJE_DOSYASI WHERE ProjeID = @p;
DELETE FROM KESIF WHERE DaireID = @d;
DELETE FROM DAIRE WHERE DaireID = @d;
DELETE FROM MUSTERI WHERE MusteriID = @m;

PRINT N'=== B. TRANSACTION, COMMIT ve ROLLBACK TESTLERİ ===';

BEGIN TRY
    EXEC sp_YeniKesifKaydiAc @AdSoyad = N'Tx Müşteri 1', @Telefon = N'0500 000 00 97', @Adres = N'Tx Sok. No:1', @RandevuTarihSaat = '2031-07-01 10:00', @Ilce = N'Kadıköy', @AboneNo = N'TX-AB-1', @TesisatNo = N'TX-TS-1', @MusteriID = @m1 OUTPUT, @DaireID = @d1 OUTPUT, @RandevuID = @r1 OUTPUT;
    PRINT N'B1 GEÇTİ: COMMIT: sp_YeniKesifKaydiAc müşteri, tesisat birimi ve keşif randevusunu birlikte kaydeder'; SET @gecen = @gecen + 1;
END TRY
BEGIN CATCH
    PRINT N'B1 KALDI: COMMIT: sp_YeniKesifKaydiAc müşteri, tesisat birimi ve keşif randevusunu birlikte kaydeder -> ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1;
END CATCH;


IF (SELECT COUNT(*) FROM MUSTERI) = @m0 + 1 AND (SELECT COUNT(*) FROM DAIRE) = @d0 + 1 AND (SELECT COUNT(*) FROM RANDEVU) = @r0 + 1
BEGIN PRINT N'B1b GEÇTİ: COMMIT sonrası üç tabloda da +1 kayıt var'; SET @gecen = @gecen + 1; END
ELSE
BEGIN PRINT N'B1b KALDI: COMMIT sonrası üç tabloda da +1 kayıt var'; SET @kalan = @kalan + 1; END;


BEGIN TRY
    EXEC sp_YeniKesifKaydiAc @AdSoyad = N'Tx Müşteri 2', @Telefon = N'0500 000 00 96', @Adres = N'Tx Sok. No:2', @RandevuTarihSaat = '2031-07-01 10:00', @AboneNo = N'TX-AB-2', @TesisatNo = N'TX-TS-2';
    PRINT N'B2 KALDI: hata bekleniyordu (ROLLBACK: randevu çakışması tüm işlemi geri alır)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50007
    BEGIN PRINT N'B2 GEÇTİ: ROLLBACK: randevu çakışması tüm işlemi geri alır -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'B2 KALDI: beklenen hata 50007, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;


IF (SELECT COUNT(*) FROM MUSTERI) = @m0 + 1 AND (SELECT COUNT(*) FROM DAIRE) = @d0 + 1 AND (SELECT COUNT(*) FROM RANDEVU) = @r0 + 1 AND NOT EXISTS (SELECT 1 FROM MUSTERI WHERE AdSoyad = N'Tx Müşteri 2')
BEGIN PRINT N'B2b GEÇTİ: ROLLBACK sonrası yetim müşteri/daire kalmadı (sayılar B1 ile aynı gibi, Tx Müşteri 2 yok)'; SET @gecen = @gecen + 1; END
ELSE
BEGIN PRINT N'B2b KALDI: ROLLBACK sonrası yetim müşteri/daire kalmadı (sayılar B1 ile aynı gibi, Tx Müşteri 2 yok)'; SET @kalan = @kalan + 1; END;


BEGIN TRY
    EXEC sp_YeniKesifKaydiAc @AdSoyad = N'Tx Müşteri 3', @Telefon = N'0500 000 00 95', @Adres = N'Tx Sok. No:3', @RandevuTarihSaat = '2031-07-02 10:00', @AboneNo = N'TX-AB-1', @TesisatNo = N'TX-TS-3';
    PRINT N'B3 KALDI: hata bekleniyordu (ROLLBACK: tekrarlayan abone no (daire adımında hata) müşteri kaydını da geri alır)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 2601
    BEGIN PRINT N'B3 GEÇTİ: ROLLBACK: tekrarlayan abone no (daire adımında hata) müşteri kaydını da geri alır -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'B3 KALDI: beklenen hata 2601, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;


IF (SELECT COUNT(*) FROM MUSTERI) = @m0 + 1 AND (SELECT COUNT(*) FROM DAIRE) = @d0 + 1 AND NOT EXISTS (SELECT 1 FROM MUSTERI WHERE AdSoyad = N'Tx Müşteri 3')
BEGIN PRINT N'B3b GEÇTİ: ROLLBACK sonrası Tx Müşteri 3 kaydı yok, sayılar değişmedi'; SET @gecen = @gecen + 1; END
ELSE
BEGIN PRINT N'B3b KALDI: ROLLBACK sonrası Tx Müşteri 3 kaydı yok, sayılar değişmedi'; SET @kalan = @kalan + 1; END;


-- B4: Elle yazılmış transaction: ROLLBACK ve COMMIT
BEGIN TRANSACTION;
INSERT INTO MUSTERI (AdSoyad, Telefon) VALUES (N'Manuel Rollback', N'0500 000 00 94');
SELECT @sayi = COUNT(*) FROM MUSTERI WHERE AdSoyad = N'Manuel Rollback';
PRINT N'B4 işlem içinde: kayıt sayısı = ' + CAST(@sayi AS NVARCHAR(10)) + N', @@TRANCOUNT = ' + CAST(@@TRANCOUNT AS NVARCHAR(10));
ROLLBACK TRANSACTION;

IF NOT EXISTS (SELECT 1 FROM MUSTERI WHERE AdSoyad = N'Manuel Rollback') AND @@TRANCOUNT = 0
BEGIN PRINT N'B4b GEÇTİ: ROLLBACK sonrası kayıt yok (@@TRANCOUNT = 0)'; SET @gecen = @gecen + 1; END
ELSE
BEGIN PRINT N'B4b KALDI: ROLLBACK sonrası kayıt yok (@@TRANCOUNT = 0)'; SET @kalan = @kalan + 1; END;


BEGIN TRANSACTION;
INSERT INTO MUSTERI (AdSoyad, Telefon) VALUES (N'Manuel Commit', N'0500 000 00 93');
COMMIT TRANSACTION;

IF EXISTS (SELECT 1 FROM MUSTERI WHERE AdSoyad = N'Manuel Commit')
BEGIN PRINT N'B4c GEÇTİ: COMMIT sonrası kayıt kalıcı'; SET @gecen = @gecen + 1; END
ELSE
BEGIN PRINT N'B4c KALDI: COMMIT sonrası kayıt kalıcı'; SET @kalan = @kalan + 1; END;


-- B5: Trigger ile transaction birlikte: kural ihlali transaction'ın tamamını geri alır
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO MUSTERI (AdSoyad, Telefon) VALUES (N'Manuel Trigger', N'0500 000 00 92');
    UPDATE KESIF SET TahminiIsBedeli = 28000 WHERE KesifID = 1;
    COMMIT TRANSACTION;
    PRINT N'B5 KALDI: hata bekleniyordu'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    SET @hata = ERROR_NUMBER();
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    IF @hata = 50043 AND NOT EXISTS (SELECT 1 FROM MUSTERI WHERE AdSoyad = N'Manuel Trigger')
    BEGIN PRINT N'B5 GEÇTİ: İK-08 ihlali (trigger) transaction içindeki müşteri kaydını da geri aldı'; SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'B5 KALDI: hata=' + CAST(@hata AS NVARCHAR(10)); SET @kalan = @kalan + 1; END
END CATCH;

-- Temizlik
DELETE FROM RANDEVU WHERE RandevuID = @r1;
DELETE FROM DAIRE WHERE DaireID = @d1;
DELETE FROM MUSTERI WHERE MusteriID = @m1;
DELETE FROM MUSTERI WHERE AdSoyad = N'Manuel Commit';

PRINT N'=== SONUÇ: ' + CAST(@gecen AS NVARCHAR(10)) + N' geçti, ' + CAST(@kalan AS NVARCHAR(10)) + N' kaldı ===';
SELECT (SELECT COUNT(*) FROM MUSTERI) AS Musteri, (SELECT COUNT(*) FROM DAIRE) AS Daire, (SELECT COUNT(*) FROM KESIF) AS Kesif,
       (SELECT COUNT(*) FROM PROJE_DOSYASI) AS Proje, (SELECT COUNT(*) FROM RANDEVU) AS Randevu,
       (SELECT COUNT(*) FROM PROJE_REVIZYON_LOG) AS LogSayisi;   -- beklenen: 14, 16, 16, 10, 23, 35
GO
