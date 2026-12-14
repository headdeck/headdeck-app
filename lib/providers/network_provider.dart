import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/headscale_node.dart';
import '../models/headscale_api_key.dart';
import '../models/headscale_preauth_key.dart';
import '../models/headscale_user.dart';
import 'auth_provider.dart';

final usersProvider = FutureProvider.autoDispose<List<HeadscaleUser>>((ref) {
  return ref.watch(headscaleApiProvider).listUsers();
}, retry: (count, error) => null);

final nodesProvider = FutureProvider.autoDispose<List<HeadscaleNode>>((ref) {
  return ref.watch(headscaleApiProvider).listNodes();
}, retry: (count, error) => null);

final preAuthKeysProvider =
    FutureProvider.autoDispose<List<HeadscalePreAuthKey>>((ref) {
      return ref.watch(headscaleApiProvider).listPreAuthKeys();
    }, retry: (count, error) => null);

final apiKeysProvider = FutureProvider.autoDispose<List<HeadscaleApiKey>>((
  ref,
) {
  return ref.watch(headscaleApiProvider).listApiKeys();
}, retry: (count, error) => null);
