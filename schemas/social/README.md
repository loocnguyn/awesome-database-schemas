# Social

Fits microblogging, photo sharing, and community feed apps with profiles, follow graphs, media posts, threaded comments, likes, bookmarks, hashtags, and notifications.

## Diagram

```mermaid
erDiagram
    profiles ||--o{ follows : "follows"
    profiles ||--o{ follows : "followed_by"
    profiles ||--o{ posts : "authors"
    posts ||--o{ media_items : "attaches"
    posts ||--o{ post_hashtags : "tagged_with"
    hashtags ||--o{ post_hashtags : "labels"
    posts ||--o{ comments : "receives"
    profiles ||--o{ comments : "writes"
    comments |o--o{ comments : "replies_to"
    posts ||--o{ likes : "liked_by"
    profiles ||--o{ likes : "gives"
    profiles ||--o{ bookmarks : "saves"
    posts ||--o{ bookmarks : "saved_in"
    profiles ||--o{ notifications : "receives"
    profiles ||--o{ notifications : "triggers"
    posts |o--o{ notifications : "about"
    comments |o--o{ notifications : "references"

    profiles {
        bigint id PK
        text handle UK
        text email UK
        text display_name
        boolean is_private
    }

    follows {
        bigint id PK
        bigint follower_profile_id FK
        bigint followed_profile_id FK
        text status
        timestamptz accepted_at
    }

    posts {
        bigint id PK
        text short_code UK
        bigint author_profile_id FK
        text visibility
        boolean is_pinned
        timestamptz created_at
    }

    media_items {
        bigint id PK
        bigint post_id FK
        smallint position
        text media_type
        text url
    }

    hashtags {
        bigint id PK
        text tag UK
        timestamptz created_at
    }

    post_hashtags {
        bigint id PK
        bigint post_id FK
        bigint hashtag_id FK
        timestamptz created_at
    }

    comments {
        bigint id PK
        bigint post_id FK
        bigint author_profile_id FK
        bigint parent_comment_id FK
        text body
    }

    likes {
        bigint id PK
        bigint post_id FK
        bigint profile_id FK
        timestamptz created_at
    }

    bookmarks {
        bigint id PK
        bigint profile_id FK
        bigint post_id FK
        timestamptz created_at
    }

    notifications {
        bigint id PK
        bigint recipient_profile_id FK
        bigint actor_profile_id FK
        text kind
        bigint post_id FK
        bigint comment_id FK
    }
```

## Rules the database keeps

- Each profile can pin at most one post at a time, enforced by a partial unique index on `posts (author_profile_id) WHERE is_pinned`.
- Archived posts cannot be pinned, and post bodies and comment bodies cannot be blank.
- A profile cannot follow itself, and `accepted` follows must record `accepted_at` while `pending` follow requests leave it null.
- Video media items must include a positive `duration_seconds`, while image media items must leave `duration_seconds` null.
- Media item positions on a post are unique and limited to 1 through 10.
- A comment reply can only reference a parent comment on the same post, enforced by a composite foreign key to `comments (post_id, id)`.
- A profile can like or bookmark a post at most once.
- Notifications cannot be sent by a profile to itself, follow notifications must leave `post_id` and `comment_id` null, and comment notifications must point to a comment belonging to the referenced `post_id`.
- Duplicate unread like notifications for the same recipient, actor, and post are blocked by a partial unique index.

## Design decisions

- **Single `follows` table with `status` for public and private accounts**: Storing `pending` and `accepted` rows in one table keeps follow counts and access checks simple without moving rows between tables on approval. Split into `follow_requests` and `follows` only if pending requests carry extra fields like expiration dates or messages.
- **Separate `media_items` table ordered by `position`**: Modeling attachments as child rows enforces per-item dimensions, media types, and video duration rules instead of hiding them in a JSON array. Store media in a JSONB column only if attachments are completely unstructured and never queried individually.
- **Normalized `hashtags` and `post_hashtags` tables**: Storing lowercase tags once and linking them through `post_hashtags` makes tag feeds and trending counts fast with standard B-tree indexes. Use a `text[]` column with a GIN index instead only if you never attach metadata or moderation flags to individual tags.
- **Typed nullable columns on `notifications` with `CHECK` constraints**: Keeping explicit foreign keys `post_id` and `comment_id` lets PostgreSQL enforce referential integrity and cascade deletes when a post or comment is removed. Choose a polymorphic `(target_type, target_id)` pattern only if you have dozens of unrelated target tables and accept losing foreign keys.
- **Compute engagement counts at query time instead of storing counter columns**: Avoiding `like_count` and `comment_count` columns on `posts` removes counter drift and hot-row write locks in early versions. Add cached counters once feed queries show real contention.

## When it grows

- **Add cached counters on `posts`**: When feed queries run `COUNT(*)` over millions of likes and comments on popular posts and CPU spikes, add `like_count` and `comment_count` columns updated in batches or via a background worker.
- **Introduce fan-out timelines**: When following feeds joining `follows` and `posts` become slow for accounts following thousands of profiles, materialize per-user home timeline rows in a feed table or cache on post creation.
- **Partition `notifications` and `likes` by time or recipient**: When `notifications` grows past tens of millions of rows and vacuum lags behind, partition by `created_at` month and drop read notifications older than your retention window.
