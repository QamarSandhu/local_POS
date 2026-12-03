"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.SyncCoreEntitiesSchema1789100000000 = void 0;
class SyncCoreEntitiesSchema1789100000000 {
    constructor() {
        this.name = 'SyncCoreEntitiesSchema1789100000000';
    }
    async up(queryRunner) {
        await queryRunner.query(`CREATE EXTENSION IF NOT EXISTS "uuid-ossp"`);
        await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS "business_billings" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "businessId" uuid NOT NULL,
        "billingCycle" character varying(7) NOT NULL,
        "plan" character varying NOT NULL DEFAULT 'PAY_PER_PRINT',
        "printsCount" integer NOT NULL DEFAULT '0',
        "amountDue" numeric(10,2) NOT NULL DEFAULT '0',
        "amountPaid" numeric(10,2) NOT NULL DEFAULT '0',
        "status" character varying NOT NULL DEFAULT 'UNPAID',
        "paidAt" TIMESTAMP,
        "paymentMethod" character varying,
        "notes" text,
        "createdAt" TIMESTAMP NOT NULL DEFAULT now(),
        "updatedAt" TIMESTAMP NOT NULL DEFAULT now(),
        CONSTRAINT "PK_a793870385c34f667c9a7a7fb12" PRIMARY KEY ("id")
      )
    `);
        await queryRunner.query(`CREATE UNIQUE INDEX IF NOT EXISTS "IDX_3184183ba84cee7efb29a9db49" ON "business_billings" ("businessId", "billingCycle")`);
        await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS "business_types" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "name" character varying NOT NULL,
        "slug" character varying NOT NULL,
        "description" text,
        "icon" character varying,
        "isActive" boolean NOT NULL DEFAULT true,
        "displayOrder" integer NOT NULL DEFAULT '0',
        "createdAt" TIMESTAMP NOT NULL DEFAULT now(),
        "updatedAt" TIMESTAMP NOT NULL DEFAULT now(),
        CONSTRAINT "UQ_3894005288e759379ee7b56622a" UNIQUE ("name"),
        CONSTRAINT "UQ_2ca4e4113e4d80a07d57be266a4" UNIQUE ("slug"),
        CONSTRAINT "PK_3c34c2b0b96fd7d13d7b4750b27" PRIMARY KEY ("id")
      )
    `);
        await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS "contact_settings" (
        "id" character varying NOT NULL DEFAULT 'default',
        "contactEmail" character varying(255) NOT NULL DEFAULT 'support@letsbuyit.com',
        "phoneNumber" character varying(50),
        "whatsappNumber" character varying(50),
        "businessHours" character varying(255),
        "description" text,
        "updatedAt" TIMESTAMP NOT NULL DEFAULT now(),
        CONSTRAINT "PK_2bee292200e4fbebc9a627a6282" PRIMARY KEY ("id")
      )
    `);
        await queryRunner.query(`
      CREATE TABLE IF NOT EXISTS "contact_messages" (
        "id" uuid NOT NULL DEFAULT uuid_generate_v4(),
        "name" character varying(100) NOT NULL,
        "email" character varying(150) NOT NULL,
        "phone" character varying(50),
        "subject" character varying(255) NOT NULL,
        "message" text NOT NULL,
        "status" character varying(20) NOT NULL DEFAULT 'NEW',
        "createdAt" TIMESTAMP NOT NULL DEFAULT now(),
        "updatedAt" TIMESTAMP NOT NULL DEFAULT now(),
        CONSTRAINT "PK_b74f96eb2edd977ccfba6533293" PRIMARY KEY ("id")
      )
    `);
        await queryRunner.query(`ALTER TABLE "business_settings" ADD COLUMN IF NOT EXISTS "orderColumns" text`);
        await queryRunner.query(`ALTER TABLE "customers" ADD COLUMN IF NOT EXISTS "address" text`);
        await queryRunner.query(`ALTER TABLE "orders" ADD COLUMN IF NOT EXISTS "tableNumber" character varying`);
        await queryRunner.query(`ALTER TABLE "orders" ADD COLUMN IF NOT EXISTS "deliveryAddress" text`);
        await queryRunner.query(`ALTER TABLE "orders" ADD COLUMN IF NOT EXISTS "customerNotes" text`);
        await queryRunner.query(`ALTER TABLE "orders" ADD COLUMN IF NOT EXISTS "cancelReason" text`);
        await queryRunner.query(`ALTER TABLE "cities" ADD COLUMN IF NOT EXISTS "state" character varying(100)`);
        await queryRunner.query(`ALTER TABLE "businesses" ADD COLUMN IF NOT EXISTS "pricingPlan" character varying NOT NULL DEFAULT 'PAY_PER_PRINT'`);
        await queryRunner.query(`ALTER TABLE "businesses" ADD COLUMN IF NOT EXISTS "posPrintsCount" integer NOT NULL DEFAULT '0'`);
        await queryRunner.query(`ALTER TABLE "businesses" ADD COLUMN IF NOT EXISTS "activatedAt" TIMESTAMP`);
        await queryRunner.query(`ALTER TABLE "businesses" ADD COLUMN IF NOT EXISTS "suspendReason" text`);
        await queryRunner.query(`ALTER TABLE "businesses" ADD COLUMN IF NOT EXISTS "businessTypeId" uuid`);
        await queryRunner.query(`ALTER TABLE "businesses" ALTER COLUMN "isActive" SET DEFAULT false`);
        await queryRunner.query(`ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "isSuperAdmin" boolean NOT NULL DEFAULT false`);
        await queryRunner.query(`ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "platformRole" character varying`);
        await queryRunner.query(`ALTER TABLE "users" ADD COLUMN IF NOT EXISTS "isActive" boolean NOT NULL DEFAULT true`);
        await queryRunner.query(`ALTER TABLE "order_item_addons" ALTER COLUMN "addonId" DROP NOT NULL`);
        await queryRunner.query(`
      DO $$
      BEGIN
        IF EXISTS (
          SELECT 1 FROM information_schema.columns
          WHERE table_name = 'orders' AND column_name = 'salesmanId' AND data_type <> 'uuid'
        ) THEN
          ALTER TABLE "orders" ALTER COLUMN "salesmanId" TYPE uuid USING NULLIF("salesmanId", '')::uuid;
        END IF;
      END $$;
    `);
        await queryRunner.query(`CREATE INDEX IF NOT EXISTS "IDX_f917a56e0bd163b33301f54ded" ON "orders" ("businessId", "createdAt")`);
        await queryRunner.query(`
      DO $$
      BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'FK_d283cbb1fcccf68c33fd0d99edb') THEN
          ALTER TABLE "business_billings" ADD CONSTRAINT "FK_d283cbb1fcccf68c33fd0d99edb"
            FOREIGN KEY ("businessId") REFERENCES "businesses"("id") ON DELETE CASCADE ON UPDATE NO ACTION;
        END IF;
        IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'FK_01845bacd013698b8bffb920933') THEN
          ALTER TABLE "businesses" ADD CONSTRAINT "FK_01845bacd013698b8bffb920933"
            FOREIGN KEY ("businessTypeId") REFERENCES "business_types"("id") ON DELETE SET NULL ON UPDATE NO ACTION;
        END IF;
        IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'FK_66043599460074de5487ccb936b') THEN
          ALTER TABLE "orders" ADD CONSTRAINT "FK_66043599460074de5487ccb936b"
            FOREIGN KEY ("salesmanId") REFERENCES "users"("id") ON DELETE NO ACTION ON UPDATE NO ACTION;
        END IF;
      END $$;
    `);
    }
    async down(queryRunner) {
        await queryRunner.query(`ALTER TABLE "orders" DROP CONSTRAINT IF EXISTS "FK_66043599460074de5487ccb936b"`);
        await queryRunner.query(`ALTER TABLE "businesses" DROP CONSTRAINT IF EXISTS "FK_01845bacd013698b8bffb920933"`);
        await queryRunner.query(`ALTER TABLE "business_billings" DROP CONSTRAINT IF EXISTS "FK_d283cbb1fcccf68c33fd0d99edb"`);
        await queryRunner.query(`DROP INDEX IF EXISTS "IDX_f917a56e0bd163b33301f54ded"`);
        await queryRunner.query(`DROP TABLE IF EXISTS "contact_messages"`);
        await queryRunner.query(`DROP TABLE IF EXISTS "contact_settings"`);
        await queryRunner.query(`DROP TABLE IF EXISTS "business_types"`);
        await queryRunner.query(`DROP INDEX IF EXISTS "IDX_3184183ba84cee7efb29a9db49"`);
        await queryRunner.query(`DROP TABLE IF EXISTS "business_billings"`);
    }
}
exports.SyncCoreEntitiesSchema1789100000000 = SyncCoreEntitiesSchema1789100000000;
//# sourceMappingURL=1789100000000-SyncCoreEntitiesSchema.js.map