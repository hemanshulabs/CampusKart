import 'package:clerk_auth/clerk_auth.dart';

void main() {
  User? user;
  print(user?.emailAddresses.firstOrNull?.emailAddress);
}
