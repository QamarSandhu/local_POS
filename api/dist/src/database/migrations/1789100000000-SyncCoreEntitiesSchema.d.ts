import { MigrationInterface, QueryRunner } from 'typeorm';
export declare class SyncCoreEntitiesSchema1789100000000 implements MigrationInterface {
    name: string;
    up(queryRunner: QueryRunner): Promise<void>;
    down(queryRunner: QueryRunner): Promise<void>;
}
