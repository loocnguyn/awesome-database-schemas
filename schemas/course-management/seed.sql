INSERT INTO terms (code, name, starts_on, ends_on, status, created_at) VALUES
  ('2025-SPRING', 'Spring 2025', '2025-01-13', '2025-05-16', 'closed', '2024-10-01T09:00:00Z'),
  ('2025-FALL', 'Fall 2025', '2025-09-01', '2025-12-19', 'active', '2025-04-01T09:00:00Z'),
  ('2026-SPRING', 'Spring 2026', '2026-01-12', '2026-05-15', 'planned', '2025-08-15T09:00:00Z');

INSERT INTO rooms (code, building, capacity, is_active, created_at) VALUES
  ('SCI-101', 'Science Hall', 35, true, '2024-08-01T08:00:00Z'),
  ('SCI-204', 'Science Hall', 40, true, '2024-08-01T08:00:00Z'),
  ('HUM-110', 'Humanities Building', 45, true, '2024-08-01T08:00:00Z'),
  ('ENG-305', 'Engineering Center', 30, true, '2024-08-01T08:00:00Z');

INSERT INTO teachers (email, full_name, department, status, created_at) VALUES
  ('clara.patel@example.com', 'Clara Patel', 'Computer Science', 'active', '2024-08-10T09:00:00Z'),
  ('david.okafor@example.com', 'David Okafor', 'Mathematics', 'active', '2024-08-10T09:00:00Z'),
  ('elena.rossi@example.com', 'Elena Rossi', 'History', 'active', '2024-08-10T09:00:00Z'),
  ('marcus.chen@example.com', 'Marcus Chen', 'Computer Science', 'active', '2024-08-12T09:00:00Z');

INSERT INTO students (student_number, email, full_name, status, enrolled_at) VALUES
  ('S2025001', 'nina.alvarez@example.com', 'Nina Alvarez', 'active', '2025-08-20T10:00:00Z'),
  ('S2025002', 'liam.novak@example.com', 'Liam Novak', 'active', '2025-08-20T10:15:00Z'),
  ('S2025003', 'priya.nair@example.com', 'Priya Nair', 'active', '2025-08-20T10:30:00Z'),
  ('S2025004', 'sam.haddad@example.com', 'Sam Haddad', 'active', '2025-08-21T09:00:00Z'),
  ('S2025005', 'hannah.kim@example.com', 'Hannah Kim', 'active', '2025-08-21T09:30:00Z'),
  ('S2025006', 'owen.brooks@example.com', 'Owen Brooks', 'active', '2024-12-10T11:00:00Z');

INSERT INTO courses (code, title, credits, status, created_at) VALUES
  ('CS101', 'Introduction to Databases', 4, 'active', '2024-08-05T09:00:00Z'),
  ('CS202', 'Operating Systems', 4, 'active', '2024-08-05T09:00:00Z'),
  ('MATH110', 'Linear Algebra', 3, 'active', '2024-08-05T09:00:00Z'),
  ('HIST105', 'World History', 3, 'active', '2024-08-05T09:00:00Z'),
  ('CS305', 'Distributed Systems', 4, 'active', '2025-05-01T09:00:00Z');

INSERT INTO class_sections (term_id, course_id, teacher_id, section_code, capacity, status, created_at)
SELECT t.id, c.id, te.id, v.section_code, v.capacity, v.status, v.created_at
FROM (VALUES
  ('2025-FALL', 'CS101', 'clara.patel@example.com', 'A', 30, 'open', '2025-06-01T09:00:00Z'::timestamptz),
  ('2025-FALL', 'CS202', 'marcus.chen@example.com', 'A', 25, 'open', '2025-06-01T09:05:00Z'::timestamptz),
  ('2025-FALL', 'MATH110', 'david.okafor@example.com', 'A', 35, 'open', '2025-06-01T09:10:00Z'::timestamptz),
  ('2025-FALL', 'HIST105', 'elena.rossi@example.com', 'A', 40, 'open', '2025-06-01T09:15:00Z'::timestamptz),
  ('2025-SPRING', 'CS101', 'clara.patel@example.com', 'A', 30, 'closed', '2024-11-01T09:00:00Z'::timestamptz),
  ('2026-SPRING', 'CS305', 'clara.patel@example.com', 'A', 25, 'open', '2025-09-01T09:00:00Z'::timestamptz)
) AS v(term_code, course_code, teacher_email, section_code, capacity, status, created_at)
JOIN terms t ON t.code = v.term_code
JOIN courses c ON c.code = v.course_code
JOIN teachers te ON te.email = v.teacher_email;

INSERT INTO section_meetings (section_id, term_id, teacher_id, room_id, day_of_week, start_minute, end_minute)
SELECT cs.id, cs.term_id, cs.teacher_id, r.id, v.day_of_week, v.start_minute, v.end_minute
FROM (VALUES
  ('2025-FALL', 'CS101', 'A', 'SCI-101', 1, 540, 630),
  ('2025-FALL', 'CS101', 'A', 'SCI-101', 3, 540, 630),
  ('2025-FALL', 'CS202', 'A', 'SCI-101', 1, 630, 720),
  ('2025-FALL', 'CS202', 'A', 'SCI-101', 3, 630, 720),
  ('2025-FALL', 'MATH110', 'A', 'SCI-204', 2, 600, 690),
  ('2025-FALL', 'MATH110', 'A', 'SCI-204', 4, 600, 690),
  ('2025-FALL', 'HIST105', 'A', 'HUM-110', 1, 540, 630),
  ('2025-FALL', 'HIST105', 'A', 'HUM-110', 3, 540, 630),
  ('2025-SPRING', 'CS101', 'A', 'SCI-101', 1, 540, 630)
) AS v(term_code, course_code, section_code, room_code, day_of_week, start_minute, end_minute)
JOIN terms t ON t.code = v.term_code
JOIN courses c ON c.code = v.course_code
JOIN class_sections cs
  ON cs.term_id = t.id
 AND cs.course_id = c.id
 AND cs.section_code = v.section_code
JOIN rooms r ON r.code = v.room_code;

INSERT INTO enrolments (student_id, section_id, status, enrolled_at, dropped_at)
SELECT s.id, cs.id, v.status, v.enrolled_at, v.dropped_at
FROM (VALUES
  ('S2025001', '2025-FALL', 'CS101', 'A', 'enrolled', '2025-08-25T10:00:00Z'::timestamptz, NULL::timestamptz),
  ('S2025002', '2025-FALL', 'CS101', 'A', 'enrolled', '2025-08-25T10:15:00Z'::timestamptz, NULL::timestamptz),
  ('S2025003', '2025-FALL', 'CS101', 'A', 'enrolled', '2025-08-25T10:30:00Z'::timestamptz, NULL::timestamptz),
  ('S2025004', '2025-FALL', 'CS101', 'A', 'dropped', '2025-08-25T11:00:00Z'::timestamptz, '2025-09-10T14:00:00Z'::timestamptz),
  ('S2025005', '2025-FALL', 'CS101', 'A', 'enrolled', '2025-08-26T09:00:00Z'::timestamptz, NULL::timestamptz),
  ('S2025001', '2025-FALL', 'CS202', 'A', 'enrolled', '2025-08-26T09:30:00Z'::timestamptz, NULL::timestamptz),
  ('S2025006', '2025-FALL', 'CS202', 'A', 'enrolled', '2025-08-26T10:00:00Z'::timestamptz, NULL::timestamptz),
  ('S2025002', '2025-FALL', 'MATH110', 'A', 'enrolled', '2025-08-26T10:30:00Z'::timestamptz, NULL::timestamptz),
  ('S2025003', '2025-FALL', 'MATH110', 'A', 'enrolled', '2025-08-26T11:00:00Z'::timestamptz, NULL::timestamptz),
  ('S2025004', '2025-FALL', 'MATH110', 'A', 'enrolled', '2025-08-26T11:30:00Z'::timestamptz, NULL::timestamptz),
  ('S2025006', '2025-SPRING', 'CS101', 'A', 'completed', '2025-01-05T10:00:00Z'::timestamptz, NULL::timestamptz)
) AS v(student_number, term_code, course_code, section_code, status, enrolled_at, dropped_at)
JOIN students s ON s.student_number = v.student_number
JOIN terms t ON t.code = v.term_code
JOIN courses c ON c.code = v.course_code
JOIN class_sections cs
  ON cs.term_id = t.id
 AND cs.course_id = c.id
 AND cs.section_code = v.section_code;

INSERT INTO assignments (section_id, title, max_points, weight_pct, due_at, created_at)
SELECT cs.id, v.title, v.max_points, v.weight_pct, v.due_at, v.created_at
FROM (VALUES
  ('2025-FALL', 'CS101', 'A', 'SQL Basics Lab', 100.00, 20.00, '2025-09-20T23:59:00Z'::timestamptz, '2025-09-02T09:00:00Z'::timestamptz),
  ('2025-FALL', 'CS101', 'A', 'Schema Design Project', 100.00, 30.00, '2025-10-15T23:59:00Z'::timestamptz, '2025-09-15T09:00:00Z'::timestamptz),
  ('2025-FALL', 'CS202', 'A', 'Process Scheduler Lab', 100.00, 25.00, '2025-10-01T23:59:00Z'::timestamptz, '2025-09-05T09:00:00Z'::timestamptz),
  ('2025-FALL', 'MATH110', 'A', 'Matrix Proof Set 1', 50.00, 15.00, '2025-09-25T23:59:00Z'::timestamptz, '2025-09-04T09:00:00Z'::timestamptz),
  ('2025-FALL', 'HIST105', 'A', 'Primary Source Essay', 100.00, 25.00, '2025-10-05T23:59:00Z'::timestamptz, '2025-09-06T09:00:00Z'::timestamptz),
  ('2025-SPRING', 'CS101', 'A', 'Final Database Project', 100.00, 40.00, '2025-05-10T23:59:00Z'::timestamptz, '2025-04-01T09:00:00Z'::timestamptz)
) AS v(term_code, course_code, section_code, title, max_points, weight_pct, due_at, created_at)
JOIN terms t ON t.code = v.term_code
JOIN courses c ON c.code = v.course_code
JOIN class_sections cs
  ON cs.term_id = t.id
 AND cs.course_id = c.id
 AND cs.section_code = v.section_code;

INSERT INTO submissions (section_id, assignment_id, enrolment_id, attempt_number, content_url, status, submitted_at)
SELECT cs.id, a.id, e.id, v.attempt_number, v.content_url, v.status, v.submitted_at
FROM (VALUES
  ('S2025001', '2025-FALL', 'CS101', 'A', 'SQL Basics Lab', 1, 'https://files.example.com/sub/nina-sql-v1.zip', 'graded', '2025-09-19T18:20:00Z'::timestamptz),
  ('S2025002', '2025-FALL', 'CS101', 'A', 'SQL Basics Lab', 1, 'https://files.example.com/sub/liam-sql-v1.zip', 'graded', '2025-09-20T16:10:00Z'::timestamptz),
  ('S2025003', '2025-FALL', 'CS101', 'A', 'SQL Basics Lab', 1, 'https://files.example.com/sub/priya-sql-v1.zip', 'late', '2025-09-21T08:15:00Z'::timestamptz),
  ('S2025005', '2025-FALL', 'CS101', 'A', 'SQL Basics Lab', 1, 'https://files.example.com/sub/hannah-sql-v1.zip', 'submitted', '2025-09-20T22:45:00Z'::timestamptz),
  ('S2025001', '2025-FALL', 'CS101', 'A', 'Schema Design Project', 1, 'https://files.example.com/sub/nina-schema-v1.pdf', 'returned', '2025-10-12T15:00:00Z'::timestamptz),
  ('S2025001', '2025-FALL', 'CS101', 'A', 'Schema Design Project', 2, 'https://files.example.com/sub/nina-schema-v2.pdf', 'graded', '2025-10-14T19:30:00Z'::timestamptz),
  ('S2025002', '2025-FALL', 'MATH110', 'A', 'Matrix Proof Set 1', 1, 'https://files.example.com/sub/liam-math-v1.pdf', 'graded', '2025-09-24T20:00:00Z'::timestamptz),
  ('S2025006', '2025-SPRING', 'CS101', 'A', 'Final Database Project', 1, 'https://files.example.com/sub/owen-final-v1.zip', 'graded', '2025-05-09T21:00:00Z'::timestamptz)
) AS v(student_number, term_code, course_code, section_code, assignment_title, attempt_number, content_url, status, submitted_at)
JOIN students s ON s.student_number = v.student_number
JOIN terms t ON t.code = v.term_code
JOIN courses c ON c.code = v.course_code
JOIN class_sections cs
  ON cs.term_id = t.id
 AND cs.course_id = c.id
 AND cs.section_code = v.section_code
JOIN assignments a
  ON a.section_id = cs.id
 AND a.title = v.assignment_title
JOIN enrolments e
  ON e.student_id = s.id
 AND e.section_id = cs.id
 AND e.status IN ('enrolled', 'completed');

INSERT INTO grades (submission_id, grader_id, points_earned, letter_grade, feedback, graded_at)
SELECT sub.id, te.id, v.points_earned, v.letter_grade, v.feedback, v.graded_at
FROM (VALUES
  ('S2025001', '2025-FALL', 'CS101', 'A', 'SQL Basics Lab', 1, 'clara.patel@example.com', 94.00, 'A', 'Clean joins and well structured queries.', '2025-09-22T10:00:00Z'::timestamptz),
  ('S2025002', '2025-FALL', 'CS101', 'A', 'SQL Basics Lab', 1, 'clara.patel@example.com', 82.50, 'B', 'Good queries, missed one edge case on NULL handling.', '2025-09-22T10:30:00Z'::timestamptz),
  ('S2025001', '2025-FALL', 'CS101', 'A', 'Schema Design Project', 2, 'clara.patel@example.com', 96.00, 'A', 'Strong constraints and clear normalization.', '2025-10-16T11:00:00Z'::timestamptz),
  ('S2025002', '2025-FALL', 'MATH110', 'A', 'Matrix Proof Set 1', 1, 'david.okafor@example.com', 46.00, 'A', 'Clear step-by-step proofs.', '2025-09-27T14:00:00Z'::timestamptz),
  ('S2025006', '2025-SPRING', 'CS101', 'A', 'Final Database Project', 1, 'clara.patel@example.com', 88.00, 'B', 'Solid indexing strategy and clean SQL.', '2025-05-12T16:00:00Z'::timestamptz)
) AS v(student_number, term_code, course_code, section_code, assignment_title, attempt_number, grader_email, points_earned, letter_grade, feedback, graded_at)
JOIN students s ON s.student_number = v.student_number
JOIN terms t ON t.code = v.term_code
JOIN courses c ON c.code = v.course_code
JOIN class_sections cs
  ON cs.term_id = t.id
 AND cs.course_id = c.id
 AND cs.section_code = v.section_code
JOIN assignments a
  ON a.section_id = cs.id
 AND a.title = v.assignment_title
JOIN enrolments e
  ON e.student_id = s.id
 AND e.section_id = cs.id
 AND e.status IN ('enrolled', 'completed')
JOIN submissions sub
  ON sub.assignment_id = a.id
 AND sub.enrolment_id = e.id
 AND sub.attempt_number = v.attempt_number
JOIN teachers te ON te.email = v.grader_email;
