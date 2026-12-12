-- CreateEnum
CREATE TYPE "PlannerKind" AS ENUM ('BIRTHDAY', 'WEDDING', 'ANNIVERSARY', 'CORPORATE', 'MEETUP', 'TECH_EVENT', 'FAMILY', 'OTHER');

-- CreateEnum
CREATE TYPE "PlannerStatus" AS ENUM ('OPEN', 'CANCELLED');

-- CreateEnum
CREATE TYPE "RsvpStatus" AS ENUM ('GOING', 'MAYBE', 'NO');

-- AlterTable
ALTER TABLE "santa_events" ADD COLUMN     "kind" TEXT NOT NULL DEFAULT 'christmas';

-- AlterTable
ALTER TABLE "santa_members" ADD COLUMN     "intent" TEXT NOT NULL DEFAULT '',
ADD COLUMN     "team" TEXT NOT NULL DEFAULT '';

-- CreateTable
CREATE TABLE "planner_events" (
    "id" TEXT NOT NULL,
    "code" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "kind" "PlannerKind" NOT NULL DEFAULT 'OTHER',
    "description" TEXT NOT NULL DEFAULT '',
    "venue" TEXT NOT NULL DEFAULT '',
    "starts_at" TIMESTAMP(3) NOT NULL,
    "ends_at" TIMESTAMP(3),
    "capacity" INTEGER,
    "dress_code" TEXT NOT NULL DEFAULT '',
    "gift_list_code" TEXT NOT NULL DEFAULT '',
    "show_guest_list" BOOLEAN NOT NULL DEFAULT true,
    "organizer_id" TEXT NOT NULL,
    "status" "PlannerStatus" NOT NULL DEFAULT 'OPEN',
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "planner_events_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "planner_rsvps" (
    "event_id" TEXT NOT NULL,
    "user_id" TEXT NOT NULL,
    "status" "RsvpStatus" NOT NULL,
    "guests" INTEGER NOT NULL DEFAULT 0,
    "note" TEXT NOT NULL DEFAULT '',
    "updated_at" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "planner_rsvps_pkey" PRIMARY KEY ("event_id","user_id")
);

-- CreateTable
CREATE TABLE "planner_agenda" (
    "id" TEXT NOT NULL,
    "event_id" TEXT NOT NULL,
    "at" TEXT NOT NULL DEFAULT '',
    "title" TEXT NOT NULL,
    "details" TEXT NOT NULL DEFAULT '',
    "position" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "planner_agenda_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "planner_tasks" (
    "id" TEXT NOT NULL,
    "event_id" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "done" BOOLEAN NOT NULL DEFAULT false,
    "position" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "planner_tasks_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "idempotency_keys" (
    "user_id" TEXT NOT NULL,
    "key" TEXT NOT NULL,
    "route" TEXT NOT NULL,
    "status" INTEGER NOT NULL,
    "body" JSONB NOT NULL,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "idempotency_keys_pkey" PRIMARY KEY ("user_id","key")
);

-- CreateIndex
CREATE UNIQUE INDEX "planner_events_code_key" ON "planner_events"("code");

-- CreateIndex
CREATE INDEX "planner_events_organizer_id_starts_at_idx" ON "planner_events"("organizer_id", "starts_at");

-- CreateIndex
CREATE INDEX "planner_events_starts_at_idx" ON "planner_events"("starts_at");

-- CreateIndex
CREATE INDEX "planner_rsvps_event_id_status_idx" ON "planner_rsvps"("event_id", "status");

-- CreateIndex
CREATE INDEX "planner_rsvps_user_id_idx" ON "planner_rsvps"("user_id");

-- CreateIndex
CREATE INDEX "planner_agenda_event_id_position_idx" ON "planner_agenda"("event_id", "position");

-- CreateIndex
CREATE INDEX "planner_tasks_event_id_position_idx" ON "planner_tasks"("event_id", "position");

-- CreateIndex
CREATE INDEX "idempotency_keys_created_at_idx" ON "idempotency_keys"("created_at");

-- AddForeignKey
ALTER TABLE "planner_events" ADD CONSTRAINT "planner_events_organizer_id_fkey" FOREIGN KEY ("organizer_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "planner_rsvps" ADD CONSTRAINT "planner_rsvps_event_id_fkey" FOREIGN KEY ("event_id") REFERENCES "planner_events"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "planner_rsvps" ADD CONSTRAINT "planner_rsvps_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "planner_agenda" ADD CONSTRAINT "planner_agenda_event_id_fkey" FOREIGN KEY ("event_id") REFERENCES "planner_events"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "planner_tasks" ADD CONSTRAINT "planner_tasks_event_id_fkey" FOREIGN KEY ("event_id") REFERENCES "planner_events"("id") ON DELETE CASCADE ON UPDATE CASCADE;
