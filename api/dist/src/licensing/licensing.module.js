"use strict";
var __decorate = (this && this.__decorate) || function (decorators, target, key, desc) {
    var c = arguments.length, r = c < 3 ? target : desc === null ? desc = Object.getOwnPropertyDescriptor(target, key) : desc, d;
    if (typeof Reflect === "object" && typeof Reflect.decorate === "function") r = Reflect.decorate(decorators, target, key, desc);
    else for (var i = decorators.length - 1; i >= 0; i--) if (d = decorators[i]) r = (c < 3 ? d(r) : c > 3 ? d(target, key, r) : d(target, key)) || r;
    return c > 3 && r && Object.defineProperty(target, key, r), r;
};
Object.defineProperty(exports, "__esModule", { value: true });
exports.LicensingModule = void 0;
const common_1 = require("@nestjs/common");
const typeorm_1 = require("@nestjs/typeorm");
const core_1 = require("@nestjs/core");
const jwt_1 = require("@nestjs/jwt");
const config_1 = require("@nestjs/config");
const license_entity_1 = require("../database/entities/license.entity");
const payment_record_entity_1 = require("../database/entities/payment-record.entity");
const business_entity_1 = require("../database/entities/business.entity");
const licensing_service_1 = require("./licensing.service");
const payment_service_1 = require("./payment.service");
const licensing_controller_1 = require("./licensing.controller");
const license_guard_1 = require("./license.guard");
let LicensingModule = class LicensingModule {
};
exports.LicensingModule = LicensingModule;
exports.LicensingModule = LicensingModule = __decorate([
    (0, common_1.Module)({
        imports: [
            config_1.ConfigModule,
            typeorm_1.TypeOrmModule.forFeature([license_entity_1.License, payment_record_entity_1.PaymentRecord, business_entity_1.Business]),
            jwt_1.JwtModule.registerAsync({
                imports: [config_1.ConfigModule],
                useFactory: async (configService) => ({
                    secret: configService.get('JWT_ACCESS_SECRET', 'super_secret_access_key'),
                }),
                inject: [config_1.ConfigService],
            }),
        ],
        controllers: [licensing_controller_1.LicensingController],
        providers: [
            licensing_service_1.LicensingService,
            payment_service_1.PaymentService,
            license_guard_1.LicenseGuard,
            {
                provide: core_1.APP_GUARD,
                useClass: license_guard_1.LicenseGuard,
            },
        ],
        exports: [licensing_service_1.LicensingService, payment_service_1.PaymentService, license_guard_1.LicenseGuard],
    })
], LicensingModule);
//# sourceMappingURL=licensing.module.js.map