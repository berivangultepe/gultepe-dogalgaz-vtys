-- =====================================================================
-- 9. Hafta: View ve Stored Procedure testleri (SQL Server)
-- Önce gultepe_dogalgaz_sqlserver_hafta9_view_sp.sql çalıştırılmış olmalıdır.
-- İpucu: sonuçların tek bölmede görünmesi için çalıştırmadan önce Ctrl+T (Results to Text) seçin.
-- Test kendi kayıtlarını oluşturur ve sonunda siler; mevcut örnek veriye dokunmaz.
-- =====================================================================
USE GultepeDogalgaz;
GO

PRINT N'=== A. VIEW TESTLERİ ===';
PRINT N'--- vw_OnayBekleyenProjeler (beklenen: Proje 5 ve 7, ikisi de Aksa)';
SELECT ProjeID, DagitimSirketi, DagitimTakipNo, BasvuruTarihi, BeklemeGunu, MusteriAdSoyad, Telefon
FROM vw_OnayBekleyenProjeler ORDER BY BeklemeGunu DESC;

PRINT N'--- vw_ReddedilenProjeler (beklenen: Proje 4 (RetSayisi 2) ve Proje 10 (RetSayisi 1))';
SELECT ProjeID, MusteriAdSoyad, RetSayisi, SonRetTarihi, SonRetGerekcesi
FROM vw_ReddedilenProjeler ORDER BY RetSayisi DESC;

PRINT N'--- vw_AktifRandevular (beklenen: Randevu 21 ve 23; tarihleri geçtiği için Gecikmiş)';
SELECT RandevuID, RandevuTuru, RandevuTarihSaat, ZamanDurumu, MusteriAdSoyad
FROM vw_AktifRandevular ORDER BY RandevuTarihSaat;

PRINT N'--- vw_BedelSapmaRaporu: revize edilen keşifler (beklenen: Keşif 1, 4, 7, 13)';
SELECT KesifID, OnerilenBedel, TahminiIsBedeli, SapmaTutari, SapmaYuzde, BedelRevizeNedeni
FROM vw_BedelSapmaRaporu WHERE SapmaTutari <> 0 ORDER BY KesifID;
GO

PRINT N'=== B. STORED PROCEDURE TESTLERİ (proje yaşam döngüsü) ===';
SET NOCOUNT ON;
DECLARE @gecen INT = 0, @kalan INT = 0;
DECLARE @m INT, @d INT, @k INT, @p INT, @r INT, @sonuc NVARCHAR(10), @durum NVARCHAR(15), @sayi INT;

-- Test verisi: müşteri, tesisat birimi, kabul edilmiş keşif ve çizim aşamasında proje dosyası
INSERT INTO MUSTERI (AdSoyad, Telefon) VALUES (N'Test Senaryo Müşterisi', N'0500 000 00 99');
SET @m = SCOPE_IDENTITY();
INSERT INTO DAIRE (MusteriID, Adres, Ilce) VALUES (@m, N'Test Sok. No:1', N'Kadıköy');
SET @d = SCOPE_IDENTITY();
INSERT INTO KESIF (DaireID, KesifTarihi, PetekMetraji, KombiTipi, TahminiIsBedeli, TeklifDurumu)
VALUES (@d, '2026-12-01', 10, N'Klasik', 20000, N'Kabul Edildi');
SET @k = SCOPE_IDENTITY();
INSERT INTO PROJE_DOSYASI (KesifID) VALUES (@k);
SET @p = SCOPE_IDENTITY();

BEGIN TRY
    EXEC sp_ProjeDurumGuncelle @ProjeID = @p, @YeniDurum = N'Dağıtımda', @IslemYapan = N'Yetkili Mühendis', @DagitimSirketi = N'İGDAŞ', @DagitimTakipNo = N'IGD-TEST-01', @BasvuruTarihi = '2026-12-02';
    PRINT N'T01 GEÇTİ: Çizimde → Dağıtımda (şirket, takip no, başvuru tarihi ile)'; SET @gecen = @gecen + 1;
END TRY
BEGIN CATCH
    PRINT N'T01 KALDI: Çizimde → Dağıtımda (şirket, takip no, başvuru tarihi ile) -> ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1;
END CATCH;

BEGIN TRY
    EXEC sp_ProjeDurumGuncelle @ProjeID = @p, @YeniDurum = N'Gaz Açıldı', @IslemYapan = N'Yetkili Mühendis';
    PRINT N'T02 KALDI: hata bekleniyordu (Geçersiz geçiş reddedilir: Dağıtımda → Gaz Açıldı (İK-10))'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50012
    BEGIN PRINT N'T02 GEÇTİ: Geçersiz geçiş reddedilir: Dağıtımda → Gaz Açıldı (İK-10) -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'T02 KALDI: beklenen hata 50012, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;

BEGIN TRY
    EXEC sp_ProjeDurumGuncelle @ProjeID = @p, @YeniDurum = N'Ret', @IslemYapan = N'Yetkili Mühendis';
    PRINT N'T03 KALDI: hata bekleniyordu (Gerekçesiz ret reddedilir (İK-12))'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50014
    BEGIN PRINT N'T03 GEÇTİ: Gerekçesiz ret reddedilir (İK-12) -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'T03 KALDI: beklenen hata 50014, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;

BEGIN TRY
    EXEC sp_ProjeDurumGuncelle @ProjeID = @p, @YeniDurum = N'Ret', @IslemYapan = N'Ofis Asistanı', @RetGerekcesi = N'x';
    PRINT N'T04 KALDI: hata bekleniyordu (Ofis Asistanı proje durumunu değiştiremez (İK-18))'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50010
    BEGIN PRINT N'T04 GEÇTİ: Ofis Asistanı proje durumunu değiştiremez (İK-18) -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'T04 KALDI: beklenen hata 50010, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;

BEGIN TRY
    EXEC sp_ProjeDurumGuncelle @ProjeID = @p, @YeniDurum = N'Ret', @IslemYapan = N'Yetkili Mühendis', @RetGerekcesi = N'Eksik imza';
    PRINT N'T05 GEÇTİ: Gerekçeli ret: Dağıtımda → Ret'; SET @gecen = @gecen + 1;
END TRY
BEGIN CATCH
    PRINT N'T05 KALDI: Gerekçeli ret: Dağıtımda → Ret -> ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1;
END CATCH;

BEGIN TRY
    EXEC sp_ProjeDurumGuncelle @ProjeID = @p, @YeniDurum = N'Çizimde', @IslemYapan = N'Yetkili Mühendis';
    PRINT N'T06 GEÇTİ: Ret → Çizimde (revizyon)'; SET @gecen = @gecen + 1;
END TRY
BEGIN CATCH
    PRINT N'T06 KALDI: Ret → Çizimde (revizyon) -> ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1;
END CATCH;

BEGIN TRY
    EXEC sp_ProjeDurumGuncelle @ProjeID = @p, @YeniDurum = N'Dağıtımda', @IslemYapan = N'Yetkili Mühendis';
    PRINT N'T07 GEÇTİ: Çizimde → Dağıtımda (kayıtlı başvuru bilgileriyle yeniden başvuru)'; SET @gecen = @gecen + 1;
END TRY
BEGIN CATCH
    PRINT N'T07 KALDI: Çizimde → Dağıtımda (kayıtlı başvuru bilgileriyle yeniden başvuru) -> ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1;
END CATCH;

BEGIN TRY
    EXEC sp_ProjeDurumGuncelle @ProjeID = @p, @YeniDurum = N'Onaylandı', @IslemYapan = N'Yetkili Mühendis';
    PRINT N'T08 GEÇTİ: Dağıtımda → Onaylandı (onay tarihi bugün olur)'; SET @gecen = @gecen + 1;
END TRY
BEGIN CATCH
    PRINT N'T08 KALDI: Dağıtımda → Onaylandı (onay tarihi bugün olur) -> ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1;
END CATCH;

BEGIN TRY
    EXEC sp_RandevuOlustur @DaireID = @d, @RandevuTuru = N'Gaz Açım', @RandevuTarihSaat = '2031-06-20 10:00', @ProjeID = @p, @YeniRandevuID = @r OUTPUT;
    PRINT N'T09 GEÇTİ: Onaylı proje için gaz açım randevusu oluşturulur'; SET @gecen = @gecen + 1;
END TRY
BEGIN CATCH
    PRINT N'T09 KALDI: Onaylı proje için gaz açım randevusu oluşturulur -> ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1;
END CATCH;

BEGIN TRY
    EXEC sp_RandevuOlustur @DaireID = @d, @RandevuTuru = N'Gaz Açım', @RandevuTarihSaat = '2031-06-20 10:00', @ProjeID = @p;
    PRINT N'T10 KALDI: hata bekleniyordu (Aynı tarih-saatte ikinci aktif randevu reddedilir (İK-15))'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50007
    BEGIN PRINT N'T10 GEÇTİ: Aynı tarih-saatte ikinci aktif randevu reddedilir (İK-15) -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'T10 KALDI: beklenen hata 50007, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;

BEGIN TRY
    EXEC sp_RandevuOlustur @DaireID = 11, @RandevuTuru = N'Gaz Açım', @RandevuTarihSaat = '2031-06-21 10:00', @ProjeID = 8;
    PRINT N'T11 KALDI: hata bekleniyordu (Onaylanmamış projeye gaz açım randevusu reddedilir (İK-16))'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50005
    BEGIN PRINT N'T11 GEÇTİ: Onaylanmamış projeye gaz açım randevusu reddedilir (İK-16) -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'T11 KALDI: beklenen hata 50005, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;

BEGIN TRY
    EXEC sp_RandevuOlustur @DaireID = 1, @RandevuTuru = N'Gaz Açım', @RandevuTarihSaat = '2031-06-22 10:00', @ProjeID = @p;
    PRINT N'T12 KALDI: hata bekleniyordu (Başka tesisat birimine ait proje için randevu reddedilir (İK-19))'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50006
    BEGIN PRINT N'T12 GEÇTİ: Başka tesisat birimine ait proje için randevu reddedilir (İK-19) -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'T12 KALDI: beklenen hata 50006, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;

BEGIN TRY
    EXEC sp_RandevuOlustur @DaireID = @d, @RandevuTuru = N'Keşif', @RandevuTarihSaat = '2031-06-23 10:00', @ProjeID = @p;
    PRINT N'T13 KALDI: hata bekleniyordu (Keşif randevusunda proje numarası reddedilir)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50003
    BEGIN PRINT N'T13 GEÇTİ: Keşif randevusunda proje numarası reddedilir -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'T13 KALDI: beklenen hata 50003, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;

BEGIN TRY
    EXEC sp_GazAcimiTamamla @RandevuID = @r, @IslemYapan = N'Ofis Asistanı';
    PRINT N'T14 KALDI: hata bekleniyordu (Asistan gaz açımını tamamlayamaz; işlem geri alınır (İK-18))'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50010
    BEGIN PRINT N'T14 GEÇTİ: Asistan gaz açımını tamamlayamaz; işlem geri alınır (İK-18) -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'T14 KALDI: beklenen hata 50010, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;

-- T14 sonrası: geri alma kontrolü (randevu hâlâ Bekliyor, proje hâlâ Onaylandı olmalı)
SELECT @sonuc = Sonuc FROM RANDEVU WHERE RandevuID = @r;
SELECT @durum = Durum FROM PROJE_DOSYASI WHERE ProjeID = @p;
IF @sonuc = N'Bekliyor' AND @durum = N'Onaylandı'
BEGIN PRINT N'T14b GEÇTİ: Başarısız işlem geri alındı (randevu Bekliyor, proje Onaylandı)'; SET @gecen = @gecen + 1; END
ELSE
BEGIN PRINT N'T14b KALDI: randevu=' + ISNULL(@sonuc, N'?') + N', proje=' + ISNULL(@durum, N'?'); SET @kalan = @kalan + 1; END;

BEGIN TRY
    EXEC sp_GazAcimiTamamla @RandevuID = @r, @IslemYapan = N'Yetkili Mühendis';
    PRINT N'T15 GEÇTİ: Mühendis gaz açımını tamamladı'; SET @gecen = @gecen + 1;
END TRY
BEGIN CATCH
    PRINT N'T15 KALDI: ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1;
END CATCH;

SELECT @sonuc = Sonuc FROM RANDEVU WHERE RandevuID = @r;
SELECT @durum = Durum FROM PROJE_DOSYASI WHERE ProjeID = @p;
IF @sonuc = N'Yapıldı' AND @durum = N'Gaz Açıldı'
BEGIN PRINT N'T15b GEÇTİ: Randevu Yapıldı ve proje Gaz Açıldı (tek transaction)'; SET @gecen = @gecen + 1; END
ELSE
BEGIN PRINT N'T15b KALDI: randevu=' + ISNULL(@sonuc, N'?') + N', proje=' + ISNULL(@durum, N'?'); SET @kalan = @kalan + 1; END;

BEGIN TRY
    EXEC sp_GazAcimiTamamla @RandevuID = @r, @IslemYapan = N'Yetkili Mühendis';
    PRINT N'T16 KALDI: hata bekleniyordu (tamamlanmış randevu tekrar tamamlanamaz)'; SET @kalan = @kalan + 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 50022
    BEGIN PRINT N'T16 GEÇTİ: Tamamlanmış randevu tekrar tamamlanamaz -> ' + ERROR_MESSAGE(); SET @gecen = @gecen + 1; END
    ELSE
    BEGIN PRINT N'T16 KALDI: beklenen hata 50022, gelen ' + CAST(ERROR_NUMBER() AS NVARCHAR(10)) + N': ' + ERROR_MESSAGE(); SET @kalan = @kalan + 1; END
END CATCH;

SELECT @sayi = COUNT(*) FROM PROJE_REVIZYON_LOG WHERE ProjeID = @p;
IF @sayi = 6
BEGIN PRINT N'T17 GEÇTİ: Altı durum değişikliği log tablosuna yazıldı'; SET @gecen = @gecen + 1; END
ELSE
BEGIN PRINT N'T17 KALDI: log sayısı ' + CAST(@sayi AS NVARCHAR(10)) + N' (6 bekleniyordu)'; SET @kalan = @kalan + 1; END;

PRINT N'--- Projenin revizyon geçmişi (beklenen 6 satır)';
SELECT LogID, EskiDurum, YeniDurum, RetGerekcesi, IslemYapan FROM PROJE_REVIZYON_LOG WHERE ProjeID = @p ORDER BY LogID;

-- Temizlik: test kayıtları silinir
-- 10. Hafta'dan sonra log değiştirilemez (trg_LogDegistirilemez); temizlik için trigger geçici kapatılır
IF OBJECT_ID(N'trg_LogDegistirilemez', N'TR') IS NOT NULL DISABLE TRIGGER trg_LogDegistirilemez ON PROJE_REVIZYON_LOG;
DELETE FROM PROJE_REVIZYON_LOG WHERE ProjeID = @p;
IF OBJECT_ID(N'trg_LogDegistirilemez', N'TR') IS NOT NULL ENABLE TRIGGER trg_LogDegistirilemez ON PROJE_REVIZYON_LOG;
DELETE FROM RANDEVU WHERE DaireID = @d;
DELETE FROM PROJE_DOSYASI WHERE ProjeID = @p;
DELETE FROM KESIF WHERE DaireID = @d;
DELETE FROM DAIRE WHERE DaireID = @d;
DELETE FROM MUSTERI WHERE MusteriID = @m;

PRINT N'=== SONUÇ: ' + CAST(@gecen AS NVARCHAR(10)) + N' geçti, ' + CAST(@kalan AS NVARCHAR(10)) + N' kaldı ===';
SELECT (SELECT COUNT(*) FROM MUSTERI) AS Musteri, (SELECT COUNT(*) FROM RANDEVU) AS Randevu,
       (SELECT COUNT(*) FROM PROJE_REVIZYON_LOG) AS LogSayisi;   -- beklenen: 14, 23, 35
GO
