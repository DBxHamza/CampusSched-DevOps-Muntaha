-- Constraints and demo data. Runs after every "prisma db push", so each statement can safely run again.
ALTER TABLE "User" DROP CONSTRAINT IF EXISTS user_email_has_at;
ALTER TABLE "User" ADD CONSTRAINT user_email_has_at CHECK (position('@' in "email") > 1);
INSERT INTO "User" ("id", "email", "name", "role", "passwordHash") VALUES ('demo-user-1', 'demo@example.com', 'Demo Coordinator', 'COORDINATOR', 'scrypt$994c4ad94f51ff3df8f94e7b00676c75$6a0ff6f4fcdf9bec3b7959454a71bfc48198efd917c3392e7682bf0d89e9f2977ee820d3d9bcdeafbc6ad831e289d5047ba1ff5462fb6001e0cb2bccf68bfb57') ON CONFLICT ("email") DO NOTHING;
