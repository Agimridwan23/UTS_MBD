CREATE SCHEMA IF NOT EXISTS salam_agim;

CREATE TABLE IF NOT EXISTS salam_agim.mahasiswas (
  nim VARCHAR(10) PRIMARY KEY,
  nama VARCHAR(100) NOT NULL,
  jurusan VARCHAR(100) DEFAULT 'Teknik Informatika',
  umur INT CHECK (umur BETWEEN 17 AND 35),
  email VARCHAR(150) UNIQUE,
  ipk NUMERIC(3,2) DEFAULT 0 CHECK (ipk BETWEEN 0 AND 4),
  created_at TIMESTAMP DEFAULT now(),
  updated_at TIMESTAMP DEFAULT now()
);

CREATE TABLE IF NOT EXISTS salam_agim.mahasiswa_log (
  id SERIAL PRIMARY KEY,
  nim VARCHAR(10),
  aksi TEXT,
  old_data JSONB,
  new_data JSONB,
  changed_at TIMESTAMPTZ DEFAULT now()
);

CREATE OR REPLACE FUNCTION salam_agim.fn_update_timestamp() RETURNS trigger AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_update_timestamp
BEFORE UPDATE ON salam_agim.mahasiswas
FOR EACH ROW
EXECUTE FUNCTION salam_agim.fn_update_timestamp();

CREATE OR REPLACE FUNCTION salam_agim.fn_audit() RETURNS trigger AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    INSERT INTO salam_agim.mahasiswa_log(nim, aksi, old_data)
    VALUES (OLD.nim, TG_OP, row_to_json(OLD));
    RETURN OLD;
  ELSE
    INSERT INTO salam_agim.mahasiswa_log(nim, aksi, old_data, new_data)
    VALUES (COALESCE(NEW.nim, OLD.nim), TG_OP, row_to_json(COALESCE(OLD,NULL)), row_to_json(NEW));
    RETURN NEW;
  END IF;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_mahasiswa_audit
AFTER INSERT OR UPDATE OR DELETE ON salam_agim.mahasiswas
FOR EACH ROW EXECUTE FUNCTION salam_agim.fn_audit();

CREATE OR REPLACE VIEW salam_agim.v_rangkuman_jurusan AS
SELECT jurusan, COUNT(*) AS jumlah_mhs, COALESCE(ROUND(AVG(ipk)::numeric,2),0) AS rata_ipk
FROM salam_agim.mahasiswas
GROUP BY jurusan;

CREATE OR REPLACE FUNCTION salam_agim.hitung_kelayakan(ipk NUMERIC)
RETURNS TEXT AS $$
BEGIN
  IF ipk >= 3.5 THEN
    RETURN 'Cumlaude';
  ELSIF ipk >= 3.0 THEN
    RETURN 'Lulus Baik';
  ELSE
    RETURN 'Perlu Perbaikan';
  END IF;
END;
$$ LANGUAGE plpgsql;

INSERT INTO salam_agim.mahasiswas(nim,nama,jurusan,umur,email,ipk) VALUES
('037001','Agim Ridwan','Teknik Informatika',20,'agim.ridwan@example.com',3.45),
('037002','Nadia Putri','Sistem Informasi',21,'nadia.p@example.com',3.10),
('037003','Rian Pratama','Teknik Informatika',19,'rian.p@example.com',3.80)
ON CONFLICT (nim) DO NOTHING;

CREATE ROLE backend_dev WITH LOGIN PASSWORD 'ifunggul';
CREATE ROLE bi_dev WITH LOGIN PASSWORD 'ifunggul';
CREATE ROLE data_engineer WITH LOGIN PASSWORD 'ifunggul';

GRANT CONNECT ON DATABASE postgres TO backend_dev, bi_dev, data_engineer;
GRANT USAGE ON SCHEMA salam_agim TO backend_dev, bi_dev, data_engineer;

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA salam_agim TO backend_dev;
ALTER DEFAULT PRIVILEGES IN SCHEMA salam_agim GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO backend_dev;

GRANT SELECT ON ALL TABLES IN SCHEMA salam_agim TO bi_dev;
ALTER DEFAULT PRIVILEGES IN SCHEMA salam_agim GRANT SELECT ON TABLES TO bi_dev;

GRANT CREATE ON SCHEMA salam_agim TO data_engineer;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA salam_agim TO data_engineer;
ALTER DEFAULT PRIVILEGES IN SCHEMA salam_agim GRANT ALL ON TABLES TO data_engineer;
