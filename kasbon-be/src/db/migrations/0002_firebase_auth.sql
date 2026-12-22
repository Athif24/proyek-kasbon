ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "firebase_uid" text NOT NULL;
--> statement-breakpoint
ALTER TABLE "users" DROP COLUMN IF EXISTS "password_hash";
--> statement-breakpoint
DROP INDEX IF EXISTS "users_email_idx";
--> statement-breakpoint
CREATE UNIQUE INDEX IF NOT EXISTS "users_firebase_uid_idx" ON "users" USING btree ("firebase_uid");
--> statement-breakpoint
DROP TABLE IF EXISTS "refresh_tokens";
--> statement-breakpoint
DROP TABLE IF EXISTS "login_attempts";
--> statement-breakpoint
CREATE TABLE IF NOT EXISTS "claim_attempts" (
	"id" text PRIMARY KEY NOT NULL,
	"firebase_uid" text NOT NULL,
	"ip" text,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS "claim_attempts_uid_created_idx" ON "claim_attempts" USING btree ("firebase_uid","created_at");
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS "claim_attempts_ip_created_idx" ON "claim_attempts" USING btree ("ip","created_at");
