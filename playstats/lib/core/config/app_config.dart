class AppConfig {
  static const String vercelApiBaseUrl = String.fromEnvironment(
    'VERCEL_API_BASE_URL',
    defaultValue: 'https://vercel-api-eta-silk.vercel.app',
  );

  static const String nhostSubdomain = String.fromEnvironment(
    'NHOST_SUBDOMAIN',
    defaultValue: 'qedohrxhreilxusrwojw',
  );

  static const String nhostRegion = String.fromEnvironment(
    'NHOST_REGION',
    defaultValue: 'ap-south-1',
  );

  static String get nhostGraphqlUrl =>
      'https://$nhostSubdomain.hasura.$nhostRegion.nhost.run/v1/graphql';

  static String get nhostAuthUrl =>
      'https://$nhostSubdomain.auth.$nhostRegion.nhost.run/v1';
}
