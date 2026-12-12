-- =====================================================================
-- Uygulama için SQL Server oturumu (login) ve kullanıcı oluşturur.
-- Önce gultepe_dogalgaz_sqlserver.sql çalıştırılmış olmalıdır.
-- Şifreyi değiştirin ve aynı şifreyi .env dosyasındaki DB_PASSWORD'e yazın.
-- Not: Rol bazlı (Mühendis / Asistan) yetki ayrımı 12. Hafta'da yapılacaktır.
-- =====================================================================
USE master;
GO
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'gultepe_app')
    CREATE LOGIN gultepe_app WITH PASSWORD = N'Degistir_Bu_Sifreyi_1!', CHECK_POLICY = OFF;
GO
USE GultepeDogalgaz;
GO
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'gultepe_app')
    CREATE USER gultepe_app FOR LOGIN gultepe_app;
GO
GRANT SELECT, INSERT, UPDATE, DELETE ON MUSTERI  TO gultepe_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON DAIRE    TO gultepe_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON KESIF    TO gultepe_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON RANDEVU  TO gultepe_app;
GRANT SELECT ON PROJE_DOSYASI       TO gultepe_app;
GRANT SELECT ON PROJE_REVIZYON_LOG  TO gultepe_app;
GO
