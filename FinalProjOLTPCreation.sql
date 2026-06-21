-- FinalProj OLTP database creation script

DROP TABLE IF EXISTS prescriptions CASCADE;
DROP TABLE IF EXISTS medications CASCADE;
DROP TABLE IF EXISTS medication_categories CASCADE;

DROP TABLE IF EXISTS medical_records CASCADE;
DROP TABLE IF EXISTS visits CASCADE;

DROP TABLE IF EXISTS appointments CASCADE;

DROP TABLE IF EXISTS doctor_departments CASCADE;
DROP TABLE IF EXISTS departments CASCADE;

DROP TABLE IF EXISTS doctor_specializations CASCADE;
DROP TABLE IF EXISTS specializations CASCADE;

DROP TABLE IF EXISTS doctors CASCADE;
DROP TABLE IF EXISTS patients CASCADE;
DROP TABLE IF EXISTS persons CASCADE;

CREATE TABLE persons (
    person_id SERIAL PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    phone VARCHAR(20) UNIQUE,
    email VARCHAR(255) UNIQUE,
    address VARCHAR(255),
    date_of_birth DATE,
    gender VARCHAR(20)
);

CREATE TABLE patients (
    person_id INT PRIMARY KEY,
    CONSTRAINT fk_patients_person
        FOREIGN KEY (person_id)
        REFERENCES persons(person_id)
        ON DELETE CASCADE
);

CREATE TABLE doctors (
    person_id INT PRIMARY KEY,
    license_number VARCHAR(50) UNIQUE NOT NULL,
    CONSTRAINT fk_doctors_person
        FOREIGN KEY (person_id)
        REFERENCES persons(person_id)
        ON DELETE CASCADE
);

CREATE TABLE specializations (
    specialization_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT
);

CREATE TABLE doctor_specializations (
    doctor_id INT NOT NULL,
    specialization_id INT NOT NULL,
    PRIMARY KEY (doctor_id, specialization_id),
    CONSTRAINT fk_ds_doctor
        FOREIGN KEY (doctor_id)
        REFERENCES doctors(person_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_ds_specialization
        FOREIGN KEY (specialization_id)
        REFERENCES specializations(specialization_id)
        ON DELETE CASCADE
);

CREATE TABLE departments (
    department_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    location VARCHAR(255)
);

CREATE TABLE doctor_departments (
    doctor_id INT NOT NULL,
    department_id INT NOT NULL,
    PRIMARY KEY (doctor_id, department_id),
    CONSTRAINT fk_dd_doctor
        FOREIGN KEY (doctor_id)
        REFERENCES doctors(person_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_dd_department
        FOREIGN KEY (department_id)
        REFERENCES departments(department_id)
        ON DELETE CASCADE
);

CREATE TABLE appointments (
    appointment_id SERIAL PRIMARY KEY,
    patient_id INT NOT NULL,
    doctor_id INT NOT NULL,
    appointment_time TIMESTAMP NOT NULL,
    reason TEXT,
    status VARCHAR(20) NOT NULL,
    cancel_reason TEXT,
    created_at TIMESTAMP NOT NULL,
    updated_at TIMESTAMP NOT NULL,

    CONSTRAINT fk_appointments_patient
        FOREIGN KEY (patient_id)
        REFERENCES patients(person_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_appointments_doctor
        FOREIGN KEY (doctor_id)
        REFERENCES doctors(person_id)
        ON DELETE CASCADE
);
CREATE INDEX idx_appointments_doctor_time
    ON appointments (doctor_id, appointment_time);
CREATE INDEX idx_appointments_patient_time
    ON appointments (patient_id, appointment_time);
CREATE INDEX idx_appointments_status
    ON appointments (status);

CREATE TABLE visits (
    visit_id SERIAL PRIMARY KEY,
    appointment_id INT UNIQUE NOT NULL,
    visit_time TIMESTAMP NOT NULL,
    created_at TIMESTAMP NOT NULL,
    updated_at TIMESTAMP NOT NULL,

    CONSTRAINT fk_visits_appointment
        FOREIGN KEY (appointment_id)
        REFERENCES appointments(appointment_id)
        ON DELETE CASCADE
);
CREATE INDEX idx_visits_appointment_id
    ON visits (appointment_id);

CREATE TABLE medical_records (
    record_id SERIAL PRIMARY KEY,
    visit_id INT NOT NULL,
    record_type VARCHAR(50) NOT NULL,
    record_date TIMESTAMP NOT NULL,
    title VARCHAR(255),
    content TEXT,
    created_at TIMESTAMP NOT NULL,
    updated_at TIMESTAMP NOT NULL,

    CONSTRAINT fk_medical_records_visit
        FOREIGN KEY (visit_id)
        REFERENCES visits(visit_id)
        ON DELETE CASCADE
);
CREATE INDEX idx_medical_records_visit_date
    ON medical_records (visit_id, record_date);

CREATE TABLE medication_categories (
    category_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT
);

CREATE TABLE medications (
    medication_id SERIAL PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    category_id INT,

    CONSTRAINT fk_medications_category
        FOREIGN KEY (category_id)
        REFERENCES medication_categories(category_id)
        ON DELETE SET NULL
);

CREATE TABLE prescriptions (
    prescription_id SERIAL PRIMARY KEY,
    visit_id INT NOT NULL,
    medication_id INT NOT NULL,
    dosage VARCHAR(100) NOT NULL,
    frequency VARCHAR(100) NOT NULL,
    duration_days INT NOT NULL,
    created_at TIMESTAMP NOT NULL,
    updated_at TIMESTAMP NOT NULL,

    CONSTRAINT fk_prescriptions_visit
        FOREIGN KEY (visit_id)
        REFERENCES visits(visit_id)
        ON DELETE CASCADE,

    CONSTRAINT fk_prescriptions_medication
        FOREIGN KEY (medication_id)
        REFERENCES medications(medication_id)
        ON DELETE CASCADE
);
CREATE INDEX idx_prescriptions_visit
    ON prescriptions (visit_id);
CREATE INDEX idx_prescriptions_medication
    ON prescriptions (medication_id);