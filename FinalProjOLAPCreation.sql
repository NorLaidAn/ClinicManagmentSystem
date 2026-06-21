DROP TABLE IF EXISTS fact_visits;
DROP TABLE IF EXISTS fact_appointments;
DROP TABLE IF EXISTS bridge_doctor_specialization;
DROP TABLE IF EXISTS dim_specialization;
DROP TABLE IF EXISTS dim_doctor;
DROP TABLE IF EXISTS dim_department;
DROP TABLE IF EXISTS dim_patient;
DROP TABLE IF EXISTS dim_date;

CREATE TABLE dim_date (
    date_id DATE PRIMARY KEY,
    year INT,
    month INT,
    day INT,
    week INT,
    weekday INT
);

CREATE TABLE dim_patient (
    patient_id INT PRIMARY KEY,
    name VARCHAR(255),
    gender VARCHAR(20),
    birth_date DATE
);

CREATE TABLE dim_department (
    department_id INT PRIMARY KEY,
    name VARCHAR(255),
    location VARCHAR(255)
);

CREATE TABLE dim_doctor (
    doctor_sk INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	doctor_id INT NOT NULL,
    name VARCHAR(255),
    license_number VARCHAR(100),
    active_from DATE,
    active_to DATE,
    is_current BOOLEAN
);

CREATE TABLE dim_specialization (
    specialization_id INT PRIMARY KEY,
    name VARCHAR(255),
    description TEXT
);

CREATE TABLE bridge_doctor_specialization (
    doctor_sk INT NOT NULL,
    specialization_id INT NOT NULL,
    PRIMARY KEY (doctor_sk, specialization_id),
    FOREIGN KEY (doctor_sk) REFERENCES dim_doctor(doctor_sk),
    FOREIGN KEY (specialization_id) REFERENCES dim_specialization(specialization_id)
);

CREATE TABLE fact_appointments (
    appointment_id INT PRIMARY KEY,
    patient_id INT,
    doctor_sk INT,
    department_id INT,
    date_id DATE,
    status VARCHAR(50),
    cancelled_count INT,
    appointments_count INT,
    FOREIGN KEY (patient_id) REFERENCES dim_patient(patient_id),
    FOREIGN KEY (doctor_sk) REFERENCES dim_doctor(doctor_sk),
    FOREIGN KEY (department_id) REFERENCES dim_department(department_id),
    FOREIGN KEY (date_id) REFERENCES dim_date(date_id)
);

CREATE TABLE fact_visits (
    visit_id INT PRIMARY KEY,
    appointment_id INT,
    patient_id INT,
    doctor_sk INT,
    department_id INT,
    date_id DATE,
    visit_count INT,
    has_prescription_count INT,
    has_medical_record_count INT,
    not_show_count INT,
    FOREIGN KEY (patient_id) REFERENCES dim_patient(patient_id),
    FOREIGN KEY (doctor_sk) REFERENCES dim_doctor(doctor_sk),
    FOREIGN KEY (department_id) REFERENCES dim_department(department_id),
    FOREIGN KEY (date_id) REFERENCES dim_date(date_id)
);

-- To chek data
/*
SELECT * FROM dim_date;
SELECT * FROM dim_patient;
SELECT * FROM dim_department;
SELECT * FROM dim_doctor;
SELECT * FROM dim_specialization;
SELECT * FROM bridge_doctor_specialization;
SELECT * FROM fact_appointments;
SELECT * FROM fact_visits;
SELECT * FROM etl_control;
*/