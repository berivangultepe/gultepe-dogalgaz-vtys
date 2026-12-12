# Gültepe Doğalgaz – Temel CRUD Uygulaması (VTYS II, 8. Hafta)

Doğalgaz Taahhüt, Keşif ve Proje Onay Takip Sistemi için **müşteri, tesisat birimi, keşif ve randevu**
kayıtlarında ekleme, listeleme, güncelleme ve silme işlemlerini yapan Node.js/Express uygulaması.
Veritabanı: Microsoft SQL Server (`GultepeDogalgaz`).

## Gereksinimler
- Node.js 18 veya üzeri
- SQL Server ve SSMS; `gultepe_dogalgaz_sqlserver.sql` scripti çalıştırılmış olmalı
- SQL Server'da **karma kimlik doğrulama** (SQL Server and Windows Authentication mode) ve **TCP/IP** açık olmalı

## Kurulum
1. SSMS'te `sql/01_uygulama_kullanicisi.sql` dosyasını çalıştırın (uygulama için `gultepe_app` oturumu oluşturur; şifreyi değiştirin).
2. `.env.example` dosyasını `.env` olarak kopyalayın ve `DB_PASSWORD` değerini aynı şifreyle doldurun.
   Adlandırılmış örnek (örn. `SQLEXPRESS`) kullanıyorsanız `DB_PORT` satırını silip `DB_INSTANCE=SQLEXPRESS` yazın.
3. Proje klasöründe:
   ```
   npm install
   npm start
   ```
4. Tarayıcıda `http://localhost:3000` adresini açın.
5. Başka bir terminalde otomatik testi çalıştırın (test kendi kayıtlarını silerek temizler):
   ```
   npm run smoke
   ```

## Uç noktalar
| Kaynak | Listeleme | Ekleme | Güncelleme | Silme |
|---|---|---|---|---|
| Müşteri | GET /api/musteri?ara= | POST /api/musteri | PUT /api/musteri/:id | DELETE /api/musteri/:id |
| Tesisat birimi | GET /api/daire?ara=&musteriId=&tesisatTuru= | POST /api/daire | PUT /api/daire/:id | DELETE /api/daire/:id |
| Keşif | GET /api/kesif?daireId=&teklifDurumu= | POST /api/kesif | PUT /api/kesif/:id | DELETE /api/kesif/:id |
| Randevu | GET /api/randevu?daireId=&sonuc=&tur=&baslangic=&bitis= | POST /api/randevu | PUT /api/randevu/:id | DELETE /api/randevu/:id |

Ayrıca: `GET /api/ozet` (tablo kayıt sayıları), `GET /api/saglik` (veritabanı bağlantı kontrolü).

## Kurallar ve hata yönetimi
Kurallar veritabanında (CHECK, UNIQUE, FK, filtreli indeks) uygulanır; uygulama constraint hatalarını
Türkçe mesaja çevirir (409: çakışma/bağlı kayıt, 400: geçersiz değer, 404: kayıt yok).
Bu hafta uygulanmayanlar: otomatik bedel önerisi (9. Hafta UDF), durum geçişi ve bedel kilidi (11. Hafta trigger),
rol bazlı yetki (12. Hafta). `OnerilenBedel` alanı bu hafta uygulamadan yazılmaz.

## Sık karşılaşılan sorunlar
| Belirti | Çözüm |
|---|---|
| `ELOGIN` / Login failed for user | `01_uygulama_kullanicisi.sql` çalıştırıldı mı? Sunucu karma kimlik doğrulamaya açık mı? (SSMS → sunucu Properties → Security; sonra SQL Server hizmetini yeniden başlatın) |
| `ESOCKET` / ECONNREFUSED | SQL Server Configuration Manager → TCP/IP etkin ve 1433 portu açık mı; hizmet yeniden başlatıldı mı? Adlandırılmış örnekte `DB_INSTANCE` kullanın. |
| Türkçe karakterler bozuk | SQL scriptini UTF-8 olarak açın; tablolar NVARCHAR, scriptte N'...' kullanılır. |
| Port 3000 dolu | `.env` içinde `PORT=3001` yazın. |
