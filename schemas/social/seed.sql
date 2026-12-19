INSERT INTO profiles (handle, email, display_name, bio, avatar_url, is_private, created_at) VALUES
  ('mina_choi', 'mina.choi@example.com', 'Mina Choi', 'Database notes and coastal trails.', 'https://cdn.example.com/avatars/mina.jpg', false, '2026-03-01 09:00:00+00'),
  ('leo_vargas', 'leo.vargas@example.com', 'Leo Vargas', 'Street photos and espresso experiments.', 'https://cdn.example.com/avatars/leo.jpg', false, '2026-03-04 10:30:00+00'),
  ('amara_osei', 'amara.osei@example.com', 'Amara Osei', 'Weekend baker and SQL tinkerer.', 'https://cdn.example.com/avatars/amara.jpg', false, '2026-03-08 12:15:00+00'),
  ('jonas_berg', 'jonas.berg@example.com', 'Jonas Berg', 'Mountain hiking logs from northern trails.', 'https://cdn.example.com/avatars/jonas.jpg', false, '2026-03-12 08:45:00+00'),
  ('farah_ali', 'farah.ali@example.com', 'Farah Ali', 'Private sketchbook and design notes.', 'https://cdn.example.com/avatars/farah.jpg', true, '2026-03-18 14:00:00+00'),
  ('devon_clark', 'devon.clark@example.com', 'Devon Clark', 'Reading, running, and small side projects.', 'https://cdn.example.com/avatars/devon.jpg', false, '2026-03-22 17:20:00+00');

INSERT INTO follows (follower_profile_id, followed_profile_id, status, created_at, accepted_at)
SELECT f1.id, f2.id, v.status, v.created_at, v.accepted_at
FROM (VALUES
  ('leo_vargas', 'mina_choi', 'accepted', '2026-04-01 10:00:00+00'::timestamptz, '2026-04-01 10:00:00+00'::timestamptz),
  ('leo_vargas', 'amara_osei', 'accepted', '2026-04-02 11:00:00+00'::timestamptz, '2026-04-02 11:00:00+00'::timestamptz),
  ('leo_vargas', 'jonas_berg', 'accepted', '2026-04-03 12:00:00+00'::timestamptz, '2026-04-03 12:00:00+00'::timestamptz),
  ('mina_choi', 'leo_vargas', 'accepted', '2026-04-04 09:30:00+00'::timestamptz, '2026-04-04 09:30:00+00'::timestamptz),
  ('mina_choi', 'jonas_berg', 'accepted', '2026-04-05 14:00:00+00'::timestamptz, '2026-04-05 14:00:00+00'::timestamptz),
  ('amara_osei', 'mina_choi', 'accepted', '2026-04-06 16:00:00+00'::timestamptz, '2026-04-06 16:00:00+00'::timestamptz),
  ('jonas_berg', 'mina_choi', 'accepted', '2026-04-07 08:00:00+00'::timestamptz, '2026-04-07 08:00:00+00'::timestamptz),
  ('devon_clark', 'mina_choi', 'accepted', '2026-04-10 19:00:00+00'::timestamptz, '2026-04-10 19:00:00+00'::timestamptz),
  ('devon_clark', 'farah_ali', 'pending', '2026-09-01 09:00:00+00'::timestamptz, NULL::timestamptz)
) AS v(follower_handle, followed_handle, status, created_at, accepted_at)
JOIN profiles f1 ON f1.handle = v.follower_handle
JOIN profiles f2 ON f2.handle = v.followed_handle;

INSERT INTO posts (short_code, author_profile_id, body, visibility, is_pinned, created_at)
SELECT v.short_code, p.id, v.body, v.visibility, v.is_pinned, v.created_at
FROM (VALUES
  ('P001aB', 'mina_choi', 'Partial unique indexes in PostgreSQL solve so many real business rules cleanly. #postgres', 'public', true, '2026-09-01 08:00:00+00'::timestamptz),
  ('P002cD', 'mina_choi', 'Early fog clearing over the headlands trail this morning. #hiking #photography', 'public', false, '2026-09-02 07:30:00+00'::timestamptz),
  ('P003eF', 'leo_vargas', 'Late afternoon shadows along the old station platform. #photography #minimalism', 'public', true, '2026-09-02 16:15:00+00'::timestamptz),
  ('P004gH', 'amara_osei', 'Sourdough loaf tested with a 24 hour cold ferment and a crisp crust. #cooking', 'public', false, '2026-09-03 11:00:00+00'::timestamptz),
  ('P005iJ', 'jonas_berg', 'Quick clip from the ridge crossing at 1800 meters. #hiking #photography', 'public', false, '2026-09-03 15:40:00+00'::timestamptz),
  ('P006kL', 'amara_osei', 'Notes on indexing foreign keys before queries slow down. #postgres', 'followers', false, '2026-09-04 09:20:00+00'::timestamptz),
  ('P007mN', 'devon_clark', 'Old draft notes from last winter project. #minimalism', 'archived', false, '2026-09-01 06:00:00+00'::timestamptz)
) AS v(short_code, author_handle, body, visibility, is_pinned, created_at)
JOIN profiles p ON p.handle = v.author_handle;

INSERT INTO media_items (post_id, position, media_type, url, alt_text, width, height, duration_seconds, created_at)
SELECT p.id, v.position, v.media_type, v.url, v.alt_text, v.width, v.height, v.duration_seconds, p.created_at
FROM (VALUES
  ('P001aB', 1, 'image', 'https://cdn.example.com/media/pg-index-diagram.png', 'Diagram of a partial unique index', 1600, 900, NULL::integer),
  ('P002cD', 1, 'image', 'https://cdn.example.com/media/coast-fog-1.jpg', 'Foggy cliffside trail at sunrise', 2048, 1365, NULL::integer),
  ('P002cD', 2, 'image', 'https://cdn.example.com/media/coast-fog-2.jpg', 'Ocean view from the ridge bench', 2048, 1365, NULL::integer),
  ('P003eF', 1, 'image', 'https://cdn.example.com/media/station-shadows.jpg', 'Long diagonal shadows on concrete platform', 1800, 1200, NULL::integer),
  ('P004gH', 1, 'image', 'https://cdn.example.com/media/sourdough-crumb.jpg', 'Sliced country sourdough loaf', 1440, 1440, NULL::integer),
  ('P005iJ', 1, 'video', 'https://cdn.example.com/media/ridge-pan.mp4', 'Panoramic mountain ridge video clip', 1920, 1080, 18)
) AS v(post_code, position, media_type, url, alt_text, width, height, duration_seconds)
JOIN posts p ON p.short_code = v.post_code;

INSERT INTO hashtags (tag, created_at) VALUES
  ('postgres', '2026-03-01 09:00:00+00'),
  ('photography', '2026-03-01 09:00:00+00'),
  ('hiking', '2026-03-01 09:00:00+00'),
  ('cooking', '2026-03-01 09:00:00+00'),
  ('minimalism', '2026-03-01 09:00:00+00');

INSERT INTO post_hashtags (post_id, hashtag_id, created_at)
SELECT p.id, h.id, p.created_at
FROM (VALUES
  ('P001aB', 'postgres'),
  ('P002cD', 'hiking'),
  ('P002cD', 'photography'),
  ('P003eF', 'photography'),
  ('P003eF', 'minimalism'),
  ('P004gH', 'cooking'),
  ('P005iJ', 'hiking'),
  ('P005iJ', 'photography'),
  ('P006kL', 'postgres'),
  ('P007mN', 'minimalism')
) AS v(post_code, tag)
JOIN posts p ON p.short_code = v.post_code
JOIN hashtags h ON h.tag = v.tag;

INSERT INTO comments (post_id, author_profile_id, body, created_at)
SELECT p.id, pr.id, v.body, v.created_at
FROM (VALUES
  ('P001aB', 'leo_vargas', 'One pinned post per profile is my favorite example of this.', '2026-09-01 08:25:00+00'::timestamptz),
  ('P001aB', 'amara_osei', 'Also great for active invoices when older ones are voided.', '2026-09-01 09:10:00+00'::timestamptz),
  ('P002cD', 'jonas_berg', 'Great light on the second frame.', '2026-09-02 08:15:00+00'::timestamptz),
  ('P003eF', 'mina_choi', 'The symmetry of the roof beams works really well here.', '2026-09-02 17:00:00+00'::timestamptz),
  ('P004gH', 'devon_clark', 'What hydration percentage did you use?', '2026-09-03 11:45:00+00'::timestamptz)
) AS v(post_code, author_handle, body, created_at)
JOIN posts p ON p.short_code = v.post_code
JOIN profiles pr ON pr.handle = v.author_handle;

INSERT INTO comments (post_id, author_profile_id, parent_comment_id, body, created_at)
SELECT p.id, pr.id, parent.id, v.body, v.created_at
FROM (VALUES
  ('P001aB', 'mina_choi', '2026-09-01 08:25:00+00'::timestamptz, 'Agreed, it replaces a whole block of locking code.', '2026-09-01 08:40:00+00'::timestamptz),
  ('P004gH', 'amara_osei', '2026-09-03 11:45:00+00'::timestamptz, '76 percent with half bread flour and half whole wheat.', '2026-09-03 12:05:00+00'::timestamptz)
) AS v(post_code, author_handle, parent_created_at, body, created_at)
JOIN posts p ON p.short_code = v.post_code
JOIN profiles pr ON pr.handle = v.author_handle
JOIN comments parent ON parent.post_id = p.id AND parent.created_at = v.parent_created_at;

INSERT INTO likes (post_id, profile_id, created_at)
SELECT p.id, pr.id, v.created_at
FROM (VALUES
  ('P001aB', 'leo_vargas', '2026-09-01 08:20:00+00'::timestamptz),
  ('P001aB', 'amara_osei', '2026-09-01 09:05:00+00'::timestamptz),
  ('P001aB', 'devon_clark', '2026-09-01 10:15:00+00'::timestamptz),
  ('P002cD', 'leo_vargas', '2026-09-02 07:45:00+00'::timestamptz),
  ('P002cD', 'jonas_berg', '2026-09-02 08:10:00+00'::timestamptz),
  ('P003eF', 'mina_choi', '2026-09-02 16:50:00+00'::timestamptz),
  ('P003eF', 'amara_osei', '2026-09-02 18:00:00+00'::timestamptz),
  ('P004gH', 'leo_vargas', '2026-09-03 11:30:00+00'::timestamptz),
  ('P005iJ', 'mina_choi', '2026-09-03 16:00:00+00'::timestamptz),
  ('P005iJ', 'leo_vargas', '2026-09-03 16:20:00+00'::timestamptz)
) AS v(post_code, profile_handle, created_at)
JOIN posts p ON p.short_code = v.post_code
JOIN profiles pr ON pr.handle = v.profile_handle;

INSERT INTO bookmarks (profile_id, post_id, created_at)
SELECT pr.id, p.id, v.created_at
FROM (VALUES
  ('leo_vargas', 'P001aB', '2026-09-01 08:22:00+00'::timestamptz),
  ('leo_vargas', 'P004gH', '2026-09-03 11:32:00+00'::timestamptz),
  ('amara_osei', 'P001aB', '2026-09-01 09:08:00+00'::timestamptz),
  ('mina_choi', 'P005iJ', '2026-09-03 16:05:00+00'::timestamptz),
  ('devon_clark', 'P003eF', '2026-09-02 20:00:00+00'::timestamptz)
) AS v(profile_handle, post_code, created_at)
JOIN profiles pr ON pr.handle = v.profile_handle
JOIN posts p ON p.short_code = v.post_code;

INSERT INTO notifications (recipient_profile_id, actor_profile_id, kind, post_id, comment_id, read_at, created_at)
SELECT r.id, a.id, v.kind, p.id, c.id, v.read_at, v.created_at
FROM (VALUES
  ('mina_choi', 'leo_vargas', 'like', 'P001aB', NULL::timestamptz, '2026-09-01 08:30:00+00'::timestamptz, '2026-09-01 08:20:00+00'::timestamptz),
  ('mina_choi', 'amara_osei', 'like', 'P001aB', NULL::timestamptz, NULL::timestamptz, '2026-09-01 09:05:00+00'::timestamptz),
  ('mina_choi', 'leo_vargas', 'comment', 'P001aB', '2026-09-01 08:25:00+00'::timestamptz, '2026-09-01 08:35:00+00'::timestamptz, '2026-09-01 08:25:00+00'::timestamptz),
  ('mina_choi', 'amara_osei', 'comment', 'P001aB', '2026-09-01 09:10:00+00'::timestamptz, NULL::timestamptz, '2026-09-01 09:10:00+00'::timestamptz),
  ('mina_choi', 'devon_clark', 'follow', NULL::text, NULL::timestamptz, NULL::timestamptz, '2026-04-10 19:00:00+00'::timestamptz),
  ('farah_ali', 'devon_clark', 'follow_request', NULL::text, NULL::timestamptz, NULL::timestamptz, '2026-09-01 09:00:00+00'::timestamptz),
  ('amara_osei', 'devon_clark', 'comment', 'P004gH', '2026-09-03 11:45:00+00'::timestamptz, '2026-09-03 12:00:00+00'::timestamptz, '2026-09-03 11:45:00+00'::timestamptz)
) AS v(recipient_handle, actor_handle, kind, post_code, comment_created_at, read_at, created_at)
JOIN profiles r ON r.handle = v.recipient_handle
JOIN profiles a ON a.handle = v.actor_handle
LEFT JOIN posts p ON p.short_code = v.post_code
LEFT JOIN comments c ON c.post_id = p.id AND c.created_at = v.comment_created_at;
