export type RuntimeBindings = {
  APP_ENVIRONMENT?: 'staging' | 'production';
  DATABASE_URL?: string;
  CLERK_PUBLISHABLE_KEY?: string;
  CLERK_SECRET_KEY?: string;
  CLERK_JWT_KEY?: string;
  CLERK_AUTHORIZED_PARTIES?: string;
  SERVICE_TIME_ZONE?: string;
  SERVICE_START_LOCAL?: string;
  SERVICE_END_LOCAL?: string;
  ORDER_CUTOFF_LOCAL?: string;
  PICKUP_LOCATION?: string;
  PICKUP_WINDOW?: string;
  RAZORPAY_KEY_ID?: string;
  RAZORPAY_KEY_SECRET?: string;
  RAZORPAY_WEBHOOK_SECRET?: string;
  FIREBASE_SERVICE_ACCOUNT_JSON?: string;
};

export type AppEnv = {
  Bindings: RuntimeBindings;
  Variables: {
    clerkUserId: string;
    campusAccount: import('./modules/auth/account.middleware.js').CampusAccount;
  };
};

export function runtimeValue(
  bindings: RuntimeBindings | undefined,
  key: keyof RuntimeBindings,
): string | undefined {
  return bindings?.[key] ??
    (typeof process !== 'undefined' ? process.env[key] : undefined);
}
