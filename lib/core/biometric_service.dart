import 'package:local_auth/local_auth.dart';

class BiometricService {
  BiometricService({
    LocalAuthentication? auth,
    Future<bool> Function()? canCheck,
    Future<bool> Function(String reason)? authenticate,
  }) : _auth = auth ?? LocalAuthentication(),
       _canCheckOverride = canCheck,
       _authenticateOverride = authenticate;

  final LocalAuthentication _auth;
  final Future<bool> Function()? _canCheckOverride;
  final Future<bool> Function(String reason)? _authenticateOverride;

  Future<bool> canAuthenticate() async {
    try {
      final override = _canCheckOverride;
      if (override != null) return await override();
      return await _auth.isDeviceSupported() &&
          await _auth.canCheckBiometrics &&
          (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticate({
    String reason = 'Unlock your bank session',
  }) async {
    try {
      if (!await canAuthenticate()) return false;
      final override = _authenticateOverride;
      if (override != null) return await override(reason);
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          useErrorDialogs: false,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}
