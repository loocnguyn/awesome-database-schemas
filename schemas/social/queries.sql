-- Home following feed for Leo Vargas: non-archived posts from accepted follows with engagement counts.
SELECT
  p.short_code,
  author.handle AS author_handle,
  author.display_name AS author_name,
  p.body,
  p.visibility,
  p.created_at,
  (SELECT COUNT(*) FROM likes l WHERE l.post_id = p.id) AS like_count,
  (SELECT COUNT(*) FROM comments c WHERE c.post_id = p.id) AS comment_count,
  (SELECT COUNT(*) FROM media_items mi WHERE mi.post_id = p.id) AS media_count
FROM follows f
JOIN profiles viewer ON viewer.id = f.follower_profile_id AND viewer.handle = 'leo_vargas'
JOIN posts p ON p.author_profile_id = f.followed_profile_id
JOIN profiles author ON author.id = p.author_profile_id
WHERE f.status = 'accepted'
  AND p.visibility IN ('public', 'followers')
ORDER BY p.created_at DESC, p.id DESC;

-- Post detail thread for P001aB: comments in chronological order with parent reply info.
SELECT
  c.id AS comment_id,
  author.handle AS author_handle,
  c.body,
  c.created_at,
  parent_author.handle AS reply_to_handle
FROM comments c
JOIN posts p ON p.id = c.post_id
JOIN profiles author ON author.id = c.author_profile_id
LEFT JOIN comments parent ON parent.id = c.parent_comment_id
LEFT JOIN profiles parent_author ON parent_author.id = parent.author_profile_id
WHERE p.short_code = 'P001aB'
ORDER BY c.created_at ASC, c.id ASC;

-- Hashtag explore page for #photography: public posts with author and like counts.
SELECT
  p.short_code,
  author.handle AS author_handle,
  p.body,
  p.created_at,
  COUNT(l.id) AS like_count
FROM hashtags h
JOIN post_hashtags ph ON ph.hashtag_id = h.id
JOIN posts p ON p.id = ph.post_id
JOIN profiles author ON author.id = p.author_profile_id
LEFT JOIN likes l ON l.post_id = p.id
WHERE h.tag = 'photography'
  AND p.visibility = 'public'
GROUP BY p.id, p.short_code, author.handle, p.body, p.created_at
ORDER BY p.created_at DESC;

-- Discover sidebar: hashtags ranked by number of public posts.
SELECT
  h.tag,
  COUNT(p.id) AS public_post_count
FROM hashtags h
JOIN post_hashtags ph ON ph.hashtag_id = h.id
JOIN posts p ON p.id = ph.post_id
WHERE p.visibility = 'public'
GROUP BY h.tag
ORDER BY public_post_count DESC, h.tag ASC;

-- Unread notifications drawer for Mina Choi.
SELECT
  n.kind,
  actor.handle AS actor_handle,
  actor.display_name AS actor_name,
  p.short_code AS post_code,
  n.created_at
FROM notifications n
JOIN profiles recipient ON recipient.id = n.recipient_profile_id
JOIN profiles actor ON actor.id = n.actor_profile_id
LEFT JOIN posts p ON p.id = n.post_id
WHERE recipient.handle = 'mina_choi'
  AND n.read_at IS NULL
ORDER BY n.created_at DESC;

-- Saved bookmarks screen for Leo Vargas with author and first media attachment.
SELECT
  p.short_code,
  author.handle AS author_handle,
  p.body,
  first_media.url AS thumbnail_url,
  b.created_at AS bookmarked_at
FROM bookmarks b
JOIN profiles viewer ON viewer.id = b.profile_id
JOIN posts p ON p.id = b.post_id
JOIN profiles author ON author.id = p.author_profile_id
LEFT JOIN media_items first_media ON first_media.post_id = p.id AND first_media.position = 1
WHERE viewer.handle = 'leo_vargas'
ORDER BY b.created_at DESC;
