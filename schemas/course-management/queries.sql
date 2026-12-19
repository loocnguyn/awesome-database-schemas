-- Teacher weekly timetable screen for the active Fall 2025 term.
SELECT
  te.full_name AS teacher_name,
  sm.day_of_week,
  sm.start_minute,
  sm.end_minute,
  c.code AS course_code,
  cs.section_code,
  r.code AS room_code
FROM section_meetings sm
JOIN terms t ON t.id = sm.term_id
JOIN teachers te ON te.id = sm.teacher_id
JOIN class_sections cs ON cs.id = sm.section_id
JOIN courses c ON c.id = cs.course_id
JOIN rooms r ON r.id = sm.room_id
WHERE t.code = '2025-FALL'
  AND te.email = 'clara.patel@example.com'
ORDER BY sm.day_of_week, sm.start_minute;

-- Room occupancy schedule for Science Hall in Fall 2025.
SELECT
  r.code AS room_code,
  sm.day_of_week,
  sm.start_minute,
  sm.end_minute,
  c.code AS course_code,
  cs.section_code,
  te.full_name AS teacher_name
FROM section_meetings sm
JOIN terms t ON t.id = sm.term_id
JOIN rooms r ON r.id = sm.room_id
JOIN class_sections cs ON cs.id = sm.section_id
JOIN courses c ON c.id = cs.course_id
JOIN teachers te ON te.id = cs.teacher_id
WHERE t.code = '2025-FALL'
  AND r.building = 'Science Hall'
ORDER BY r.code, sm.day_of_week, sm.start_minute;

-- Student weekly class schedule for Nina Alvarez in Fall 2025.
SELECT
  s.full_name AS student_name,
  sm.day_of_week,
  sm.start_minute,
  sm.end_minute,
  c.code AS course_code,
  c.title AS course_title,
  r.code AS room_code,
  te.full_name AS teacher_name
FROM enrolments e
JOIN students s ON s.id = e.student_id
JOIN class_sections cs ON cs.id = e.section_id
JOIN terms t ON t.id = cs.term_id
JOIN courses c ON c.id = cs.course_id
JOIN teachers te ON te.id = cs.teacher_id
JOIN section_meetings sm ON sm.section_id = cs.id
JOIN rooms r ON r.id = sm.room_id
WHERE s.student_number = 'S2025001'
  AND t.code = '2025-FALL'
  AND e.status = 'enrolled'
ORDER BY sm.day_of_week, sm.start_minute;

-- Registrar enrolment dashboard showing seat counts and open seats per Fall 2025 section.
SELECT
  c.code AS course_code,
  cs.section_code,
  te.full_name AS teacher_name,
  cs.capacity,
  count(e.id) FILTER (WHERE e.status = 'enrolled') AS enrolled_count,
  cs.capacity - count(e.id) FILTER (WHERE e.status = 'enrolled') AS seats_remaining
FROM class_sections cs
JOIN terms t ON t.id = cs.term_id
JOIN courses c ON c.id = cs.course_id
JOIN teachers te ON te.id = cs.teacher_id
LEFT JOIN enrolments e ON e.section_id = cs.id
WHERE t.code = '2025-FALL'
GROUP BY c.code, cs.section_code, te.full_name, cs.capacity
ORDER BY c.code, cs.section_code;

-- Teacher grading queue listing ungraded submissions for Clara Patel.
SELECT
  c.code AS course_code,
  cs.section_code,
  a.title AS assignment_title,
  s.student_number,
  s.full_name AS student_name,
  sub.attempt_number,
  sub.status,
  sub.submitted_at
FROM submissions sub
JOIN assignments a ON a.id = sub.assignment_id
JOIN class_sections cs ON cs.id = sub.section_id
JOIN courses c ON c.id = cs.course_id
JOIN teachers te ON te.id = cs.teacher_id
JOIN enrolments e ON e.id = sub.enrolment_id
JOIN students s ON s.id = e.student_id
LEFT JOIN grades g ON g.submission_id = sub.id
WHERE te.email = 'clara.patel@example.com'
  AND sub.status IN ('submitted', 'late')
  AND g.id IS NULL
ORDER BY sub.submitted_at;

-- Student gradebook summary for CS101 Section A in Fall 2025.
WITH graded_attempts AS (
  SELECT
    e.student_id,
    a.id AS assignment_id,
    a.max_points,
    a.weight_pct,
    g.points_earned,
    row_number() OVER (
      PARTITION BY e.student_id, a.id
      ORDER BY sub.attempt_number DESC
    ) AS rn
  FROM enrolments e
  JOIN class_sections cs ON cs.id = e.section_id
  JOIN terms t ON t.id = cs.term_id
  JOIN courses c ON c.id = cs.course_id
  JOIN submissions sub ON sub.enrolment_id = e.id
  JOIN assignments a ON a.id = sub.assignment_id
  JOIN grades g ON g.submission_id = sub.id
  WHERE t.code = '2025-FALL'
    AND c.code = 'CS101'
    AND cs.section_code = 'A'
    AND e.status = 'enrolled'
)
SELECT
  s.student_number,
  s.full_name,
  count(ga.assignment_id) AS graded_assignments,
  round(sum((ga.points_earned / ga.max_points) * ga.weight_pct), 2) AS weighted_points_earned,
  sum(ga.weight_pct) AS graded_weight_pct
FROM graded_attempts ga
JOIN students s ON s.id = ga.student_id
WHERE ga.rn = 1
GROUP BY s.student_number, s.full_name
ORDER BY weighted_points_earned DESC;
