import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../l10n/app_localizations.dart';
import '../settings/app_settings.dart';

/// Kilitli klasörleri açar. Önce cihazın kendi kilidi denenir (parmak izi,
/// yüz, Touch ID, Windows Hello ya da cihaz şifresi). Cihazda bunlar yoksa
/// Karargâh'a özel bir şifre sorulur.
Future<bool> unlockLocked(BuildContext context, KarargahStore store, AppSettings settings) async {
  if (store.unlocked) return true;
  final l = AppLocalizations.of(context);
  final ok = await _deviceAuth(l.lockReason) ?? (context.mounted && await _pinAuth(context, settings));
  if (ok) store.unlock();
  return ok;
}

/// Cihaz kilidiyle doğrulama. Cihaz desteklemiyorsa null döner.
Future<bool?> _deviceAuth(String reason) async {
  final auth = LocalAuthentication();
  try {
    if (!await auth.isDeviceSupported()) return null;
    return await auth.authenticate(localizedReason: reason, persistAcrossBackgrounding: true);
  } on PlatformException {
    return null;
  } catch (_) {
    return null;
  }
}

String _hash(String pin) => sha256.convert(utf8.encode('karargah:$pin')).toString();

/// Uygulamaya özel şifre: ilk seferde belirlenir, sonra sorulur.
Future<bool> _pinAuth(BuildContext context, AppSettings settings) async {
  final l = AppLocalizations.of(context);
  final existing = settings.lockPinHash;
  if (existing == null) {
    final first = await _askPin(context, l.lockSetPin);
    if (first == null || first.length < 4 || !context.mounted) return false;
    final again = await _askPin(context, l.lockRepeatPin);
    if (again != first) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.lockPinMismatch)));
      }
      return false;
    }
    settings.setLockPinHash(_hash(first));
    return true;
  }
  final pin = await _askPin(context, l.lockEnterPin);
  if (pin == null) return false;
  final ok = _hash(pin) == existing;
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.lockWrongPin)));
  }
  return ok;
}

Future<String?> _askPin(BuildContext context, String title) {
  final c = TextEditingController();
  final l = AppLocalizations.of(context);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        obscureText: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
        decoration: InputDecoration(helperText: l.lockPinHint),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.cancel)),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(l.ok)),
      ],
    ),
  );
}
