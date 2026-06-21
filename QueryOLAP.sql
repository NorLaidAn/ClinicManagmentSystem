
-- OLAP query 1
-- How many appointments did each doctor have by month in the current year

SELECT 
    dd.name AS doctor_name,
    dt.month,
    SUM(fa.appointments_count) AS total_appointments
FROM fact_appointments fa
JOIN dim_doctor dd ON fa.doctor_sk = dd.doctor_sk
JOIN dim_date dt ON fa.date_id = dt.date_id
WHERE dt.year = EXTRACT(YEAR FROM CURRENT_DATE)
  AND dd.is_current = TRUE
GROUP BY dd.name, dt.month
ORDER BY dt.month, total_appointments DESC;



-- OLAP query 2
--  What is the cancellation rate by department for the last 90 days
SELECT 
    dep.name AS department_name,
    SUM(fa.appointments_count) AS total_appointments,
    SUM(fa.cancelled_count) AS cancelled_appointments,
    ROUND(SUM(fa.cancelled_count) * 100.0 / NULLIF(SUM(fa.appointments_count), 0), 2) AS cancellation_rate
FROM fact_appointments fa
JOIN dim_department dep ON fa.department_id = dep.department_id
WHERE fa.date_id >= CURRENT_DATE - INTERVAL '90 days'
GROUP BY dep.name
ORDER BY cancellation_rate DESC;



-- OLAP query 3
-- What is the weekly prescription and medical record rate for the last 12 weeks

SELECT 
    dt.year,
    dt.week,
    SUM(fv.visit_count) AS total_visits,
    SUM(fv.has_prescription_count) AS visits_with_prescriptions,
    SUM(fv.has_medical_record_count) AS visits_with_records,
    ROUND(SUM(fv.has_prescription_count) * 100.0 / NULLIF(SUM(fv.visit_count), 0), 2) AS prescription_rate,
    ROUND(SUM(fv.has_medical_record_count) * 100.0 / NULLIF(SUM(fv.visit_count), 0), 2) AS record_rate
FROM fact_visits fv
JOIN dim_date dt ON fv.date_id = dt.date_id
WHERE fv.date_id >= CURRENT_DATE - INTERVAL '12 weeks'
GROUP BY dt.year, dt.week
ORDER BY dt.year, dt.week;