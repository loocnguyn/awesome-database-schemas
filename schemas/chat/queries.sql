-- Inbox sidebar for Kenji Watanabe: active conversations with latest message and unread count.
SELECT
  c.id AS conversation_id,
  c.kind,
  COALESCE(c.title, peer.display_name) AS label,
  latest.body AS latest_message_body,
  latest.sent_at AS latest_sent_at,
  (
    SELECT COUNT(*)
    FROM messages m
    LEFT JOIN messages last_read ON last_read.id = rp.last_read_message_id
    WHERE m.conversation_id = c.id
      AND m.deleted_at IS NULL
      AND (
        rp.last_read_message_id IS NULL
        OR (m.sent_at, m.id) > (last_read.sent_at, last_read.id)
      )
  ) AS unread_count
FROM conversation_members cm
JOIN users me ON me.id = cm.user_id AND me.username = 'kenji_watanabe'
JOIN conversations c ON c.id = cm.conversation_id
LEFT JOIN users peer
  ON c.kind = 'direct'
  AND peer.id = CASE
    WHEN c.direct_user_low_id = me.id THEN c.direct_user_high_id
    ELSE c.direct_user_low_id
  END
LEFT JOIN read_positions rp
  ON rp.conversation_id = c.id
  AND rp.user_id = me.id
LEFT JOIN LATERAL (
  SELECT m.body, m.sent_at
  FROM messages m
  WHERE m.conversation_id = c.id
    AND m.deleted_at IS NULL
  ORDER BY m.sent_at DESC, m.id DESC
  LIMIT 1
) latest ON true
WHERE cm.left_at IS NULL
ORDER BY latest.sent_at DESC NULLS LAST;

-- Channel feed screen: messages in Product Launch with reply previews and attachment counts.
SELECT
  m.id AS message_id,
  sender.display_name AS sender_name,
  m.body,
  m.sent_at,
  parent_sender.display_name AS reply_to_sender,
  parent.body AS reply_to_body,
  COUNT(ma.id) AS attachment_count
FROM messages m
JOIN conversations c ON c.id = m.conversation_id
JOIN users sender ON sender.id = m.sender_user_id
LEFT JOIN messages parent ON parent.id = m.reply_to_message_id
LEFT JOIN users parent_sender ON parent_sender.id = parent.sender_user_id
LEFT JOIN message_attachments ma ON ma.message_id = m.id
WHERE c.slug = 'product-launch'
  AND m.deleted_at IS NULL
GROUP BY m.id, sender.display_name, m.body, m.sent_at, parent_sender.display_name, parent.body
ORDER BY m.sent_at ASC, m.id ASC;

-- Message reaction pills: counts per reaction code on the Product Launch welcome message.
SELECT
  mr.reaction_code,
  COUNT(*) AS reaction_count
FROM message_reactions mr
JOIN messages m ON m.id = mr.message_id
JOIN conversations c ON c.id = m.conversation_id
WHERE c.slug = 'product-launch'
  AND m.sent_at = '2026-08-01 09:00:00+00'
GROUP BY mr.reaction_code
ORDER BY reaction_count DESC, mr.reaction_code;

-- Pinned messages drawer for Product Launch.
SELECT
  m.body,
  author.display_name AS author_name,
  pinner.display_name AS pinned_by_name,
  pm.pinned_at
FROM pinned_messages pm
JOIN conversations c ON c.id = pm.conversation_id
JOIN messages m ON m.id = pm.message_id
JOIN users author ON author.id = m.sender_user_id
JOIN users pinner ON pinner.id = pm.pinned_by_user_id
WHERE c.slug = 'product-launch'
ORDER BY pm.pinned_at DESC;

-- Direct chat opener: find the existing direct conversation between Alex Rivera and Priya Sharma.
SELECT
  c.id AS conversation_id,
  c.created_at,
  COUNT(m.id) AS message_count,
  MAX(m.sent_at) AS last_message_at
FROM users u1
JOIN users u2 ON u2.username = 'priya_sharma'
JOIN conversations c
  ON c.kind = 'direct'
  AND c.direct_user_low_id = LEAST(u1.id, u2.id)
  AND c.direct_user_high_id = GREATEST(u1.id, u2.id)
LEFT JOIN messages m ON m.conversation_id = c.id AND m.deleted_at IS NULL
WHERE u1.username = 'alex_rivera'
GROUP BY c.id, c.created_at;

-- Privacy settings screen: accounts blocked by Sara Holm.
SELECT
  blocked.username,
  blocked.display_name,
  ub.reason,
  ub.created_at AS blocked_at
FROM user_blocks ub
JOIN users blocker ON blocker.id = ub.blocker_user_id
JOIN users blocked ON blocked.id = ub.blocked_user_id
WHERE blocker.username = 'sara_holm'
ORDER BY ub.created_at DESC;
