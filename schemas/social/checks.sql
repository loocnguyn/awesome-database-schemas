-- A profile cannot have more than one pinned post at a time.
DO $$
BEGIN
  INSERT INTO posts (short_code, author_profile_id, body, visibility, is_pinned)
  SELECT 'P900aA', pr.id, 'Second pinned post attempt', 'public', true
  FROM profiles pr
  WHERE pr.handle = 'mina_choi';
  RAISE EXCEPTION 'accepted bad data: second pinned post';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

-- A profile cannot follow itself.
DO $$
BEGIN
  INSERT INTO follows (follower_profile_id, followed_profile_id, status, accepted_at)
  SELECT pr.id, pr.id, 'accepted', '2026-09-05 10:00:00+00'
  FROM profiles pr
  WHERE pr.handle = 'mina_choi';
  RAISE EXCEPTION 'accepted bad data: self follow';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- A video media item must specify a positive duration_seconds.
DO $$
BEGIN
  INSERT INTO media_items (post_id, position, media_type, url, width, height, duration_seconds)
  SELECT p.id, 2, 'video', 'https://cdn.example.com/media/missing-duration.mp4', 1920, 1080, NULL
  FROM posts p
  WHERE p.short_code = 'P001aB';
  RAISE EXCEPTION 'accepted bad data: video without duration';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- A reply comment cannot point to a parent comment on a different post.
DO $$
BEGIN
  INSERT INTO comments (post_id, author_profile_id, parent_comment_id, body)
  SELECT
    target_post.id,
    author.id,
    other_comment.id,
    'Cross-post comment reply attempt'
  FROM posts target_post
  JOIN profiles author ON author.handle = 'leo_vargas'
  JOIN posts other_post ON other_post.short_code = 'P001aB'
  JOIN comments other_comment
    ON other_comment.post_id = other_post.id
    AND other_comment.created_at = '2026-09-01 08:25:00+00'
  WHERE target_post.short_code = 'P002cD';
  RAISE EXCEPTION 'accepted bad data: cross-post comment reply';
EXCEPTION
  WHEN foreign_key_violation THEN NULL;
END $$;

-- A profile cannot like the same post twice.
DO $$
BEGIN
  INSERT INTO likes (post_id, profile_id)
  SELECT p.id, pr.id
  FROM posts p
  JOIN profiles pr ON pr.handle = 'leo_vargas'
  WHERE p.short_code = 'P001aB';
  RAISE EXCEPTION 'accepted bad data: duplicate like';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

-- A comment notification cannot reference a comment belonging to a different post.
DO $$
BEGIN
  INSERT INTO notifications (recipient_profile_id, actor_profile_id, kind, post_id, comment_id)
  SELECT
    recipient.id,
    actor.id,
    'comment',
    target_post.id,
    other_comment.id
  FROM profiles recipient
  JOIN profiles actor ON actor.handle = 'leo_vargas'
  JOIN posts target_post ON target_post.short_code = 'P002cD'
  JOIN posts other_post ON other_post.short_code = 'P001aB'
  JOIN comments other_comment
    ON other_comment.post_id = other_post.id
    AND other_comment.created_at = '2026-09-01 08:25:00+00'
  WHERE recipient.handle = 'mina_choi';
  RAISE EXCEPTION 'accepted bad data: mismatched notification comment and post';
EXCEPTION
  WHEN foreign_key_violation THEN NULL;
END $$;
