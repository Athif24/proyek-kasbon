CREATE TABLE "debts" (
	"id" text PRIMARY KEY NOT NULL,
	"user_id" text NOT NULL,
	"arah" text NOT NULL,
	"nama" text NOT NULL,
	"nomor_wa" text,
	"nominal_total" integer NOT NULL,
	"tanggal_pinjam" date NOT NULL,
	"jatuh_tempo" date NOT NULL,
	"catatan" text,
	"pengingat_h3" boolean DEFAULT true NOT NULL,
	"pengingat_h1" boolean DEFAULT true NOT NULL,
	"pengingat_h0" boolean DEFAULT true NOT NULL,
	"created_at" timestamp with time zone NOT NULL,
	"updated_at" timestamp with time zone NOT NULL,
	"deleted_at" timestamp with time zone,
	"synced_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "login_attempts" (
	"id" text PRIMARY KEY NOT NULL,
	"user_id" text,
	"email" text,
	"ip" text,
	"kind" text DEFAULT 'login' NOT NULL,
	"success" boolean DEFAULT false NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"synced_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "payments" (
	"id" text PRIMARY KEY NOT NULL,
	"user_id" text NOT NULL,
	"debt_id" text NOT NULL,
	"nominal" integer NOT NULL,
	"tanggal" date NOT NULL,
	"created_at" timestamp with time zone NOT NULL,
	"updated_at" timestamp with time zone NOT NULL,
	"deleted_at" timestamp with time zone,
	"synced_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "refresh_tokens" (
	"id" text PRIMARY KEY NOT NULL,
	"user_id" text NOT NULL,
	"family_id" text NOT NULL,
	"token_hash" text NOT NULL,
	"replaced_at" timestamp with time zone,
	"retry_used" boolean DEFAULT false NOT NULL,
	"revoked_at" timestamp with time zone,
	"expires_at" timestamp with time zone NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"synced_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE TABLE "users" (
	"id" text PRIMARY KEY NOT NULL,
	"user_id" text NOT NULL,
	"nama" text NOT NULL,
	"email" text NOT NULL,
	"nomor_wa" text,
	"password_hash" text NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	"synced_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
ALTER TABLE "payments" ADD CONSTRAINT "payments_debt_id_debts_id_fk" FOREIGN KEY ("debt_id") REFERENCES "public"."debts"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
CREATE INDEX "debts_user_synced_idx" ON "debts" USING btree ("user_id","synced_at","id");--> statement-breakpoint
CREATE INDEX "debts_user_updated_idx" ON "debts" USING btree ("user_id","updated_at");--> statement-breakpoint
CREATE INDEX "debts_user_deleted_due_idx" ON "debts" USING btree ("user_id","deleted_at","jatuh_tempo");--> statement-breakpoint
CREATE INDEX "login_attempts_user_synced_idx" ON "login_attempts" USING btree ("user_id","synced_at","id");--> statement-breakpoint
CREATE INDEX "login_attempts_lookup_idx" ON "login_attempts" USING btree ("kind","email","ip","created_at");--> statement-breakpoint
CREATE INDEX "payments_user_synced_idx" ON "payments" USING btree ("user_id","synced_at","id");--> statement-breakpoint
CREATE INDEX "payments_user_updated_idx" ON "payments" USING btree ("user_id","updated_at");--> statement-breakpoint
CREATE INDEX "payments_debt_idx" ON "payments" USING btree ("user_id","debt_id","deleted_at");--> statement-breakpoint
CREATE UNIQUE INDEX "refresh_tokens_hash_idx" ON "refresh_tokens" USING btree ("token_hash");--> statement-breakpoint
CREATE INDEX "refresh_tokens_user_synced_idx" ON "refresh_tokens" USING btree ("user_id","synced_at","id");--> statement-breakpoint
CREATE INDEX "refresh_tokens_family_idx" ON "refresh_tokens" USING btree ("family_id");--> statement-breakpoint
CREATE UNIQUE INDEX "users_email_idx" ON "users" USING btree ("email");--> statement-breakpoint
CREATE UNIQUE INDEX "users_user_id_idx" ON "users" USING btree ("user_id");--> statement-breakpoint
CREATE INDEX "users_user_synced_idx" ON "users" USING btree ("user_id","synced_at","id");