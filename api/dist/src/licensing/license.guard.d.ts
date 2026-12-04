import { CanActivate, ExecutionContext } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { ConfigService } from '@nestjs/config';
import { LicensingService } from './licensing.service';
export declare const SKIP_LICENSE_CHECK_KEY = "skipLicenseCheck";
export declare const SkipLicenseCheck: () => (target: any, key?: any, descriptor?: any) => any;
export declare class LicenseGuard implements CanActivate {
    private readonly reflector;
    private readonly licensingService;
    private readonly jwtService;
    private readonly configService;
    constructor(reflector: Reflector, licensingService: LicensingService, jwtService: JwtService, configService: ConfigService);
    canActivate(context: ExecutionContext): Promise<boolean>;
}
