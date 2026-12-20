ALTER TABLE "debts" ALTER COLUMN "synced_at" SET DATA TYPE timestamp(3) with time zone USING date_trunc('milliseconds', "synced_at");
--> statement-breakpoint
ALTER TABLE "payments" ALTER COLUMN "synced_at" SET DATA TYPE timestamp(3) with time zone USING date_trunc('milliseconds', "synced_at");
