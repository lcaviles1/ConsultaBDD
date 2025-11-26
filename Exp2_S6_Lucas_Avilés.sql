/* ===========================================================
   ACTIVIDAD S6 – Insertando, eliminando y manipulando datos
   Alumno: Lucas Avilés 
   =========================================================== */

-- Visualización homogénea (opcional)
ALTER SESSION SET nls_date_format = 'DD/MM/YYYY';

--------------------------------------------------------------------------------
-- UTILIDADES DE FECHA (paramétricas respecto a SYSDATE; NO fechas fijas)
--  Abril del año pasado  = ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -9)
--  Marzo del año pasado  = ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -10)
--  Usamos TRUNC(fin_asesoria,'MM') para "asesorías finalizadas" ese mes.
--------------------------------------------------------------------------------


/* ===========================================================
   CASO 1: Reportería de Asesorías (Banca=3, Retail=4)
   Requiere: Operador SET + Subconsultas, JOINs, funciones de fila,
             grupos, restricciones, ORDER BY ID asc, sin WITH.
   Salida:
     - ID_PROFESIONAL
     - NOMBRE_COMPLETO (appaterno apmaterno nombre)
     - NRO_BANCA, MONTO_BANCA
     - NRO_RETAIL, MONTO_RETAIL
     - TOTAL_ASESORIAS, TOTAL_HONORARIOS
   =========================================================== */

-- Nota: usamos INTERSECT (operador SET) para exigir presencia en ambos sectores.
SELECT
  p.id_profesional                                       AS ID_PROFESIONAL,
  p.appaterno || ' ' || p.apmaterno || ' ' || p.nombre   AS NOMBRE_COMPLETO,
  NVL(b.nro_banca, 0)                                    AS NRO_BANCA,
  NVL(ROUND(b.monto_banca), 0)                           AS MONTO_BANCA,
  NVL(r.nro_retail, 0)                                   AS NRO_RETAIL,
  NVL(ROUND(r.monto_retail), 0)                          AS MONTO_RETAIL,
  NVL(b.nro_banca,0) + NVL(r.nro_retail,0)               AS TOTAL_ASESORIAS,
  NVL(ROUND(b.monto_banca),0) + NVL(ROUND(r.monto_retail),0)
                                                         AS TOTAL_HONORARIOS
FROM (
  -- Profesionales que aparecen en Banca ∩ Retail (SET)
  SELECT id_profesional FROM (
    SELECT a.id_profesional
    FROM asesoria a
    JOIN empresa e ON e.cod_empresa = a.cod_empresa
    WHERE e.cod_sector = 3
    GROUP BY a.id_profesional
    INTERSECT
    SELECT a.id_profesional
    FROM asesoria a
    JOIN empresa e ON e.cod_empresa = a.cod_empresa
    WHERE e.cod_sector = 4
    GROUP BY a.id_profesional
  )
) v
JOIN profesional p ON p.id_profesional = v.id_profesional
LEFT JOIN (
  SELECT a.id_profesional,
         COUNT(*)              AS nro_banca,
         SUM(a.honorario)      AS monto_banca
  FROM asesoria a
  JOIN empresa e ON e.cod_empresa = a.cod_empresa
  WHERE e.cod_sector = 3
  GROUP BY a.id_profesional
) b ON b.id_profesional = p.id_profesional
LEFT JOIN (
  SELECT a.id_profesional,
         COUNT(*)              AS nro_retail,
         SUM(a.honorario)      AS monto_retail
  FROM asesoria a
  JOIN empresa e ON e.cod_empresa = a.cod_empresa
  WHERE e.cod_sector = 4
  GROUP BY a.id_profesional
) r ON r.id_profesional = p.id_profesional
ORDER BY ID_PROFESIONAL ASC;
/* Cumple: SET (INTERSECT), subconsultas, JOINs, funciones (NVL/concat/ROUND),
           grupos, restricciones y ORDER BY asc. */


 /* ===========================================================
    CASO 2: Resumen de Honorarios (abril del año pasado)
    Requiere: DDL + INSERT (almacenar), JOINS, grupos, redondeos,
              orden asc por id, sin WITH.
    Tabla de salida: REPORTE_MES (definida por nosotros si no existe).
    Campos solicitados:
      id_profesional, nombre completo, nombre de la profesión,
      comuna de residencia, nro_asesorias (finalizadas ese mes),
      monto_total, honorario_promedio, honorario_minimo, honorario_maximo,
      + mes_proceso, anno_proceso (paramétricos)
    =========================================================== */

-- Crear tabla REPORTE_MES (idempotente)
BEGIN
  EXECUTE IMMEDIATE '
    CREATE TABLE REPORTE_MES (
      mes_proceso           NUMBER(2),
      anno_proceso          NUMBER(4),
      id_profesional        NUMBER,
      nombre_completo       VARCHAR2(200),
      profesion             VARCHAR2(100),
      comuna                VARCHAR2(100),
      nro_asesorias         NUMBER,
      monto_total           NUMBER,
      honorario_promedio    NUMBER,
      honorario_minimo      NUMBER,
      honorario_maximo      NUMBER,
      CONSTRAINT pk_reporte_mes PRIMARY KEY (mes_proceso, anno_proceso, id_profesional)
    )';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- Evitar duplicados del mismo mes (DML: DELETE)
DELETE FROM REPORTE_MES
WHERE mes_proceso  = TO_NUMBER(TO_CHAR(ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -9), 'MM'))
  AND anno_proceso = TO_NUMBER(TO_CHAR(ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -9), 'YYYY'));

-- Cargar abril del año pasado (DML: INSERT)
INSERT INTO REPORTE_MES (
  mes_proceso, anno_proceso, id_profesional, nombre_completo,
  profesion, comuna, nro_asesorias, monto_total,
  honorario_promedio, honorario_minimo, honorario_maximo
)
SELECT
  TO_NUMBER(TO_CHAR(ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -9),  'MM'))   AS mes_proceso,
  TO_NUMBER(TO_CHAR(ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -9),  'YYYY')) AS anno_proceso,
  p.id_profesional                                                    AS id_profesional,
  p.appaterno || ' ' || p.apmaterno || ' ' || p.nombre                AS nombre_completo,
  pr.nombre_profesion                                                 AS profesion,
  c.nom_comuna                                                        AS comuna,
  COUNT(*)                                                            AS nro_asesorias,
  ROUND(SUM(a.honorario))                                             AS monto_total,
  ROUND(AVG(a.honorario))                                             AS honorario_promedio,
  ROUND(MIN(a.honorario))                                             AS honorario_minimo,
  ROUND(MAX(a.honorario))                                             AS honorario_maximo
FROM asesoria a
JOIN profesional p ON p.id_profesional = a.id_profesional
JOIN profesion  pr ON pr.cod_profesion = p.cod_profesion
JOIN comuna     c  ON c.cod_comuna     = p.cod_comuna
WHERE TRUNC(a.fin_asesoria,'MM') = ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -9)  -- abril pasado
GROUP BY p.id_profesional, p.appaterno, p.apmaterno, p.nombre,
         pr.nombre_profesion, c.nom_comuna
ORDER BY p.id_profesional ASC;

COMMIT;

-- (Opcional) Verificación
-- SELECT * FROM REPORTE_MES
--  WHERE mes_proceso = TO_NUMBER(TO_CHAR(ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -9),'MM'))
--    AND anno_proceso= TO_NUMBER(TO_CHAR(ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -9),'YYYY'))
--  ORDER BY id_profesional ASC;


 /* ===========================================================
    CASO 3: Modificación de Honorarios (marzo del año pasado)
    Requiere: DML UPDATE de sueldos, reporte ANTES y DESPUÉS,
              actualización de "puntos" en la tabla requerida por la pauta.
    La pauta menciona: RESUMEN_COMPRA_AVANCE_PUNTOS.puntos
    (no existe en el esquema base), por lo que la creamos idempotente
    y la sincronizamos con los profesionales para poder actualizar.
    =========================================================== */

-- Crear tabla RESUMEN_COMPRA_AVANCE_PUNTOS si no existe (DDL)
BEGIN
  EXECUTE IMMEDIATE '
    CREATE TABLE RESUMEN_COMPRA_AVANCE_PUNTOS (
      id_profesional NUMBER(10) PRIMARY KEY,
      puntos         NUMBER(10) DEFAULT 0
    )';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- Asegurar filas para todos los profesionales (MERGE como UPSERT)
MERGE INTO RESUMEN_COMPRA_AVANCE_PUNTOS rc
USING (SELECT id_profesional FROM profesional) p
  ON (rc.id_profesional = p.id_profesional)
WHEN NOT MATCHED THEN
  INSERT (id_profesional, puntos) VALUES (p.id_profesional, 0);

COMMIT;

-- REPORTE ANTES: total honorarios marzo pasado + sueldo actual
SELECT
  p.id_profesional AS ID_PROFESIONAL,
  p.appaterno || ' ' || p.apmaterno || ' ' || p.nombre AS NOMBRE_COMPLETO,
  NVL(ROUND((
      SELECT SUM(a.honorario)
      FROM asesoria a
      WHERE a.id_profesional = p.id_profesional
        AND TRUNC(a.fin_asesoria,'MM') = ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -10) -- marzo pasado
  )), 0) AS TOTAL_HON_MARZO_PASADO,
  ROUND(p.sueldo) AS SUELDO_ACTUAL
FROM profesional p
ORDER BY ID_PROFESIONAL ASC;

-- ACTUALIZACIÓN DE SUELDOS: < $1.000.000 => +10%, si no => +15%
MERGE INTO profesional p
USING (
  SELECT a.id_profesional,
         ROUND(SUM(a.honorario)) AS total_hon
  FROM asesoria a
  WHERE TRUNC(a.fin_asesoria,'MM') = ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -10) -- marzo pasado
  GROUP BY a.id_profesional
) t
ON (p.id_profesional = t.id_profesional)
WHEN MATCHED THEN UPDATE SET
  p.sueldo = p.sueldo * CASE WHEN t.total_hon < 1000000 THEN 1.10 ELSE 1.15 END;

-- ACTUALIZAR PUNTOS en la tabla exigida por la pauta
--   < 1.000.000 => +10 puntos, >= 1.000.000 => +15 puntos
UPDATE RESUMEN_COMPRA_AVANCE_PUNTOS rc
SET rc.puntos = rc.puntos + (
  SELECT CASE
           WHEN ROUND(SUM(a.honorario)) < 1000000 THEN 10
           ELSE 15
         END
  FROM asesoria a
  WHERE a.id_profesional = rc.id_profesional
    AND TRUNC(a.fin_asesoria,'MM') = ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -10)
)
WHERE EXISTS (
  SELECT 1
  FROM asesoria a
  WHERE a.id_profesional = rc.id_profesional
    AND TRUNC(a.fin_asesoria,'MM') = ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -10)
);

COMMIT;

-- REPORTE DESPUÉS: comparar sueldos luego del UPDATE
SELECT
  p.id_profesional AS ID_PROFESIONAL,
  p.appaterno || ' ' || p.apmaterno || ' ' || p.nombre AS NOMBRE_COMPLETO,
  NVL(ROUND((
      SELECT SUM(a.honorario)
      FROM asesoria a
      WHERE a.id_profesional = p.id_profesional
        AND TRUNC(a.fin_asesoria,'MM') = ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -10) -- marzo pasado
  )), 0) AS TOTAL_HON_MARZO_PASADO,
  ROUND(p.sueldo) AS SUELDO_ACTUAL_POST
FROM profesional p
ORDER BY ID_PROFESIONAL ASC;


  