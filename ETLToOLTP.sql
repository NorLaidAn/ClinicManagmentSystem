BEGIN;

-- These indexes make repeated ETL runs safe.
CREATE UNIQUE INDEX IF NOT EXISTS ux_appointments_natural
    ON appointments (patient_id, doctor_id, appointment_time);

CREATE UNIQUE INDEX IF NOT EXISTS ux_medications_name
    ON medications (name);

CREATE UNIQUE INDEX IF NOT EXISTS ux_medical_records_natural
    ON medical_records (visit_id, record_type, record_date, title, content);

CREATE UNIQUE INDEX IF NOT EXISTS ux_prescriptions_natural
    ON prescriptions (visit_id, medication_id, dosage, frequency, duration_days);


-- Preparing staging tables


DROP TABLE IF EXISTS stg_persons;
DROP TABLE IF EXISTS stg_doctors;
DROP TABLE IF EXISTS stg_appointments;
DROP TABLE IF EXISTS stg_medical_records;
DROP TABLE IF EXISTS stg_prescriptions;

CREATE TEMP TABLE stg_persons (
    phone VARCHAR(20),
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    email VARCHAR(255),
    address VARCHAR(255),
    date_of_birth DATE,
    gender VARCHAR(20),
    role VARCHAR(20)
);

CREATE TEMP TABLE stg_doctors (
    phone VARCHAR(20),
    license_number VARCHAR(50),
    specialization_name VARCHAR(100),
    specialization_description TEXT,
    department_name VARCHAR(100),
    department_location VARCHAR(255)
);

CREATE TEMP TABLE stg_appointments (
    patient_phone VARCHAR(20),
    doctor_phone VARCHAR(20),
    appointment_time TIMESTAMP,
    reason TEXT,
    status VARCHAR(20),
    cancel_reason TEXT,
    created_at TIMESTAMP,
    updated_at TIMESTAMP
);

CREATE TEMP TABLE stg_medical_records (
    patient_phone VARCHAR(20),
    doctor_phone VARCHAR(20),
    appointment_time TIMESTAMP,
    visit_time TIMESTAMP,
    record_type VARCHAR(50),
    record_date TIMESTAMP,
    title VARCHAR(255),
    content TEXT,
    created_at TIMESTAMP,
    updated_at TIMESTAMP
);

CREATE TEMP TABLE stg_prescriptions (
    patient_phone VARCHAR(20),
    doctor_phone VARCHAR(20),
    appointment_time TIMESTAMP,
    medication_category VARCHAR(100),
    medication_name VARCHAR(150),
    dosage VARCHAR(100),
    frequency VARCHAR(100),
    duration_days INT,
    created_at TIMESTAMP,
    updated_at TIMESTAMP
);


-- Extracting from CSV files


COPY stg_persons
FROM 'C:\Users\NeD\Desktop\dataBaseWork/PersonsData.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

COPY stg_doctors
FROM 'C:\Users\NeD\Desktop\dataBaseWork/DoctorsData.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

COPY stg_appointments
FROM 'C:\Users\NeD\Desktop\dataBaseWork/AppointmentsData.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

COPY stg_medical_records
FROM 'C:\Users\NeD\Desktop\dataBaseWork/RecordsData.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

COPY stg_prescriptions
FROM 'C:\Users\NeD\Desktop\dataBaseWork/PrescriptionsData.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');


-- Transforming data


-- persons
-- cleans raw person data, removes duplicates by phone, normalizes text fields
CREATE TEMP TABLE persons_clean AS
SELECT DISTINCT ON (phone)
    btrim(phone) AS phone,
    btrim(first_name) AS first_name,
    btrim(last_name) AS last_name,
    lower(btrim(email)) AS email,
    NULLIF(btrim(address), '') AS address,
    date_of_birth,
    NULLIF(upper(btrim(gender)), '') AS gender,
    upper(btrim(role)) AS role
FROM stg_persons
WHERE NULLIF(btrim(phone), '') IS NOT NULL
ORDER BY phone;


-- doctors
-- deduplicates doctors by phone and normalizes specialization and department fields
CREATE TEMP TABLE doctors_clean AS
SELECT DISTINCT ON (phone)
    btrim(phone) AS phone,
    btrim(license_number) AS license_number,
    btrim(specialization_name) AS specialization_name,
    NULLIF(btrim(specialization_description), '') AS specialization_description,
    btrim(department_name) AS department_name,
    NULLIF(btrim(department_location), '') AS department_location
FROM stg_doctors
WHERE NULLIF(btrim(phone), '') IS NOT NULL
ORDER BY phone;


-- appointments
-- removes duplicates by patient, doctor, time and keeps latest version
CREATE TEMP TABLE appointments_clean AS
SELECT DISTINCT ON (patient_phone, doctor_phone, appointment_time)
    btrim(patient_phone) AS patient_phone,
    btrim(doctor_phone) AS doctor_phone,
    appointment_time,
    NULLIF(btrim(reason), '') AS reason,
    upper(btrim(status)) AS status,
    NULLIF(btrim(cancel_reason), '') AS cancel_reason,
    created_at,
    updated_at
FROM stg_appointments
WHERE patient_phone IS NOT NULL
  AND doctor_phone IS NOT NULL
  AND appointment_time IS NOT NULL
ORDER BY patient_phone, doctor_phone, appointment_time, updated_at DESC;


-- medical_records
-- deduplicates records per visit context and keeps latest version
CREATE TEMP TABLE medical_records_clean AS
SELECT DISTINCT ON (patient_phone, doctor_phone, appointment_time, record_type, record_date, title)
    btrim(patient_phone) AS patient_phone,
    btrim(doctor_phone) AS doctor_phone,
    appointment_time,
    visit_time,
    btrim(record_type) AS record_type,
    record_date,
    NULLIF(btrim(title), '') AS title,
    NULLIF(btrim(content), '') AS content,
    created_at,
    updated_at
FROM stg_medical_records
WHERE patient_phone IS NOT NULL
  AND doctor_phone IS NOT NULL
  AND appointment_time IS NOT NULL
  AND record_type IS NOT NULL
  AND record_date IS NOT NULL
ORDER BY
    patient_phone,
    doctor_phone,
    appointment_time,
    record_type,
    record_date,
    title,
    updated_at DESC;


-- prescriptions
-- deduplicates prescriptions by full medication and dosage schema, keeps latest version
CREATE TEMP TABLE prescriptions_clean AS
SELECT DISTINCT ON (
    patient_phone,
    doctor_phone,
    appointment_time,
    medication_category,
    medication_name,
    dosage,
    frequency,
    duration_days
)
    btrim(patient_phone) AS patient_phone,
    btrim(doctor_phone) AS doctor_phone,
    appointment_time,
    btrim(medication_category) AS medication_category,
    btrim(medication_name) AS medication_name,
    btrim(dosage) AS dosage,
    btrim(frequency) AS frequency,
    duration_days,
    created_at,
    updated_at
FROM stg_prescriptions
WHERE patient_phone IS NOT NULL
  AND doctor_phone IS NOT NULL
  AND appointment_time IS NOT NULL
  AND medication_name IS NOT NULL
ORDER BY
    patient_phone,
    doctor_phone,
    appointment_time,
    medication_category,
    medication_name,
    dosage,
    frequency,
    duration_days,
    updated_at DESC;


-- specializations
-- extracts unique doctor specializations
CREATE TEMP TABLE specializations_clean AS
SELECT DISTINCT
    specialization_name AS name,
    specialization_description AS description
FROM doctors_clean
WHERE NULLIF(btrim(specialization_name), '') IS NOT NULL;


-- departments
-- extracts unique departments
CREATE TEMP TABLE departments_clean AS
SELECT DISTINCT
    department_name AS name,
    department_location AS location
FROM doctors_clean
WHERE NULLIF(btrim(department_name), '') IS NOT NULL;


-- medication_categories
-- extracts unique medication categories
CREATE TEMP TABLE medication_categories_clean AS
SELECT DISTINCT
    medication_category AS name
FROM prescriptions_clean
WHERE NULLIF(btrim(medication_category), '') IS NOT NULL;


-- medications
-- extracts unique medications with category mapping
CREATE TEMP TABLE medications_clean AS
SELECT DISTINCT
    medication_name AS name,
    medication_category
FROM prescriptions_clean
WHERE NULLIF(btrim(medication_name), '') IS NOT NULL
  AND NULLIF(btrim(medication_category), '') IS NOT NULL;


-- visits
-- aggregates medical records into single visit per appointment
CREATE TEMP TABLE visits_clean AS
SELECT
    mr.patient_phone,
    mr.doctor_phone,
    mr.appointment_time,
    MIN(mr.visit_time) AS visit_time,
    MIN(mr.created_at) AS created_at,
    MAX(mr.updated_at) AS updated_at
FROM medical_records_clean mr
GROUP BY mr.patient_phone, mr.doctor_phone, mr.appointment_time;


-- Loading data

-- persons
INSERT INTO persons
(
    first_name,
    last_name,
    phone,
    email,
    address,
    date_of_birth,
    gender
)
SELECT
    p.first_name,
    p.last_name,
    p.phone,
    p.email,
    p.address,
    p.date_of_birth,
    p.gender
FROM persons_clean p
ON CONFLICT DO NOTHING;

-- patients
INSERT INTO patients (person_id)
SELECT p.person_id
FROM persons p
JOIN persons_clean tp
    ON tp.phone = p.phone
WHERE tp.role = 'PATIENT'
ON CONFLICT DO NOTHING;

-- doctors
INSERT INTO doctors
(
    person_id,
    license_number
)
SELECT
    p.person_id,
    d.license_number
FROM doctors_clean d
JOIN persons p
    ON p.phone = d.phone
ON CONFLICT DO NOTHING;

-- specializations
INSERT INTO specializations
(
    name,
    description
)
SELECT
    s.name,
    s.description
FROM specializations_clean s
ON CONFLICT (name) DO NOTHING;

-- departments
INSERT INTO departments
(
    name,
    location
)
SELECT
    d.name,
    d.location
FROM departments_clean d
ON CONFLICT (name) DO NOTHING;

-- doctor_specializations
INSERT INTO doctor_specializations
(
    doctor_id,
    specialization_id
)
SELECT
    doc.person_id,
    sp.specialization_id
FROM doctors_clean td
JOIN persons p
    ON p.phone = td.phone
JOIN doctors doc
    ON doc.person_id = p.person_id
JOIN specializations sp
    ON sp.name = td.specialization_name
ON CONFLICT DO NOTHING;

-- doctor_departments
INSERT INTO doctor_departments
(
    doctor_id,
    department_id
)
SELECT
    doc.person_id,
    dep.department_id
FROM doctors_clean td
JOIN persons p
    ON p.phone = td.phone
JOIN doctors doc
    ON doc.person_id = p.person_id
JOIN departments dep
    ON dep.name = td.department_name
ON CONFLICT DO NOTHING;

-- appointments
INSERT INTO appointments
(
    patient_id,
    doctor_id,
    appointment_time,
    reason,
    status,
    cancel_reason,
    created_at,
    updated_at
)
SELECT
    pp.person_id AS patient_id,
    dp.person_id AS doctor_id,
    a.appointment_time,
    a.reason,
    a.status,
    a.cancel_reason,
    a.created_at,
    a.updated_at
FROM appointments_clean a
JOIN persons pp
    ON pp.phone = a.patient_phone
JOIN patients pt
    ON pt.person_id = pp.person_id
JOIN persons dp
    ON dp.phone = a.doctor_phone
JOIN doctors d
    ON d.person_id = dp.person_id
ON CONFLICT (patient_id, doctor_id, appointment_time) DO NOTHING;

-- visits
INSERT INTO visits
(
    appointment_id,
    visit_time,
    created_at,
    updated_at
)
SELECT
    appt.appointment_id,
    v.visit_time,
    v.created_at,
    v.updated_at
FROM visits_clean v
JOIN persons pp
    ON pp.phone = v.patient_phone
JOIN persons dp
    ON dp.phone = v.doctor_phone
JOIN appointments appt
    ON appt.patient_id = pp.person_id
   AND appt.doctor_id = dp.person_id
   AND appt.appointment_time = v.appointment_time
ON CONFLICT (appointment_id) DO NOTHING;

-- medical_records
INSERT INTO medical_records
(
    visit_id,
    record_type,
    record_date,
    title,
    content,
    created_at,
    updated_at
)
SELECT
    vis.visit_id,
    mr.record_type,
    mr.record_date,
    mr.title,
    mr.content,
    mr.created_at,
    mr.updated_at
FROM medical_records_clean mr
JOIN persons pp
    ON pp.phone = mr.patient_phone
JOIN persons dp
    ON dp.phone = mr.doctor_phone
JOIN appointments appt
    ON appt.patient_id = pp.person_id
   AND appt.doctor_id = dp.person_id
   AND appt.appointment_time = mr.appointment_time
JOIN visits vis
    ON vis.appointment_id = appt.appointment_id
ON CONFLICT (visit_id, record_type, record_date, title, content) DO NOTHING;

-- medication_categories
INSERT INTO medication_categories
(
    name,
    description
)
SELECT
    c.name,
    NULL
FROM medication_categories_clean c
ON CONFLICT (name) DO NOTHING;

-- medications
INSERT INTO medications
(
    name,
    category_id
)
SELECT DISTINCT
    m.name,
    c.category_id
FROM medications_clean m
JOIN medication_categories c
    ON c.name = m.medication_category
ON CONFLICT (name) DO NOTHING;

-- prescriptions
INSERT INTO prescriptions
(
    visit_id,
    medication_id,
    dosage,
    frequency,
    duration_days,
    created_at,
    updated_at
)
SELECT
    vis.visit_id,
    med.medication_id,
    p.dosage,
    p.frequency,
    p.duration_days,
    p.created_at,
    p.updated_at
FROM prescriptions_clean p
JOIN persons pp
    ON pp.phone = p.patient_phone
JOIN persons dp
    ON dp.phone = p.doctor_phone
JOIN appointments appt
    ON appt.patient_id = pp.person_id
   AND appt.doctor_id = dp.person_id
   AND appt.appointment_time = p.appointment_time
JOIN visits vis
    ON vis.appointment_id = appt.appointment_id
JOIN medications med
    ON med.name = p.medication_name
ON CONFLICT (visit_id, medication_id, dosage, frequency, duration_days) DO NOTHING;
-- rollback;
COMMIT;

-- to check data
/*
SELECT * FROM persons;
SELECT * FROM patients;
SELECT * FROM doctors;
SELECT * FROM specializations;
SELECT * FROM departments;
SELECT * FROM doctor_specializations;
SELECT * FROM doctor_departments;
SELECT * FROM appointments;
SELECT * FROM visits;
SELECT * FROM medical_records;
SELECT * FROM medication_categories;
SELECT * FROM medications;
SELECT * FROM prescriptions;
*/
