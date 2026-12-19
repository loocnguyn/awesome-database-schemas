-- A room cannot host two overlapping classes in the same term.
DO $$
DECLARE
  v_section_id bigint;
  v_term_id bigint;
  v_teacher_id bigint;
  v_room_id bigint;
BEGIN
  SELECT cs.id, cs.term_id, cs.teacher_id
  INTO STRICT v_section_id, v_term_id, v_teacher_id
  FROM class_sections cs
  JOIN terms t ON t.id = cs.term_id
  JOIN courses c ON c.id = cs.course_id
  WHERE t.code = '2025-FALL' AND c.code = 'MATH110' AND cs.section_code = 'A';

  SELECT id INTO STRICT v_room_id FROM rooms WHERE code = 'SCI-101';

  INSERT INTO section_meetings (section_id, term_id, teacher_id, room_id, day_of_week, start_minute, end_minute)
  VALUES (v_section_id, v_term_id, v_teacher_id, v_room_id, 1, 570, 660);

  RAISE EXCEPTION 'accepted bad data: overlapping room booking';
EXCEPTION
  WHEN exclusion_violation THEN NULL;
END $$;

-- A teacher cannot teach two overlapping classes in the same term even in different rooms.
DO $$
DECLARE
  v_section_id bigint;
  v_term_id bigint;
  v_teacher_id bigint;
  v_room_id bigint;
BEGIN
  SELECT cs.id, cs.term_id, cs.teacher_id
  INTO STRICT v_section_id, v_term_id, v_teacher_id
  FROM class_sections cs
  JOIN terms t ON t.id = cs.term_id
  JOIN courses c ON c.id = cs.course_id
  WHERE t.code = '2025-FALL' AND c.code = 'CS101' AND cs.section_code = 'A';

  SELECT id INTO STRICT v_room_id FROM rooms WHERE code = 'ENG-305';

  INSERT INTO section_meetings (section_id, term_id, teacher_id, room_id, day_of_week, start_minute, end_minute)
  VALUES (v_section_id, v_term_id, v_teacher_id, v_room_id, 1, 600, 690);

  RAISE EXCEPTION 'accepted bad data: overlapping teacher schedule';
EXCEPTION
  WHEN exclusion_violation THEN NULL;
END $$;

-- A student cannot have two active enrolments in the same class section.
DO $$
DECLARE
  v_student_id bigint;
  v_section_id bigint;
BEGIN
  SELECT id INTO STRICT v_student_id FROM students WHERE student_number = 'S2025001';

  SELECT cs.id INTO STRICT v_section_id
  FROM class_sections cs
  JOIN terms t ON t.id = cs.term_id
  JOIN courses c ON c.id = cs.course_id
  WHERE t.code = '2025-FALL' AND c.code = 'CS101' AND cs.section_code = 'A';

  INSERT INTO enrolments (student_id, section_id, status, enrolled_at, dropped_at)
  VALUES (v_student_id, v_section_id, 'enrolled', '2025-09-02T10:00:00Z', NULL);

  RAISE EXCEPTION 'accepted bad data: duplicate active enrolment';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

-- A student cannot submit work for an assignment in a section different from their enrolment.
DO $$
DECLARE
  v_assignment_id bigint;
  v_assignment_section_id bigint;
  v_enrolment_id bigint;
BEGIN
  SELECT a.id, a.section_id
  INTO STRICT v_assignment_id, v_assignment_section_id
  FROM assignments a
  JOIN class_sections cs ON cs.id = a.section_id
  JOIN terms t ON t.id = cs.term_id
  JOIN courses c ON c.id = cs.course_id
  WHERE t.code = '2025-FALL' AND c.code = 'MATH110' AND a.title = 'Matrix Proof Set 1';

  SELECT e.id INTO STRICT v_enrolment_id
  FROM enrolments e
  JOIN students s ON s.id = e.student_id
  JOIN class_sections cs ON cs.id = e.section_id
  JOIN terms t ON t.id = cs.term_id
  JOIN courses c ON c.id = cs.course_id
  WHERE s.student_number = 'S2025001'
    AND t.code = '2025-FALL'
    AND c.code = 'CS101'
    AND e.status = 'enrolled';

  INSERT INTO submissions (section_id, assignment_id, enrolment_id, attempt_number, content_url, status, submitted_at)
  VALUES (v_assignment_section_id, v_assignment_id, v_enrolment_id, 1, 'https://files.example.com/sub/wrong-section.pdf', 'submitted', '2025-09-22T12:00:00Z');

  RAISE EXCEPTION 'accepted bad data: cross-section submission';
EXCEPTION
  WHEN foreign_key_violation THEN NULL;
END $$;

-- A dropped enrolment must include a dropped_at timestamp.
DO $$
DECLARE
  v_student_id bigint;
  v_section_id bigint;
BEGIN
  SELECT id INTO STRICT v_student_id FROM students WHERE student_number = 'S2025005';

  SELECT cs.id INTO STRICT v_section_id
  FROM class_sections cs
  JOIN terms t ON t.id = cs.term_id
  JOIN courses c ON c.id = cs.course_id
  WHERE t.code = '2025-FALL' AND c.code = 'HIST105' AND cs.section_code = 'A';

  INSERT INTO enrolments (student_id, section_id, status, enrolled_at, dropped_at)
  VALUES (v_student_id, v_section_id, 'dropped', '2025-09-02T10:00:00Z', NULL);

  RAISE EXCEPTION 'accepted bad data: dropped enrolment without dropped_at';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- A class meeting cannot end at or before its start minute.
DO $$
DECLARE
  v_section_id bigint;
  v_term_id bigint;
  v_teacher_id bigint;
  v_room_id bigint;
BEGIN
  SELECT cs.id, cs.term_id, cs.teacher_id
  INTO STRICT v_section_id, v_term_id, v_teacher_id
  FROM class_sections cs
  JOIN terms t ON t.id = cs.term_id
  JOIN courses c ON c.id = cs.course_id
  WHERE t.code = '2025-FALL' AND c.code = 'HIST105' AND cs.section_code = 'A';

  SELECT id INTO STRICT v_room_id FROM rooms WHERE code = 'ENG-305';

  INSERT INTO section_meetings (section_id, term_id, teacher_id, room_id, day_of_week, start_minute, end_minute)
  VALUES (v_section_id, v_term_id, v_teacher_id, v_room_id, 5, 720, 720);

  RAISE EXCEPTION 'accepted bad data: meeting ends at start minute';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;
