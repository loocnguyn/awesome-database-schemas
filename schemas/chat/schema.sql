CREATE TABLE users (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  username text NOT NULL UNIQUE CHECK (username ~ '^[a-z0-9_]{3,30}$'),
  email text NOT NULL UNIQUE CHECK (position('@' in email) > 1),
  display_name text NOT NULL,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'suspended', 'deactivated')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE user_blocks (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  blocker_user_id bigint NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  blocked_user_id bigint NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (blocker_user_id <> blocked_user_id),
  UNIQUE (blocker_user_id, blocked_user_id)
);

CREATE INDEX user_blocks_blocked_user_id_idx ON user_blocks (blocked_user_id);

CREATE TABLE conversations (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  kind text NOT NULL CHECK (kind IN ('direct', 'group')),
  slug text UNIQUE CHECK (slug ~ '^[a-z0-9-]+$'),
  title text,
  created_by_user_id bigint NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  -- Canonical ordered pair enforces at most one direct chat between any two users.
  direct_user_low_id bigint REFERENCES users(id) ON DELETE RESTRICT,
  direct_user_high_id bigint REFERENCES users(id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (
    (kind = 'group' AND slug IS NOT NULL AND title IS NOT NULL AND direct_user_low_id IS NULL AND direct_user_high_id IS NULL)
    OR (kind = 'direct' AND slug IS NULL AND title IS NULL AND direct_user_low_id IS NOT NULL AND direct_user_high_id IS NOT NULL AND direct_user_low_id < direct_user_high_id)
  )
);

CREATE UNIQUE INDEX conversations_direct_pair_idx
  ON conversations (direct_user_low_id, direct_user_high_id)
  WHERE kind = 'direct';
CREATE INDEX conversations_created_by_user_id_idx ON conversations (created_by_user_id);
CREATE INDEX conversations_direct_user_low_id_idx ON conversations (direct_user_low_id);
CREATE INDEX conversations_direct_user_high_id_idx ON conversations (direct_user_high_id);

CREATE TABLE conversation_members (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  conversation_id bigint NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  user_id bigint NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role text NOT NULL DEFAULT 'member' CHECK (role IN ('owner', 'admin', 'member')),
  joined_at timestamptz NOT NULL DEFAULT now(),
  left_at timestamptz,
  muted_until timestamptz,
  CHECK (left_at IS NULL OR left_at >= joined_at),
  UNIQUE (conversation_id, user_id)
);

CREATE INDEX conversation_members_user_id_idx ON conversation_members (user_id);

CREATE TABLE messages (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  conversation_id bigint NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  sender_user_id bigint NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  reply_to_message_id bigint,
  body text NOT NULL CHECK (char_length(btrim(body)) > 0),
  sent_at timestamptz NOT NULL DEFAULT now(),
  edited_at timestamptz,
  deleted_at timestamptz,
  CHECK (reply_to_message_id IS NULL OR reply_to_message_id <> id),
  CHECK (edited_at IS NULL OR edited_at >= sent_at),
  CHECK (deleted_at IS NULL OR deleted_at >= sent_at),
  -- Supports composite foreign keys so replies, read positions, and pins stay in the same conversation.
  UNIQUE (conversation_id, id),
  FOREIGN KEY (conversation_id, sender_user_id) REFERENCES conversation_members (conversation_id, user_id) ON DELETE RESTRICT,
  FOREIGN KEY (conversation_id, reply_to_message_id) REFERENCES messages (conversation_id, id) ON DELETE RESTRICT
);

CREATE INDEX messages_conversation_sent_idx ON messages (conversation_id, sent_at DESC, id DESC);
CREATE INDEX messages_sender_user_id_idx ON messages (sender_user_id);
CREATE INDEX messages_reply_to_message_id_idx ON messages (reply_to_message_id);

CREATE TABLE message_attachments (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  message_id bigint NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
  file_name text NOT NULL,
  mime_type text NOT NULL,
  size_bytes bigint NOT NULL CHECK (size_bytes > 0 AND size_bytes <= 104857600),
  storage_url text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX message_attachments_message_id_idx ON message_attachments (message_id);

CREATE TABLE message_reactions (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  message_id bigint NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
  user_id bigint NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  reaction_code text NOT NULL CHECK (reaction_code ~ '^[a-z0-9_+-]{1,32}$'),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (message_id, user_id, reaction_code)
);

CREATE INDEX message_reactions_user_id_idx ON message_reactions (user_id);

CREATE TABLE read_positions (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  conversation_id bigint NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  user_id bigint NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  last_read_message_id bigint NOT NULL,
  read_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (conversation_id, user_id),
  FOREIGN KEY (conversation_id, user_id) REFERENCES conversation_members (conversation_id, user_id) ON DELETE CASCADE,
  FOREIGN KEY (conversation_id, last_read_message_id) REFERENCES messages (conversation_id, id) ON DELETE CASCADE
);

CREATE INDEX read_positions_user_id_idx ON read_positions (user_id);
CREATE INDEX read_positions_last_read_message_id_idx ON read_positions (last_read_message_id);

CREATE TABLE pinned_messages (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  conversation_id bigint NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  message_id bigint NOT NULL,
  pinned_by_user_id bigint NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  pinned_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (conversation_id, message_id),
  FOREIGN KEY (conversation_id, message_id) REFERENCES messages (conversation_id, id) ON DELETE CASCADE,
  FOREIGN KEY (conversation_id, pinned_by_user_id) REFERENCES conversation_members (conversation_id, user_id) ON DELETE RESTRICT
);

CREATE INDEX pinned_messages_message_id_idx ON pinned_messages (message_id);
CREATE INDEX pinned_messages_pinned_by_user_id_idx ON pinned_messages (pinned_by_user_id);
