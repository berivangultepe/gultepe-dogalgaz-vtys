'use strict';
require('dotenv').config();
const path = require('path');
const express = require('express');
const db = require('./db');
const routes = require('./routes');

const app = express();
app.use(express.json());
app.use(express.static(path.join(__dirname, 'public')));

app.get('/api/saglik', async (req, res) => {
  try {
    await db.run('SELECT 1 AS Tamam');
    res.json({ durum: 'tamam', veritabani: process.env.DB_NAME || 'GultepeDogalgaz' });
  } catch (err) {
    res.status(503).json({ durum: 'hata', hata: 'Veritabanına bağlanılamadı: ' + err.message });
  }
});

app.use('/api', routes);

app.use('/api', (req, res) => res.status(404).json({ hata: 'Uç nokta bulunamadı.' }));

// Geçersiz JSON gövdesi vb.
app.use((err, req, res, next) => {
  if (err && err.type === 'entity.parse.failed') return res.status(400).json({ hata: 'Geçersiz JSON gövdesi.' });
  console.error(err);
  res.status(500).json({ hata: 'Sunucu hatası.' });
});

const port = parseInt(process.env.PORT || '3000', 10);
app.listen(port, async () => {
  console.log(`Sunucu çalışıyor: http://localhost:${port}`);
  try {
    await db.run('SELECT 1 AS Tamam');
    console.log('SQL Server bağlantısı başarılı.');
  } catch (err) {
    console.error('SQL Server bağlantısı kurulamadı:', err.message);
    console.error('.env dosyasındaki ayarları ve SQL Server hizmetini kontrol edin.');
  }
});
