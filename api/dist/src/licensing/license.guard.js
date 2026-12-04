"use strict";
var __decorate = (this && this.__decorate) || function (decorators, target, key, desc) {
    var c = arguments.length, r = c < 3 ? target : desc === null ? desc = Object.getOwnPropertyDescriptor(target, key) : desc, d;
    if (typeof Reflect === "object" && typeof Reflect.decorate === "function") r = Reflect.decorate(decorators, target, key, desc);
    else for (var i = decorators.length - 1; i >= 0; i--) if (d = decorators[i]) r = (c < 3 ? d(r) : c > 3 ? d(target, key, r) : d(target, key)) || r;
    return c > 3 && r && Object.defineProperty(target, key, r), r;
};
var __metadata = (this && this.__metadata) || function (k, v) {
    if (typeof Reflect === "object" && typeof Reflect.metadata === "function") return Reflect.metadata(k, v);
};
Object.defineProperty(exports, "__esModule", { value: true });
exports.LicenseGuard = exports.SkipLicenseCheck = exports.SKIP_LICENSE_CHECK_KEY = void 0;
const common_1 = require("@nestjs/common");
const core_1 = require("@nestjs/core");
const jwt_1 = require("@nestjs/jwt");
const config_1 = require("@nestjs/config");
const licensing_service_1 = require("./licensing.service");
exports.SKIP_LICENSE_CHECK_KEY = 'skipLicenseCheck';
const SkipLicenseCheck = () => (target, key, descriptor) => {
    if (descriptor) {
        Reflect.defineMetadata(exports.SKIP_LICENSE_CHECK_KEY, true, descriptor.value);
        return descriptor;
    }
    Reflect.defineMetadata(exports.SKIP_LICENSE_CHECK_KEY, true, target);
    return target;
};
exports.SkipLicenseCheck = SkipLicenseCheck;
let LicenseGuard = class LicenseGuard {
    constructor(reflector, licensingService, jwtService, configService) {
        this.reflector = reflector;
        this.licensingService = licensingService;
        this.jwtService = jwtService;
        this.configService = configService;
    }
    async canActivate(context) {
        if (!this.licensingService.isSelfHosted()) {
            return true;
        }
        const skipCheck = this.reflector.getAllAndOverride(exports.SKIP_LICENSE_CHECK_KEY, [
            context.getHandler(),
            context.getClass(),
        ]);
        if (skipCheck) {
            return true;
        }
        const request = context.switchToHttp().getRequest();
        let businessId = request.user?.activeBusinessId ||
            request.headers['x-business-id'] ||
            request.params?.businessId;
        if (!businessId) {
            const authHeader = request.headers?.authorization;
            if (typeof authHeader === 'string' && authHeader.startsWith('Bearer ')) {
                const token = authHeader.slice(7).trim();
                try {
                    const secret = this.configService.get('JWT_ACCESS_SECRET', 'super_secret_access_key');
                    const payload = this.jwtService.verify(token, { secret });
                    if (payload?.isSuperAdmin) {
                        return true;
                    }
                    businessId = payload?.activeBusinessId;
                }
                catch {
                    return true;
                }
            }
        }
        else if (request.user?.isSuperAdmin) {
            return true;
        }
        if (!businessId) {
            return true;
        }
        return this.licensingService.validateRequestLicense(businessId);
    }
};
exports.LicenseGuard = LicenseGuard;
exports.LicenseGuard = LicenseGuard = __decorate([
    (0, common_1.Injectable)(),
    __metadata("design:paramtypes", [core_1.Reflector,
        licensing_service_1.LicensingService,
        jwt_1.JwtService,
        config_1.ConfigService])
], LicenseGuard);
//# sourceMappingURL=license.guard.js.map