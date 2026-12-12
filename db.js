'use strict';
// SQL Server bağlantı katmanı: tek bağlantı havuzu, parametreli sorgular.
require('dotenv').config();
const sql = require('mssql');

const config = {
  server: process.env.DB_SERVER || 'localhost',
  port: process.env.DB_PORT ? parseInt(process.env.DB_PORT, 10) : 1433,
  database: process.env.DB_NAME || 'GultepeDogalgaz',
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  options: {
    encrypt: false,               // yerel geliştirme: sertifikasız bağlantı
    trustServerCertificate: true
  },
  pool: { max: 5, min: 0, idleTimeoutMillis: 30000 }
};

// Adlandırılmış örnek (SQLEXPRESS vb.) kullanılıyorsa port belirtilmemelidir.
if (process.env.DB_INSTANCE) {
  config.options.instanceName = process.env.DB_INSTANCE;
  delete config.port;
}

let poolPromise = null;

function getPool() {
  if (!poolPromise) {
    poolPromise = new sql.ConnectionPool(config).connect().catch((err) => {
      poolPromise = null;          // bir sonraki istekte yeniden dene
      throw err;
    });
  }
  return poolPromise;
}

// Parametreler @ad biçiminde metne bağlanır (SQL injection'a karşı).
// Dönüş: { rows: [...], count: etkilenenSatirSayisi }
async function run(text, params = {}) {
  const pool = await getPool();
  const request = pool.request();
  for (const [ad, deger] of Object.entries(params)) {
    request.input(ad, deger === undefined ? null : deger);
  }
  const result = await request.query(text);
  return { rows: result.recordset || [], count: (result.rowsAffected && result.rowsAffected[0]) || 0 };
}

module.exports = { run, getPool };
