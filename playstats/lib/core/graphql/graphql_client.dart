import 'package:flutter/material.dart';
import 'package:graphql_flutter/graphql_flutter.dart';
import 'package:playstats/core/config/app_config.dart';
import 'package:playstats/core/auth/auth_service.dart';

class GraphQLClientSetup {
  static final AuthService _authService = AuthService();

  static ValueNotifier<GraphQLClient> getClient() {
    final httpLink = HttpLink(AppConfig.nhostGraphqlUrl);

    final authLink = AuthLink(
      getToken: () async {
        final token = await _authService.getAccessToken();
        return token != null ? 'Bearer $token' : null;
      },
    );

    final link = authLink.concat(httpLink);

    return ValueNotifier(
      GraphQLClient(
        link: link,
        cache: GraphQLCache(store: InMemoryStore()),
      ),
    );
  }
}
