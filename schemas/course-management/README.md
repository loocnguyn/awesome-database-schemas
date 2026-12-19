# Course Management

Fits schools, universities, and training centers that schedule class sections, manage student enrolments, and grade coursework.

## Diagram

```mermaid
erDiagram
    terms {
        bigint id PK
        text code UK
        date starts_on
        date ends_on
        text status
    }
    rooms {
        bigint id PK
        text code UK
        text building
        integer capacity
    }
    teachers {
        bigint id PK
        text email UK
        text full_name
        text department
        text status
    }
    students {
        bigint id PK
        text student_number UK
        text email UK
        text full_name
        text status
    }
    courses {
        bigint id PK
        text code UK
        text title
        smallint credits
        text status
    }
    class_sections {
        bigint id PK
        bigint term_id FK
        bigint course_id FK
        bigint teacher_id FK
        text section_code
        integer capacity
    }
    section_meetings {
        bigint id PK
        bigint section_id FK
        bigint term_id FK
        bigint teacher_id FK
        bigint room_id FK
        smallint day_of_week
    }
    enrolments {
        bigint id PK
        bigint student_id FK
        bigint section_id FK
        text status
        timestamptz dropped_at
    }
    assignments {
        bigint id PK
        bigint section_id FK
        text title
        numeric max_points
        numeric weight_pct
        timestamptz due_at
    }
    submissions {
        bigint id PK
        bigint section_id FK
        bigint assignment_id FK
        bigint enrolment_id FK
        integer attempt_number
        text status
    }
    grades {
        bigint id PK
        bigint submission_id FK
        bigint grader_id FK
        numeric points_earned
        text letter_grade
    }

    terms ||--o{ class_sections : schedules
    courses ||--o{ class_sections : offers
    teachers ||--o{ class_sections : teaches
    class_sections ||--o{ section_meetings : meets_at
    rooms ||--o{ section_meetings : hosts
    students ||--o{ enrolments : joins
    class_sections ||--o{ enrolments : contains
    class_sections ||--o{ assignments : defines
    assignments ||--o{ submissions : receives
    enrolments ||--o{ submissions : submits
    submissions ||--o| grades : receives
    teachers ||--o{ grades : assigns
```

## Rules the database keeps

- Every term ends after it starts (`ends_on > starts_on`) and has a unique code.
- Rooms, courses, teachers, and students have unique codes, numbers, or emails, and positive capacities or valid credit counts.
- Within a term, a room cannot host two overlapping weekly class meetings (`section_meetings_no_room_overlap`).
- Within a term, a teacher cannot teach two overlapping weekly class meetings (`section_meetings_no_teacher_overlap`).
- Every meeting ends after it starts, and `section_meetings` stays tied to its section's term and teacher via a composite foreign key with `ON UPDATE CASCADE`.
- A student can have at most one active or completed enrolment per section, while still allowing re-enrolment after a drop.
- Dropped enrolments must have `dropped_at`, and non-dropped enrolments must have `dropped_at` set to NULL.
- A submission can only link an assignment and an enrolment that belong to the same class section.
- Each submission can receive at most one grade, with non-negative points earned.

## Design decisions

- **Store weekly slots as minutes since midnight with half-open `int4range`**: Using `int4range(start_minute, end_minute, '[)')` in GiST exclusion constraints prevents overlapping bookings while letting back-to-back classes meet at 10:30 when the prior class ends at 10:30. Choose `tstzrange` on individual session rows instead if classes do not repeat on a fixed weekly timetable.
- **Keep `term_id` and `teacher_id` on `section_meetings` with a composite foreign key**: PostgreSQL exclusion constraints work on one table at a time. Carrying `(section_id, term_id, teacher_id)` via a composite foreign key with `ON UPDATE CASCADE` keeps the timetable consistent and re-checks teacher conflicts whenever a section changes teachers. Choose a separate `meeting_teachers` join table instead if multiple co-teachers share one section.
- **Allow multiple submission attempts per assignment**: Keying submissions by `(assignment_id, enrolment_id, attempt_number)` preserves revision history when a teacher returns work for resubmission. Choose `UNIQUE (assignment_id, enrolment_id)` if students only ever submit once.
- **Allow `points_earned` without an upper cap against `max_points`**: Teachers often award extra credit above `max_points`, and enforcing a cross-table cap would require a trigger or duplicating `max_points`. Add a trigger if your grading policy strictly forbids extra credit.
- **Use a partial unique index for active enrolments**: Filtering `WHERE status IN ('enrolled', 'completed')` keeps dropped history while blocking duplicate active enrolments. Use a full unique constraint on `(student_id, section_id)` if dropped students update their existing row in place instead of creating a new enrolment row.

## When it grows

- **Enforce section seat limits under heavy registration traffic**: When popular classes fill up in seconds and concurrent enrolments can overshoot `capacity`, add a lock on the `class_sections` row (`SELECT ... FOR UPDATE`) or maintain an `enrolled_count` column with a `CHECK (enrolled_count <= capacity)` updated by trigger.
- **Add calendar exceptions and attendance rows**: When you need to cancel a single holiday session or record per-day attendance, expand weekly `section_meetings` into concrete `class_sessions` rows with `tstzrange` timestamps.
- **Support gradebooks with rubrics and final term transcripts**: When teachers grade by rubric criteria or the registrar needs locked final GPA records, add `rubric_criteria` and an immutable `final_grades` table per enrolment.
