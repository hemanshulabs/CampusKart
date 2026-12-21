import 'package:clerk_auth/clerk_auth.dart';
import 'package:flutter/foundation.dart';

void main() {
  debugPrint(primaryEmail(null));
}

String? primaryEmail(User? user) =>
    user?.emailAddresses?.firstOrNull?.emailAddress;
