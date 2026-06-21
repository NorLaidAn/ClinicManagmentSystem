/*

DROP USER MAPPING IF EXISTS FOR CURRENT_USER SERVER oltp_server;
DROP SERVER IF EXISTS oltp_server CASCADE;
DROP EXTENSION IF EXISTS postgres_fdw CASCADE;
DROP TABLE IF EXISTS etl_control;


-- Creatting connection


CREATE EXTENSION postgres_fdw;

CREATE SERVER oltp_server
    FOREIGN DATA WRAPPER postgres_fdw
    OPTIONS (host 'localhost', dbname 'FinalProjOLTP', port '5432');

CREATE USER MAPPING FOR CURRENT_USER
    SERVER oltp_server
    OPTIONS (user 'postgres', password '12345');


-- Importing tabeles


IMPORT FOREIGN SCHEMA public
    LIMIT TO (
        persons, patients, doctors,
        specializations, doctor_specializations,
        departments, doctor_departments,
        appointments, visits,
        medical_records, prescriptions
    )
    FROM SERVER oltp_server
    INTO public;

-- ETL Control table (needed for incremental loading)
CREATE TABLE IF NOT EXISTS etl_control (
    process_name VARCHAR(100) PRIMARY KEY,
    last_run TIMESTAMP
);
INSERT INTO etl_control (process_name, last_run)
VALUES ('full_etl', '1900-01-01'::TIMESTAMP)
ON CONFLICT (process_name) DO NOTHING;
*/

-- ETL

BEGIN;

-- 1. dim_date (date)
INSERT INTO dim_date (date_id, year, month, day, week, weekday)
SELECT d::DATE,
       EXTRACT(YEAR FROM d),
       EXTRACT(MONTH FROM d),
       EXTRACT(DAY FROM d),
       EXTRACT(WEEK FROM d),
       EXTRACT(ISODOW FROM d)
FROM generate_series('2020-01-01'::DATE, '2035-12-31'::DATE, '1 day') AS d
ON CONFLICT (date_id) DO NOTHING;

-- 2. dim_patient (Type 1)
INSERT INTO dim_patient (patient_id, name, gender, birth_date)
SELECT p.person_id,
       CONCAT(p.first_name, ' ', p.last_name),
       p.gender,
       p.date_of_birth
FROM persons p
JOIN patients pt ON p.person_id = pt.person_id
ON CONFLICT (patient_id) DO UPDATE
   SET name      = EXCLUDED.name,
       gender    = EXCLUDED.gender,
       birth_date = EXCLUDED.birth_date
   WHERE dim_patient.name IS DISTINCT FROM EXCLUDED.name
      OR dim_patient.gender IS DISTINCT FROM EXCLUDED.gender
      OR dim_patient.birth_date IS DISTINCT FROM EXCLUDED.birth_date;

-- 3. dim_department (Type 1)
INSERT INTO dim_department (department_id, name, location)
SELECT department_id, name, location
FROM departments
ON CONFLICT (department_id) DO UPDATE
   SET name     = EXCLUDED.name,
       location = EXCLUDED.location
   WHERE dim_department.name IS DISTINCT FROM EXCLUDED.name
      OR dim_department.location IS DISTINCT FROM EXCLUDED.location;

-- 4. dim_specialization (Type 1)
INSERT INTO dim_specialization (specialization_id, name, description)
SELECT specialization_id, name, description
FROM specializations
ON CONFLICT (specialization_id) DO UPDATE
   SET name        = EXCLUDED.name,
       description = EXCLUDED.description
   WHERE dim_specialization.name IS DISTINCT FROM EXCLUDED.name
      OR dim_specialization.description IS DISTINCT FROM EXCLUDED.description;

-- 5. dim_doctor (SCD Type 2, name and license only)
-- Step 1: Close old versions for changed doctors
UPDATE dim_doctor dd
SET active_to  = CURRENT_DATE - 1,
    is_current = FALSE
FROM doctors d
JOIN persons p ON d.person_id = p.person_id
WHERE dd.doctor_id = d.person_id
  AND dd.is_current = TRUE
  AND (
      dd.name <> CONCAT(p.first_name, ' ', p.last_name)
      OR dd.license_number <> d.license_number
  );

-- Step 2: Insert new versions for changed doctors
INSERT INTO dim_doctor (doctor_id, name, license_number, active_from, active_to, is_current)
SELECT d.person_id,
       CONCAT(p.first_name, ' ', p.last_name),
       d.license_number,
       CURRENT_DATE,
       '9999-12-31'::DATE,
       TRUE
FROM doctors d
JOIN persons p ON d.person_id = p.person_id
WHERE EXISTS (
    SELECT 1
    FROM dim_doctor dd
    WHERE dd.doctor_id = d.person_id
      AND dd.is_current = FALSE
      AND dd.active_to = CURRENT_DATE - 1
);

-- Step 3: load new doctors
INSERT INTO dim_doctor (doctor_id, name, license_number, active_from, active_to, is_current)
SELECT d.person_id,
       CONCAT(p.first_name, ' ', p.last_name),
       d.license_number,
       '1900-01-01'::DATE,
       '9999-12-31'::DATE,
       TRUE
FROM doctors d
JOIN persons p ON d.person_id = p.person_id
WHERE NOT EXISTS (
    SELECT 1 FROM dim_doctor dd WHERE dd.doctor_id = d.person_id
);

-- 6. bridge_doctor_specialization
INSERT INTO bridge_doctor_specialization (doctor_sk, specialization_id)
SELECT dd.doctor_sk, ds.specialization_id
FROM doctor_specializations ds
JOIN dim_doctor dd ON dd.doctor_id = ds.doctor_id AND dd.is_current = TRUE
ON CONFLICT (doctor_sk, specialization_id) DO NOTHING;

-- 7. fact_appointments
INSERT INTO fact_appointments (
    appointment_id, patient_id, doctor_sk, department_id, date_id,
    status, cancelled_count, appointments_count
)
SELECT a.appointment_id,
       a.patient_id,
       d.doctor_sk,
       (SELECT dd.department_id
        FROM doctor_departments dd
        WHERE dd.doctor_id = a.doctor_id
        LIMIT 1),
       a.appointment_time::DATE,
       a.status,
       CASE WHEN LOWER(a.status) = 'cancelled' THEN 1 ELSE 0 END,
       1
FROM appointments a
JOIN dim_doctor d ON d.doctor_id = a.doctor_id
                AND a.appointment_time::DATE >= d.active_from
                AND a.appointment_time::DATE < d.active_to
WHERE a.updated_at > (SELECT last_run FROM etl_control WHERE process_name = 'full_etl')
   OR a.created_at > (SELECT last_run FROM etl_control WHERE process_name = 'full_etl')
ON CONFLICT (appointment_id) DO NOTHING;

-- 8. fact_visits
INSERT INTO fact_visits (
    visit_id, appointment_id, patient_id, doctor_sk, department_id, date_id,
    visit_count, has_prescription_count, has_medical_record_count, not_show_count
)
SELECT v.visit_id,
       v.appointment_id,
       a.patient_id,
       d.doctor_sk,
       (SELECT dd.department_id
        FROM doctor_departments dd
        WHERE dd.doctor_id = a.doctor_id
        LIMIT 1),
       v.visit_time::DATE,
       1,
       CASE WHEN EXISTS (SELECT 1 FROM prescriptions p WHERE p.visit_id = v.visit_id) THEN 1 ELSE 0 END,
       CASE WHEN EXISTS (SELECT 1 FROM medical_records mr WHERE mr.visit_id = v.visit_id) THEN 1 ELSE 0 END,
       CASE WHEN a.status = 'no_show' THEN 1 ELSE 0 END
FROM visits v
JOIN appointments a ON v.appointment_id = a.appointment_id
JOIN dim_doctor d ON d.doctor_id = a.doctor_id
                AND v.visit_time::DATE >= d.active_from
                AND v.visit_time::DATE < d.active_to
WHERE v.updated_at > (SELECT last_run FROM etl_control WHERE process_name = 'full_etl')
   OR v.created_at > (SELECT last_run FROM etl_control WHERE process_name = 'full_etl')
ON CONFLICT (visit_id) DO NOTHING;

-- 9. Update last run timestamp
UPDATE etl_control
SET last_run = CURRENT_TIMESTAMP
WHERE process_name = 'full_etl';

COMMIT;