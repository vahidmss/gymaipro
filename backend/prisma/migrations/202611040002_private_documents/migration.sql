CREATE TABLE "client_documents" (
  "id" TEXT NOT NULL, "userId" TEXT NOT NULL, "kind" TEXT NOT NULL, "key" TEXT NOT NULL, "data" JSONB NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP, "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "client_documents_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "client_documents_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "client_documents_userId_kind_key_key" ON "client_documents"("userId","kind","key");
CREATE INDEX "client_documents_kind_userId_updatedAt_idx" ON "client_documents"("kind","userId","updatedAt");
CREATE TABLE "stored_files" (
  "id" TEXT NOT NULL, "userId" TEXT NOT NULL, "bucket" TEXT NOT NULL, "logicalPath" TEXT NOT NULL, "filename" TEXT NOT NULL,
  "mimeType" TEXT NOT NULL, "size" INTEGER NOT NULL, "isPublic" BOOLEAN NOT NULL DEFAULT false,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "stored_files_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "stored_files_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "stored_files_filename_key" ON "stored_files"("filename");
CREATE UNIQUE INDEX "stored_files_bucket_logicalPath_key" ON "stored_files"("bucket","logicalPath");
CREATE INDEX "stored_files_userId_bucket_idx" ON "stored_files"("userId","bucket");
