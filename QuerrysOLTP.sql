
-- OLTP query 1
-- How many appointments did each doctor have in the last 30 days
SELECT 
    d.person_id AS doctor_id,
    CONCAT(p.first_name, ' ', p.last_name) AS doctor_name,
    COUNT(a.appointment_id) AS appointment_count
FROM doctors d
JOIN persons p ON d.person_id = p.person_id
JOIN appointments a ON d.person_id = a.doctor_id
WHERE a.appointment_time >= CURRENT_DATE - INTERVAL '30 days'
  AND a.appointment_time < CURRENT_DATE + INTERVAL '1 day'
GROUP BY d.person_id, p.first_name, p.last_name
ORDER BY appointment_count DESC;


-- OLTP query 2
-- Which patients cancelled appointments this year and why

SELECT 
    CONCAT(p.first_name, ' ', p.last_name) AS patient_name,
    a.appointment_time,
    a.cancel_reason
FROM appointments a
JOIN patients pt ON a.patient_id = pt.person_id
JOIN persons p ON pt.person_id = p.person_id
WHERE LOWER(a.status) = 'cancelled'
  AND EXTRACT(YEAR FROM a.appointment_time) = EXTRACT(YEAR FROM CURRENT_DATE)
ORDER BY a.appointment_time DESC
LIMIT 20;

-- OLTP query 3
-- What medications were prescribed by doctors in the last 7 days

SELECT 
    CONCAT(dp.first_name, ' ', dp.last_name) AS doctor_name,
    m.name AS medication_name,
    pr.dosage,
    pr.frequency,
    pr.duration_days,
    v.visit_time
FROM prescriptions pr
JOIN medications m ON pr.medication_id = m.medication_id
JOIN visits v ON pr.visit_id = v.visit_id
JOIN appointments a ON v.appointment_id = a.appointment_id
JOIN doctors d ON a.doctor_id = d.person_id
JOIN persons dp ON d.person_id = dp.person_id
WHERE v.visit_time >= CURRENT_DATE - INTERVAL '7 days'
ORDER BY v.visit_time DESC
LIMIT 20;