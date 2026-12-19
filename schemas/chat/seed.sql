INSERT INTO users (username, email, display_name, status, created_at) VALUES
  ('alex_rivera', 'alex.rivera@example.com', 'Alex Rivera', 'active', '2026-04-01 09:00:00+00'),
  ('priya_sharma', 'priya.sharma@example.com', 'Priya Sharma', 'active', '2026-04-02 10:00:00+00'),
  ('kenji_watanabe', 'kenji.watanabe@example.com', 'Kenji Watanabe', 'active', '2026-04-03 11:00:00+00'),
  ('sara_holm', 'sara.holm@example.com', 'Sara Holm', 'active', '2026-04-04 12:00:00+00'),
  ('tomas_novak', 'tomas.novak@example.com', 'Tomas Novak', 'active', '2026-04-05 13:00:00+00'),
  ('nadia_benali', 'nadia.benali@example.com', 'Nadia Benali', 'active', '2026-04-06 14:00:00+00');

INSERT INTO user_blocks (blocker_user_id, blocked_user_id, reason, created_at)
SELECT u1.id, u2.id, v.reason, v.created_at
FROM (VALUES
  ('sara_holm', 'tomas_novak', 'Repeated unsolicited messages', '2026-07-20 15:00:00+00'::timestamptz),
  ('nadia_benali', 'tomas_novak', 'Spam links', '2026-07-22 18:30:00+00'::timestamptz),
  ('alex_rivera', 'nadia_benali', 'Muted outside work groups', '2026-07-25 09:00:00+00'::timestamptz)
) AS v(blocker_username, blocked_username, reason, created_at)
JOIN users u1 ON u1.username = v.blocker_username
JOIN users u2 ON u2.username = v.blocked_username;

INSERT INTO conversations (kind, slug, title, created_by_user_id, created_at)
SELECT 'group', v.slug, v.title, u.id, v.created_at
FROM (VALUES
  ('product-launch', 'Product Launch', 'alex_rivera', '2026-07-28 09:00:00+00'::timestamptz),
  ('design-critique', 'Design Critique', 'priya_sharma', '2026-07-29 10:00:00+00'::timestamptz)
) AS v(slug, title, creator_username, created_at)
JOIN users u ON u.username = v.creator_username;

INSERT INTO conversations (kind, created_by_user_id, direct_user_low_id, direct_user_high_id, created_at)
SELECT 'direct', u1.id, LEAST(u1.id, u2.id), GREATEST(u1.id, u2.id), v.created_at
FROM (VALUES
  ('alex_rivera', 'priya_sharma', '2026-07-30 08:00:00+00'::timestamptz),
  ('alex_rivera', 'kenji_watanabe', '2026-07-30 09:00:00+00'::timestamptz),
  ('priya_sharma', 'sara_holm', '2026-07-31 10:00:00+00'::timestamptz)
) AS v(user_a, user_b, created_at)
JOIN users u1 ON u1.username = v.user_a
JOIN users u2 ON u2.username = v.user_b;

INSERT INTO conversation_members (conversation_id, user_id, role, joined_at, left_at)
SELECT c.id, u.id, v.role, v.joined_at, v.left_at
FROM (VALUES
  ('product-launch', 'alex_rivera', 'owner', '2026-07-28 09:00:00+00'::timestamptz, NULL::timestamptz),
  ('product-launch', 'priya_sharma', 'admin', '2026-07-28 09:01:00+00'::timestamptz, NULL::timestamptz),
  ('product-launch', 'kenji_watanabe', 'member', '2026-07-28 09:02:00+00'::timestamptz, NULL::timestamptz),
  ('product-launch', 'sara_holm', 'member', '2026-07-28 09:03:00+00'::timestamptz, NULL::timestamptz),
  ('product-launch', 'tomas_novak', 'member', '2026-07-28 09:04:00+00'::timestamptz, '2026-08-02 18:00:00+00'::timestamptz),
  ('design-critique', 'priya_sharma', 'owner', '2026-07-29 10:00:00+00'::timestamptz, NULL::timestamptz),
  ('design-critique', 'sara_holm', 'member', '2026-07-29 10:05:00+00'::timestamptz, NULL::timestamptz),
  ('design-critique', 'nadia_benali', 'member', '2026-07-29 10:10:00+00'::timestamptz, NULL::timestamptz)
) AS v(group_slug, username, role, joined_at, left_at)
JOIN conversations c ON c.slug = v.group_slug
JOIN users u ON u.username = v.username;

INSERT INTO conversation_members (conversation_id, user_id, role, joined_at)
SELECT c.id, member.id, 'member', c.created_at
FROM conversations c
JOIN users member ON member.id IN (c.direct_user_low_id, c.direct_user_high_id)
WHERE c.kind = 'direct';

INSERT INTO messages (conversation_id, sender_user_id, body, sent_at)
SELECT c.id, u.id, v.body, v.sent_at
FROM (VALUES
  ('product-launch', 'alex_rivera', 'Welcome to the Product Launch channel. Release checklist is ready.', '2026-08-01 09:00:00+00'::timestamptz),
  ('product-launch', 'sara_holm', 'Updated the landing page screenshots for review.', '2026-08-01 09:30:00+00'::timestamptz),
  ('product-launch', 'alex_rivera', 'Reminder: staging freeze starts at 16:00 UTC today.', '2026-08-02 10:00:00+00'::timestamptz),
  ('design-critique', 'priya_sharma', 'Sharing the mobile onboarding wireframes here.', '2026-08-01 14:00:00+00'::timestamptz),
  ('design-critique', 'sara_holm', 'Agreed. Let us ship that spacing update.', '2026-08-01 14:20:00+00'::timestamptz)
) AS v(group_slug, sender_username, body, sent_at)
JOIN conversations c ON c.slug = v.group_slug
JOIN users u ON u.username = v.sender_username;

INSERT INTO messages (conversation_id, sender_user_id, reply_to_message_id, body, sent_at)
SELECT c.id, sender.id, parent.id, v.body, v.sent_at
FROM (VALUES
  ('product-launch', 'priya_sharma', '2026-08-01 09:00:00+00'::timestamptz, 'Thanks Alex. I uploaded the draft timeline PDF.', '2026-08-01 09:05:00+00'::timestamptz),
  ('design-critique', 'nadia_benali', '2026-08-01 14:00:00+00'::timestamptz, 'The contrast on step two is much easier to read now.', '2026-08-01 14:15:00+00'::timestamptz)
) AS v(group_slug, sender_username, parent_sent_at, body, sent_at)
JOIN conversations c ON c.slug = v.group_slug
JOIN users sender ON sender.username = v.sender_username
JOIN messages parent ON parent.conversation_id = c.id AND parent.sent_at = v.parent_sent_at;

INSERT INTO messages (conversation_id, sender_user_id, reply_to_message_id, body, sent_at)
SELECT c.id, sender.id, parent.id, 'Looks good. QA signoff finishes on Wednesday.', '2026-08-01 09:12:00+00'::timestamptz
FROM conversations c
JOIN users sender ON sender.username = 'kenji_watanabe'
JOIN messages parent ON parent.conversation_id = c.id AND parent.sent_at = '2026-08-01 09:05:00+00'::timestamptz
WHERE c.slug = 'product-launch';

INSERT INTO messages (conversation_id, sender_user_id, body, sent_at)
SELECT c.id, sender.id, v.body, v.sent_at
FROM (VALUES
  ('alex_rivera', 'priya_sharma', 'alex_rivera', 'Do you have five minutes before standup?', '2026-08-01 11:00:00+00'::timestamptz),
  ('alex_rivera', 'kenji_watanabe', 'kenji_watanabe', 'Database migration dry run passed in 14 seconds.', '2026-08-02 08:30:00+00'::timestamptz),
  ('priya_sharma', 'sara_holm', 'sara_holm', 'Sent the icon exports to the shared folder.', '2026-08-02 11:15:00+00'::timestamptz)
) AS v(peer_a, peer_b, sender_username, body, sent_at)
JOIN users ua ON ua.username = v.peer_a
JOIN users ub ON ub.username = v.peer_b
JOIN conversations c
  ON c.kind = 'direct'
  AND c.direct_user_low_id = LEAST(ua.id, ub.id)
  AND c.direct_user_high_id = GREATEST(ua.id, ub.id)
JOIN users sender ON sender.username = v.sender_username;

INSERT INTO messages (conversation_id, sender_user_id, reply_to_message_id, body, sent_at)
SELECT c.id, sender.id, parent.id, 'Yes, calling you now.', '2026-08-01 11:02:00+00'::timestamptz
FROM users ua
JOIN users ub ON ub.username = 'priya_sharma'
JOIN conversations c
  ON c.kind = 'direct'
  AND c.direct_user_low_id = LEAST(ua.id, ub.id)
  AND c.direct_user_high_id = GREATEST(ua.id, ub.id)
JOIN users sender ON sender.username = 'priya_sharma'
JOIN messages parent ON parent.conversation_id = c.id AND parent.sent_at = '2026-08-01 11:00:00+00'::timestamptz
WHERE ua.username = 'alex_rivera';

INSERT INTO message_attachments (message_id, file_name, mime_type, size_bytes, storage_url, created_at)
SELECT m.id, v.file_name, v.mime_type, v.size_bytes, v.storage_url, m.sent_at
FROM (VALUES
  ('2026-08-01 09:05:00+00'::timestamptz, 'launch-timeline.pdf', 'application/pdf', 428190, 'https://files.example.com/chat/launch-timeline.pdf'),
  ('2026-08-01 09:30:00+00'::timestamptz, 'landing-hero.png', 'image/png', 812400, 'https://files.example.com/chat/landing-hero.png'),
  ('2026-08-01 14:00:00+00'::timestamptz, 'onboarding-v2.png', 'image/png', 654320, 'https://files.example.com/chat/onboarding-v2.png'),
  ('2026-08-02 11:15:00+00'::timestamptz, 'icons-svg.zip', 'application/zip', 194560, 'https://files.example.com/chat/icons-svg.zip')
) AS v(msg_sent_at, file_name, mime_type, size_bytes, storage_url)
JOIN messages m ON m.sent_at = v.msg_sent_at;

INSERT INTO message_reactions (message_id, user_id, reaction_code, created_at)
SELECT m.id, u.id, v.reaction_code, v.created_at
FROM (VALUES
  ('2026-08-01 09:00:00+00'::timestamptz, 'priya_sharma', 'thumbs_up', '2026-08-01 09:01:00+00'::timestamptz),
  ('2026-08-01 09:00:00+00'::timestamptz, 'kenji_watanabe', 'thumbs_up', '2026-08-01 09:02:00+00'::timestamptz),
  ('2026-08-01 09:00:00+00'::timestamptz, 'sara_holm', 'rocket', '2026-08-01 09:03:00+00'::timestamptz),
  ('2026-08-01 09:30:00+00'::timestamptz, 'alex_rivera', 'eyes', '2026-08-01 09:35:00+00'::timestamptz),
  ('2026-08-01 14:00:00+00'::timestamptz, 'sara_holm', 'heart', '2026-08-01 14:05:00+00'::timestamptz),
  ('2026-08-01 14:15:00+00'::timestamptz, 'priya_sharma', 'thumbs_up', '2026-08-01 14:16:00+00'::timestamptz),
  ('2026-08-02 08:30:00+00'::timestamptz, 'alex_rivera', 'rocket', '2026-08-02 08:31:00+00'::timestamptz),
  ('2026-08-02 10:00:00+00'::timestamptz, 'priya_sharma', 'thumbs_up', '2026-08-02 10:02:00+00'::timestamptz)
) AS v(msg_sent_at, username, reaction_code, created_at)
JOIN messages m ON m.sent_at = v.msg_sent_at
JOIN users u ON u.username = v.username;

INSERT INTO read_positions (conversation_id, user_id, last_read_message_id, read_at)
SELECT m.conversation_id, u.id, m.id, v.read_at
FROM (VALUES
  ('alex_rivera', '2026-08-02 10:00:00+00'::timestamptz, '2026-08-02 10:00:05+00'::timestamptz),
  ('priya_sharma', '2026-08-02 10:00:00+00'::timestamptz, '2026-08-02 10:02:00+00'::timestamptz),
  ('kenji_watanabe', '2026-08-01 09:12:00+00'::timestamptz, '2026-08-01 09:12:05+00'::timestamptz),
  ('sara_holm', '2026-08-01 09:30:00+00'::timestamptz, '2026-08-01 09:31:00+00'::timestamptz),
  ('priya_sharma', '2026-08-01 14:20:00+00'::timestamptz, '2026-08-01 14:25:00+00'::timestamptz),
  ('sara_holm', '2026-08-01 14:20:00+00'::timestamptz, '2026-08-01 14:20:10+00'::timestamptz),
  ('nadia_benali', '2026-08-01 14:15:00+00'::timestamptz, '2026-08-01 14:16:00+00'::timestamptz),
  ('alex_rivera', '2026-08-01 11:02:00+00'::timestamptz, '2026-08-01 11:03:00+00'::timestamptz),
  ('kenji_watanabe', '2026-08-02 08:30:00+00'::timestamptz, '2026-08-02 08:30:05+00'::timestamptz),
  ('priya_sharma', '2026-08-02 11:15:00+00'::timestamptz, '2026-08-02 11:20:00+00'::timestamptz)
) AS v(username, msg_sent_at, read_at)
JOIN messages m ON m.sent_at = v.msg_sent_at
JOIN users u ON u.username = v.username;

INSERT INTO pinned_messages (conversation_id, message_id, pinned_by_user_id, pinned_at)
SELECT m.conversation_id, m.id, u.id, v.pinned_at
FROM (VALUES
  ('2026-08-01 09:00:00+00'::timestamptz, 'alex_rivera', '2026-08-01 09:02:00+00'::timestamptz),
  ('2026-08-02 10:00:00+00'::timestamptz, 'priya_sharma', '2026-08-02 10:03:00+00'::timestamptz),
  ('2026-08-01 14:00:00+00'::timestamptz, 'priya_sharma', '2026-08-01 14:02:00+00'::timestamptz)
) AS v(msg_sent_at, pinned_by_username, pinned_at)
JOIN messages m ON m.sent_at = v.msg_sent_at
JOIN users u ON u.username = v.pinned_by_username;
