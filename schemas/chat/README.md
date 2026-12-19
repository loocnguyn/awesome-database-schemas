# Chat

Fits team messaging tools, support chats, and consumer messaging apps with direct messages, group channels, threads, reactions, read receipts, and user blocks.

## Diagram

```mermaid
erDiagram
    users ||--o{ user_blocks : "blocks"
    users ||--o{ user_blocks : "blocked_by"
    users ||--o{ conversations : "creates"
    conversations ||--o{ conversation_members : "has"
    users ||--o{ conversation_members : "joins"
    conversations ||--o{ messages : "contains"
    users ||--o{ messages : "sends"
    messages |o--o{ messages : "replies_to"
    messages ||--o{ message_attachments : "includes"
    messages ||--o{ message_reactions : "receives"
    users ||--o{ message_reactions : "adds"
    conversation_members ||--o| read_positions : "tracks"
    messages ||--o{ read_positions : "read_up_to"
    conversations ||--o{ pinned_messages : "pins"
    messages ||--o{ pinned_messages : "pinned_as"

    users {
        bigint id PK
        text username UK
        text email UK
        text display_name
        text status
    }

    user_blocks {
        bigint id PK
        bigint blocker_user_id FK
        bigint blocked_user_id FK
        timestamptz created_at
    }

    conversations {
        bigint id PK
        text kind
        text slug UK
        text title
        bigint direct_user_low_id FK
        bigint direct_user_high_id FK
    }

    conversation_members {
        bigint id PK
        bigint conversation_id FK
        bigint user_id FK
        text role
        timestamptz left_at
    }

    messages {
        bigint id PK
        bigint conversation_id FK
        bigint sender_user_id FK
        bigint reply_to_message_id FK
        text body
        timestamptz sent_at
    }

    message_attachments {
        bigint id PK
        bigint message_id FK
        text file_name
        text mime_type
        bigint size_bytes
    }

    message_reactions {
        bigint id PK
        bigint message_id FK
        bigint user_id FK
        text reaction_code
    }

    read_positions {
        bigint id PK
        bigint conversation_id FK
        bigint user_id FK
        bigint last_read_message_id FK
        timestamptz read_at
    }

    pinned_messages {
        bigint id PK
        bigint conversation_id FK
        bigint message_id FK
        bigint pinned_by_user_id FK
        timestamptz pinned_at
    }
```

## Rules the database keeps

- Any pair of users can have at most one direct conversation, enforced by storing the smaller user id in `direct_user_low_id`, the larger in `direct_user_high_id`, checking `direct_user_low_id < direct_user_high_id`, and adding a partial unique index for `kind = 'direct'`.
- Group conversations must have a `slug` and `title` and leave direct user columns null; direct conversations must leave `slug` and `title` null and fill both direct user columns.
- Only members listed in `conversation_members` can send messages, hold read positions, or pin messages in that conversation.
- Replies, read positions, and pinned messages can only point to a message that belongs to the same conversation, enforced by composite foreign keys to `messages (conversation_id, id)`.
- A message cannot reply to itself and cannot have a blank body.
- A user cannot block themselves or create duplicate block rows for the same target user.
- A user can add each `reaction_code` at most once per message.
- A member's `left_at` timestamp cannot be earlier than `joined_at`, and a message's `edited_at` or `deleted_at` cannot be earlier than `sent_at`.

## Design decisions

- **Canonical ordered user pair on `conversations`**: Storing `LEAST(u1, u2)` and `GREATEST(u1, u2)` in `direct_user_low_id` and `direct_user_high_id` prevents duplicate direct threads regardless of which user starts the chat. Use a separate `direct_conversations` table instead if you want zero nullable columns on `conversations`.
- **Composite foreign key `(conversation_id, reply_to_message_id)` on `messages`**: Referencing `messages (conversation_id, id)` guarantees at the database level that a reply never leaks a message from another private channel. Choose a simple `reply_to_message_id` foreign key only if your app intentionally supports forwarding or quoting messages across channels.
- **Separate `read_positions` table instead of a column on `conversation_members`**: Read cursors update far more often than memberships, and splitting them out avoids a circular foreign key between `conversation_members` and `messages`. Store `last_read_message_id` directly on `conversation_members` only in small apps that want one fewer join in the inbox query.
- **Keep `conversation_members` row with `left_at` instead of deleting on leave**: Marking `left_at` preserves historical sender foreign keys so past messages stay valid after someone leaves a channel. Delete membership rows instead only if you remove the composite sender foreign key on `messages`.
- **Store `reaction_code` as short text identifiers**: Using normalized codes like `thumbs_up` supports both standard Unicode emoji mapped in the UI and custom workspace icons. Store raw Unicode characters instead if you never plan to support custom reactions.

## When it grows

- **Partition `messages` by time or conversation hash**: When `messages` grows past hundreds of millions of rows and index maintenance slows down inserts, partition `messages` by month on `sent_at` (or by `conversation_id` hash) and move cold partitions to cheaper storage.
- **Materialize unread counters and latest message pointers**: When inbox sidebar queries scan too many recent messages per active user, store `last_message_id` on `conversations` and maintain cached unread counts updated asynchronously.
- **Add full-text or external search indexing**: When users search message history across many channels and `LIKE` scans hurt latency, add a `tsvector` GIN index on `messages.body` or stream messages to a dedicated search engine.
