-- Two users cannot have more than one direct conversation between them.
DO $$
BEGIN
  INSERT INTO conversations (kind, created_by_user_id, direct_user_low_id, direct_user_high_id)
  SELECT
    'direct',
    u1.id,
    LEAST(u1.id, u2.id),
    GREATEST(u1.id, u2.id)
  FROM users u1
  JOIN users u2 ON u2.username = 'priya_sharma'
  WHERE u1.username = 'alex_rivera';
  RAISE EXCEPTION 'accepted bad data: duplicate direct conversation';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;

-- A direct conversation must store two distinct users with direct_user_low_id < direct_user_high_id.
DO $$
BEGIN
  INSERT INTO conversations (kind, created_by_user_id, direct_user_low_id, direct_user_high_id)
  SELECT
    'direct',
    u1.id,
    GREATEST(u1.id, u2.id),
    LEAST(u1.id, u2.id)
  FROM users u1
  JOIN users u2 ON u2.username = 'tomas_novak'
  WHERE u1.username = 'alex_rivera';
  RAISE EXCEPTION 'accepted bad data: reversed direct user pair';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- A user cannot block themselves.
DO $$
BEGIN
  INSERT INTO user_blocks (blocker_user_id, blocked_user_id, reason)
  SELECT u.id, u.id, 'Self block test'
  FROM users u
  WHERE u.username = 'alex_rivera';
  RAISE EXCEPTION 'accepted bad data: self block';
EXCEPTION
  WHEN check_violation THEN NULL;
END $$;

-- A user who is not a member of a conversation cannot send a message in it.
DO $$
BEGIN
  INSERT INTO messages (conversation_id, sender_user_id, body)
  SELECT c.id, u.id, 'Posting without membership'
  FROM conversations c
  JOIN users u ON u.username = 'tomas_novak'
  WHERE c.slug = 'design-critique';
  RAISE EXCEPTION 'accepted bad data: non-member sent message';
EXCEPTION
  WHEN foreign_key_violation THEN NULL;
END $$;

-- A reply must reference a message in the same conversation.
DO $$
BEGIN
  INSERT INTO messages (conversation_id, sender_user_id, reply_to_message_id, body)
  SELECT
    c_target.id,
    sender.id,
    other_msg.id,
    'Cross-channel reply attempt'
  FROM conversations c_target
  JOIN users sender ON sender.username = 'priya_sharma'
  JOIN conversations c_other ON c_other.slug = 'product-launch'
  JOIN messages other_msg
    ON other_msg.conversation_id = c_other.id
    AND other_msg.sent_at = '2026-08-01 09:00:00+00'
  WHERE c_target.slug = 'design-critique';
  RAISE EXCEPTION 'accepted bad data: cross-conversation reply';
EXCEPTION
  WHEN foreign_key_violation THEN NULL;
END $$;

-- A user cannot add the same reaction code twice to the same message.
DO $$
BEGIN
  INSERT INTO message_reactions (message_id, user_id, reaction_code)
  SELECT m.id, u.id, 'thumbs_up'
  FROM messages m
  JOIN users u ON u.username = 'priya_sharma'
  WHERE m.sent_at = '2026-08-01 09:00:00+00';
  RAISE EXCEPTION 'accepted bad data: duplicate message reaction';
EXCEPTION
  WHEN unique_violation THEN NULL;
END $$;
