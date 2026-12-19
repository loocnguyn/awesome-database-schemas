CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE terms (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code text NOT NULL UNIQUE,
  name text NOT NULL,
  starts_on date NOT NULL,
  ends_on date NOT NULL,
  status text NOT NULL CHECK (status IN ('planned', 'active', 'closed')),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (ends_on > starts_on)
);

CREATE TABLE rooms (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code text NOT NULL UNIQUE,
  building text NOT NULL,
  capacity integer NOT NULL CHECK (capacity > 0),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE teachers (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  email text NOT NULL UNIQUE,
  full_name text NOT NULL,
  department text NOT NULL,
  status text NOT NULL CHECK (status IN ('active', 'on_leave', 'inactive')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE students (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  student_number text NOT NULL UNIQUE,
  email text NOT NULL UNIQUE,
  full_name text NOT NULL,
  status text NOT NULL CHECK (status IN ('active', 'graduated', 'withdrawn')),
  enrolled_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE courses (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code text NOT NULL UNIQUE,
  title text NOT NULL,
  credits smallint NOT NULL CHECK (credits BETWEEN 1 AND 12),
  status text NOT NULL CHECK (status IN ('active', 'archived')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE class_sections (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  term_id bigint NOT NULL REFERENCES terms (id) ON DELETE RESTRICT,
  course_id bigint NOT NULL REFERENCES courses (id) ON DELETE RESTRICT,
  teacher_id bigint NOT NULL REFERENCES teachers (id) ON DELETE RESTRICT,
  section_code text NOT NULL,
  capacity integer NOT NULL CHECK (capacity > 0),
  status text NOT NULL CHECK (status IN ('open', 'closed', 'cancelled')),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (term_id, course_id, section_code),
  -- Supports the composite foreign key from section_meetings so term and teacher stay in sync.
  UNIQUE (id, term_id, teacher_id)
);

CREATE INDEX class_sections_course_id_idx ON class_sections (course_id);
CREATE INDEX class_sections_teacher_id_idx ON class_sections (teacher_id);

CREATE TABLE section_meetings (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  section_id bigint NOT NULL,
  term_id bigint NOT NULL,
  teacher_id bigint NOT NULL,
  room_id bigint NOT NULL REFERENCES rooms (id) ON DELETE RESTRICT,
  -- ISO day of week: 1 is Monday, 7 is Sunday.
  day_of_week smallint NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
  -- Minutes since midnight so half-open int4range allows back-to-back classes.
  start_minute integer NOT NULL CHECK (start_minute BETWEEN 0 AND 1439),
  end_minute integer NOT NULL CHECK (end_minute BETWEEN 1 AND 1440),
  CHECK (end_minute > start_minute),
  FOREIGN KEY (section_id, term_id, teacher_id)
    REFERENCES class_sections (id, term_id, teacher_id)
    ON DELETE CASCADE
    ON UPDATE CASCADE,
  CONSTRAINT section_meetings_no_room_overlap
    EXCLUDE USING gist (
      term_id WITH =,
      room_id WITH =,
      day_of_week WITH =,
      int4range(start_minute, end_minute, '[)') WITH &&
    ),
  CONSTRAINT section_meetings_no_teacher_overlap
    EXCLUDE USING gist (
      term_id WITH =,
      teacher_id WITH =,
      day_of_week WITH =,
      int4range(start_minute, end_minute, '[)') WITH &&
    )
);

CREATE INDEX section_meetings_section_id_idx
  ON section_meetings (section_id, term_id, teacher_id);
CREATE INDEX section_meetings_room_id_idx
  ON section_meetings (room_id, term_id, day_of_week, start_minute);
CREATE INDEX section_meetings_teacher_id_idx
  ON section_meetings (teacher_id, term_id, day_of_week, start_minute);

CREATE TABLE enrolments (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  student_id bigint NOT NULL REFERENCES students (id) ON DELETE RESTRICT,
  section_id bigint NOT NULL REFERENCES class_sections (id) ON DELETE RESTRICT,
  status text NOT NULL CHECK (status IN ('enrolled', 'dropped', 'completed')),
  enrolled_at timestamptz NOT NULL DEFAULT now(),
  dropped_at timestamptz,
  CHECK ((status = 'dropped') = (dropped_at IS NOT NULL)),
  -- Supports the composite foreign key from submissions so students only submit in their section.
  UNIQUE (id, section_id)
);

-- Allows a student who dropped a section to re-enrol later while preventing duplicate active enrolments.
CREATE UNIQUE INDEX enrolments_active_student_section_idx
  ON enrolments (student_id, section_id)
  WHERE status IN ('enrolled', 'completed');

CREATE INDEX enrolments_student_id_idx ON enrolments (student_id, status);
CREATE INDEX enrolments_section_id_idx ON enrolments (section_id, status);

CREATE TABLE assignments (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  section_id bigint NOT NULL REFERENCES class_sections (id) ON DELETE CASCADE,
  title text NOT NULL,
  max_points numeric(6, 2) NOT NULL CHECK (max_points > 0),
  weight_pct numeric(5, 2) NOT NULL CHECK (weight_pct > 0 AND weight_pct <= 100),
  due_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (section_id, title),
  -- Supports the composite foreign key from submissions so assignment and enrolment share one section.
  UNIQUE (id, section_id)
);

CREATE TABLE submissions (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  section_id bigint NOT NULL,
  assignment_id bigint NOT NULL,
  enrolment_id bigint NOT NULL,
  attempt_number integer NOT NULL CHECK (attempt_number >= 1),
  content_url text NOT NULL,
  status text NOT NULL CHECK (status IN ('submitted', 'late', 'graded', 'returned')),
  submitted_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (assignment_id, enrolment_id, attempt_number),
  FOREIGN KEY (assignment_id, section_id)
    REFERENCES assignments (id, section_id)
    ON DELETE CASCADE,
  FOREIGN KEY (enrolment_id, section_id)
    REFERENCES enrolments (id, section_id)
    ON DELETE RESTRICT
);

CREATE INDEX submissions_enrolment_id_idx ON submissions (enrolment_id, section_id);
CREATE INDEX submissions_section_id_idx ON submissions (section_id, status);

CREATE TABLE grades (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  submission_id bigint NOT NULL UNIQUE REFERENCES submissions (id) ON DELETE CASCADE,
  grader_id bigint NOT NULL REFERENCES teachers (id) ON DELETE RESTRICT,
  points_earned numeric(6, 2) NOT NULL CHECK (points_earned >= 0),
  letter_grade text CHECK (letter_grade IS NULL OR letter_grade IN ('A', 'B', 'C', 'D', 'F')),
  feedback text,
  graded_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX grades_grader_id_idx ON grades (grader_id);
