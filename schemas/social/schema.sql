CREATE TABLE profiles (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  handle text NOT NULL UNIQUE CHECK (handle ~ '^[a-z0-9_]{3,30}$'),
  email text NOT NULL UNIQUE CHECK (position('@' in email) > 1),
  display_name text NOT NULL,
  bio text,
  avatar_url text,
  is_private boolean NOT NULL DEFAULT false,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'suspended', 'deactivated')),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE follows (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  follower_profile_id bigint NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  followed_profile_id bigint NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'accepted' CHECK (status IN ('pending', 'accepted')),
  created_at timestamptz NOT NULL DEFAULT now(),
  accepted_at timestamptz,
  CHECK (follower_profile_id <> followed_profile_id),
  CHECK ((status = 'accepted') = (accepted_at IS NOT NULL)),
  UNIQUE (follower_profile_id, followed_profile_id)
);

CREATE INDEX follows_followed_status_idx ON follows (followed_profile_id, status);

CREATE TABLE posts (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  short_code text NOT NULL UNIQUE CHECK (short_code ~ '^[a-zA-Z0-9_-]{6,16}$'),
  author_profile_id bigint NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  body text NOT NULL CHECK (char_length(btrim(body)) > 0),
  visibility text NOT NULL DEFAULT 'public' CHECK (visibility IN ('public', 'followers', 'archived')),
  is_pinned boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  edited_at timestamptz,
  CHECK (edited_at IS NULL OR edited_at >= created_at),
  CHECK (NOT is_pinned OR visibility <> 'archived')
);

-- Each profile can pin at most one post to the top of their profile page.
CREATE UNIQUE INDEX posts_one_pinned_per_author_idx ON posts (author_profile_id) WHERE is_pinned;
CREATE INDEX posts_author_created_idx ON posts (author_profile_id, created_at DESC, id DESC);

CREATE TABLE media_items (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  post_id bigint NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  position smallint NOT NULL CHECK (position >= 1 AND position <= 10),
  media_type text NOT NULL CHECK (media_type IN ('image', 'video')),
  url text NOT NULL,
  alt_text text,
  width integer NOT NULL CHECK (width > 0),
  height integer NOT NULL CHECK (height > 0),
  duration_seconds integer,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (
    (media_type = 'video' AND duration_seconds IS NOT NULL AND duration_seconds > 0)
    OR (media_type = 'image' AND duration_seconds IS NULL)
  ),
  UNIQUE (post_id, position)
);

CREATE TABLE hashtags (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  tag text NOT NULL UNIQUE CHECK (tag ~ '^[a-z0-9_]{1,50}$'),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE post_hashtags (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  post_id bigint NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  hashtag_id bigint NOT NULL REFERENCES hashtags(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (post_id, hashtag_id)
);

CREATE INDEX post_hashtags_hashtag_created_idx ON post_hashtags (hashtag_id, created_at DESC);

CREATE TABLE comments (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  post_id bigint NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  author_profile_id bigint NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  parent_comment_id bigint,
  body text NOT NULL CHECK (char_length(btrim(body)) > 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (parent_comment_id IS NULL OR parent_comment_id <> id),
  -- Supports composite foreign keys so comment replies and notifications always match the post.
  UNIQUE (post_id, id),
  FOREIGN KEY (post_id, parent_comment_id) REFERENCES comments (post_id, id) ON DELETE CASCADE
);

CREATE INDEX comments_post_created_idx ON comments (post_id, created_at ASC, id ASC);
CREATE INDEX comments_author_profile_id_idx ON comments (author_profile_id);
CREATE INDEX comments_parent_comment_id_idx ON comments (parent_comment_id);

CREATE TABLE likes (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  post_id bigint NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  profile_id bigint NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (post_id, profile_id)
);

CREATE INDEX likes_profile_id_idx ON likes (profile_id);

CREATE TABLE bookmarks (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  profile_id bigint NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  post_id bigint NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (profile_id, post_id)
);

CREATE INDEX bookmarks_post_id_idx ON bookmarks (post_id);

CREATE TABLE notifications (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  recipient_profile_id bigint NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  actor_profile_id bigint NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('like', 'comment', 'follow', 'follow_request', 'mention')),
  post_id bigint REFERENCES posts(id) ON DELETE CASCADE,
  comment_id bigint,
  read_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (recipient_profile_id <> actor_profile_id),
  CHECK (read_at IS NULL OR read_at >= created_at),
  CHECK (
    (kind IN ('like', 'comment', 'mention') AND post_id IS NOT NULL)
    OR (kind IN ('follow', 'follow_request') AND post_id IS NULL AND comment_id IS NULL)
  ),
  CHECK ((kind = 'comment') = (comment_id IS NOT NULL)),
  FOREIGN KEY (post_id, comment_id) REFERENCES comments (post_id, id) ON DELETE CASCADE
);

-- Avoid duplicate unread like alerts when someone unlikes and likes the same post again.
CREATE UNIQUE INDEX notifications_one_unread_like_idx
  ON notifications (recipient_profile_id, actor_profile_id, post_id)
  WHERE kind = 'like' AND read_at IS NULL;
CREATE INDEX notifications_recipient_created_idx ON notifications (recipient_profile_id, created_at DESC);
CREATE INDEX notifications_actor_profile_id_idx ON notifications (actor_profile_id);
CREATE INDEX notifications_post_id_idx ON notifications (post_id);
CREATE INDEX notifications_comment_id_idx ON notifications (comment_id);
