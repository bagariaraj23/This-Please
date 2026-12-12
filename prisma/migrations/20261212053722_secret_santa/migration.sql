-- CreateEnum
CREATE TYPE "SantaStatus" AS ENUM ('OPEN', 'DRAWN', 'REVEALED', 'CANCELLED');

-- CreateEnum
CREATE TYPE "SantaMemberStatus" AS ENUM ('INVITED', 'JOINED');

-- CreateTable
CREATE TABLE "santa_events" (
    "id" TEXT NOT NULL,
    "code" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "note" TEXT NOT NULL DEFAULT '',
    "budget_paise" INTEGER,
    "exchange_at" DATE,
    "organizer_id" TEXT NOT NULL,
    "status" "SantaStatus" NOT NULL DEFAULT 'OPEN',
    "drawn_at" TIMESTAMP(3),
    "revealed_at" TIMESTAMP(3),
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "santa_events_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "santa_members" (
    "event_id" TEXT NOT NULL,
    "user_id" TEXT NOT NULL,
    "status" "SantaMemberStatus" NOT NULL DEFAULT 'JOINED',
    "codename" TEXT NOT NULL DEFAULT '',
    "guess_user_id" TEXT,
    "guessed_at" TIMESTAMP(3),
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "santa_members_pkey" PRIMARY KEY ("event_id","user_id")
);

-- CreateTable
CREATE TABLE "santa_assignments" (
    "id" TEXT NOT NULL,
    "event_id" TEXT NOT NULL,
    "santa_id" TEXT NOT NULL,
    "giftee_id" TEXT NOT NULL,

    CONSTRAINT "santa_assignments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "santa_clues" (
    "id" TEXT NOT NULL,
    "event_id" TEXT NOT NULL,
    "santa_id" TEXT NOT NULL,
    "giftee_id" TEXT NOT NULL,
    "text" TEXT NOT NULL,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "santa_clues_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "santa_events_code_key" ON "santa_events"("code");

-- CreateIndex
CREATE INDEX "santa_events_organizer_id_created_at_idx" ON "santa_events"("organizer_id", "created_at");

-- CreateIndex
CREATE INDEX "santa_members_user_id_idx" ON "santa_members"("user_id");

-- CreateIndex
CREATE UNIQUE INDEX "santa_assignments_event_id_santa_id_key" ON "santa_assignments"("event_id", "santa_id");

-- CreateIndex
CREATE UNIQUE INDEX "santa_assignments_event_id_giftee_id_key" ON "santa_assignments"("event_id", "giftee_id");

-- CreateIndex
CREATE INDEX "santa_clues_event_id_giftee_id_idx" ON "santa_clues"("event_id", "giftee_id");

-- CreateIndex
CREATE INDEX "santa_clues_event_id_santa_id_idx" ON "santa_clues"("event_id", "santa_id");

-- AddForeignKey
ALTER TABLE "santa_events" ADD CONSTRAINT "santa_events_organizer_id_fkey" FOREIGN KEY ("organizer_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "santa_members" ADD CONSTRAINT "santa_members_event_id_fkey" FOREIGN KEY ("event_id") REFERENCES "santa_events"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "santa_members" ADD CONSTRAINT "santa_members_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "santa_assignments" ADD CONSTRAINT "santa_assignments_event_id_fkey" FOREIGN KEY ("event_id") REFERENCES "santa_events"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "santa_clues" ADD CONSTRAINT "santa_clues_event_id_fkey" FOREIGN KEY ("event_id") REFERENCES "santa_events"("id") ON DELETE CASCADE ON UPDATE CASCADE;
