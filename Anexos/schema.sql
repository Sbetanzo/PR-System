-- schema.sql
CREATE SCHEMA IF NOT EXISTS prb;

CREATE TYPE prb.reserva_estado AS ENUM ('pendiente','abonada','cancelada','checkin','checkout');
CREATE TYPE prb.pago_estado    AS ENUM ('iniciado','aprobado','rechazado','revertido');

-- Hotel
CREATE TABLE prb.hotel (
  hotel_id       SERIAL PRIMARY KEY,
  nombre         VARCHAR(120) NOT NULL,
  direccion      VARCHAR(200),
  categoria      VARCHAR(50),
  creado_en      TIMESTAMP DEFAULT now()
);

-- Cliente (usuarios finales)
CREATE TABLE prb.cliente (
  cliente_id     SERIAL PRIMARY KEY,
  nombre         VARCHAR(80) NOT NULL,
  apellido       VARCHAR(80) NOT NULL,
  correo         VARCHAR(120) UNIQUE NOT NULL,
  telefono       VARCHAR(40),
  creado_en      TIMESTAMP DEFAULT now()
);

-- Tipo de habitacion (turista/premium, etc.)
CREATE TABLE prb.habitacion_tipo (
  tipo_id        SERIAL PRIMARY KEY,
  nombre         VARCHAR(60) NOT NULL,
  descripcion    TEXT
);

-- Habitacion
CREATE TABLE prb.habitacion (
  habitacion_id  SERIAL PRIMARY KEY,
  hotel_id       INT NOT NULL REFERENCES prb.hotel(hotel_id),
  tipo_id        INT NOT NULL REFERENCES prb.habitacion_tipo(tipo_id),
  numero         VARCHAR(20) NOT NULL,
  capacidad      INT NOT NULL CHECK (capacidad > 0),
  creado_en      TIMESTAMP DEFAULT now(),
  UNIQUE (hotel_id, numero)
);

-- Fotos de habitacion
CREATE TABLE prb.habitacion_foto (
  foto_id        SERIAL PRIMARY KEY,
  habitacion_id  INT NOT NULL REFERENCES prb.habitacion(habitacion_id),
  url            TEXT NOT NULL,
  alt_text       VARCHAR(150),
  orden          INT DEFAULT 1
);

-- Precios por fecha (permite temporadas)
CREATE TABLE prb.precio_diario (
  precio_id      SERIAL PRIMARY KEY,
  habitacion_id  INT NOT NULL REFERENCES prb.habitacion(habitacion_id),
  fecha          DATE NOT NULL,
  precio         NUMERIC(12,2) NOT NULL CHECK (precio >= 0),
  UNIQUE (habitacion_id, fecha)
);

-- Reserva (con daterange para evitar solapes)
CREATE TABLE prb.reserva (
  reserva_id         SERIAL PRIMARY KEY,
  cliente_id         INT NOT NULL REFERENCES prb.cliente(cliente_id),
  habitacion_id      INT NOT NULL REFERENCES prb.habitacion(habitacion_id),
  fecha_entrada      DATE NOT NULL,
  fecha_salida       DATE NOT NULL,
  rango_estadia      DATERANGE GENERATED ALWAYS AS (daterange(fecha_entrada, fecha_salida, '[]')) STORED,
  cantidad_personas  INT NOT NULL CHECK (cantidad_personas > 0),
  estado             prb.reserva_estado NOT NULL DEFAULT 'pendiente',
  codigo_ticket      VARCHAR(40),
  qr_data            TEXT,
  creado_en          TIMESTAMP DEFAULT now(),
  CHECK (fecha_salida >= fecha_entrada)
);

-- Evitar reservas solapadas por habitacion usando EXCLUDE
CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE INDEX IF NOT EXISTS ix_reserva_hab_rango ON prb.reserva USING GIST (habitacion_id, rango_estadia);
ALTER TABLE prb.reserva
  ADD CONSTRAINT reserva_no_solapes
  EXCLUDE USING GIST (habitacion_id WITH =, rango_estadia WITH &&);

-- Pagos (abono 30%)
CREATE TABLE prb.pago (
  pago_id        SERIAL PRIMARY KEY,
  reserva_id     INT NOT NULL REFERENCES prb.reserva(reserva_id),
  monto          NUMERIC(12,2) NOT NULL CHECK (monto >= 0),
  porcentaje     NUMERIC(5,2)  NOT NULL DEFAULT 30.00, -- % abono
  metodo         VARCHAR(40)   NOT NULL,               -- Webpay/Stripe
  estado         prb.pago_estado NOT NULL DEFAULT 'iniciado',
  transaccion_ref VARCHAR(120),
  creado_en      TIMESTAMP DEFAULT now()
);

-- Logs (auditoria)
CREATE TABLE prb.audit_log (
  log_id         BIGSERIAL PRIMARY KEY,
  actor_tipo     VARCHAR(30),      -- cliente/admin/sistema
  actor_id       VARCHAR(60),
  accion         VARCHAR(80) NOT NULL, -- login, pago, cancelar, etc.
  entidad        VARCHAR(60),
  entidad_id     VARCHAR(60),
  detalle        JSONB,
  creado_en      TIMESTAMP DEFAULT now()
);

-- insertar datos de prueba
INSERT INTO prb.hotel (nombre, direccion, categoria) VALUES ('Pacific Reef', 'Av. Costanera 123', '4*');

INSERT INTO prb.habitacion_tipo (nombre) VALUES ('Turista'), ('Premium');

INSERT INTO prb.habitacion (hotel_id, tipo_id, numero, capacidad)
VALUES (1, 1, '101', 2), (1, 2, '201', 3);

-- precios de ejemplo
INSERT INTO prb.precio_diario (habitacion_id, fecha, precio)
VALUES (1, CURRENT_DATE, 60000), (2, CURRENT_DATE, 90000);

-- Cliente
INSERT INTO prb.cliente (nombre, apellido, correo, telefono)
VALUES ('Ana','Rojas','ana@example.com','+56 9 1234 5678');

-- Reserva válida (sin solape)
INSERT INTO prb.reserva (cliente_id, habitacion_id, fecha_entrada, fecha_salida, cantidad_personas)
VALUES (1, 1, CURRENT_DATE, CURRENT_DATE + 2, 2);

-- Pago abono
INSERT INTO prb.pago (reserva_id, monto, porcentaje, metodo, estado)
VALUES (1, 36000, 30.00, 'Webpay', 'aprobado');
