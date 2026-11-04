ALTER TABLE profiles ADD COLUMN "publicChatBlockedUntil" TIMESTAMP(3), ADD COLUMN "publicChatBlockReason" TEXT;
ALTER TABLE chat_conversations ADD COLUMN "pairKey" TEXT;
CREATE UNIQUE INDEX "chat_conversations_pairKey_key" ON chat_conversations("pairKey");
ALTER TABLE chat_messages ADD COLUMN "isDeleted" BOOLEAN NOT NULL DEFAULT false,
  ADD COLUMN "messageType" TEXT NOT NULL DEFAULT 'text', ADD COLUMN "attachmentName" TEXT,
  ADD COLUMN "attachmentSize" INTEGER, ADD COLUMN "durationSeconds" INTEGER,
  ADD COLUMN "clientMessageId" TEXT, ADD COLUMN "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP;
CREATE UNIQUE INDEX "chat_messages_conversationId_senderId_clientMessageId_key" ON chat_messages("conversationId", "senderId", "clientMessageId");
ALTER TABLE friendships ADD COLUMN "pairKey" TEXT, ADD COLUMN message TEXT;
CREATE UNIQUE INDEX "friendships_pairKey_key" ON friendships("pairKey");
CREATE TABLE user_blocks (
  id TEXT PRIMARY KEY, "blockerId" TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE ON UPDATE CASCADE,
  "blockedId" TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE ON UPDATE CASCADE,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT user_blocks_self_check CHECK ("blockerId" <> "blockedId")
);
CREATE UNIQUE INDEX "user_blocks_blockerId_blockedId_key" ON user_blocks("blockerId", "blockedId");
CREATE INDEX "user_blocks_blockedId_idx" ON user_blocks("blockedId");
CREATE TABLE chat_participant_states (
  "conversationId" TEXT NOT NULL REFERENCES chat_conversations(id) ON DELETE CASCADE ON UPDATE CASCADE,
  "userId" TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE ON UPDATE CASCADE,
  "lastReadAt" TIMESTAMP(3), "clearedAt" TIMESTAMP(3), "isHidden" BOOLEAN NOT NULL DEFAULT false,
  "activeUntil" TIMESTAMP(3), PRIMARY KEY ("conversationId", "userId")
);
