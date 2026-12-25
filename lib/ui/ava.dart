import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/voice.dart';

class PairText {
  final String en, fa;
  const PairText(this.en, this.fa);
  factory PairText.decode(String raw) {
    final data = jsonDecode(raw) as Map;
    final a = (data['source'] as String).trim(),
        b = (data['target'] as String).trim();
    if (a.isEmpty || b.isEmpty || !['en', 'fa'].contains(data['lang']))
      throw const FormatException();
    return data['lang'] == 'en' ? PairText(a, b) : PairText(b, a);
  }
}

class Ava {
  static bool active = false;
  static Future<PairText?> open(
    BuildContext context, {
    bool standalone = false,
    String lang = 'fa',
    String seed = '',
    String prompt = '',
    bool locked = false,
    bool spoken = false,
  }) async {
    if (active) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('پنجرهٔ باز آوا را ببندید.')),
      );
      return null;
    }
    active = true;
    try {
      await Voice.stop();
      if (Voice.listening.value) await Voice.stopListening();
      final request = standalone
          ? ''
          : jsonEncode({
              'lang': lang,
              'seed': seed,
              'prompt': prompt,
              'locked': locked,
              'spoken': spoken,
            });
      String? raw;
      if (Platform.isAndroid) {
        raw = await const MethodChannel('shavix/ava')
            .invokeMethod<String>('open', request);
      } else if (Platform.isWindows) {
        final exe = File(Platform.resolvedExecutable)
            .parent
            .uri
            .resolve('ava/Ava.exe')
            .toFilePath();
        final child = await Process.start(exe, [if (!standalone) '--lesson']);
        final output = child.stdout.transform(utf8.decoder).join();
        child.stderr.drain<void>();
        if (!standalone) child.stdin.writeln(request);
        try {
          await child.stdin.close();
        } on IOException catch (_) {}
        final code = await child.exitCode;
        if (code == 113) throw StateError('busy');
        if (code != 0) throw ProcessException(exe, [], 'Ava', code);
        raw = await output;
      } else {
        throw UnsupportedError('platform');
      }
      if (raw != null && raw.isNotEmpty) return PairText.decode(raw);
    } catch (e) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is StateError
                  ? 'ابتدا پنجرهٔ قبلی آوا را ببندید.'
                  : 'آوا اجرا نشد. نصب کامل برنامه و به‌روز بودن WebView را بررسی کنید.',
            ),
          ),
        );
    } finally {
      active = false;
    }
    return null;
  }
}

class AvaButton extends StatelessWidget {
  final String seed, prompt;
  final bool spoken;
  final ValueChanged<PairText>? apply;
  const AvaButton({
    super.key,
    this.seed = '',
    this.prompt = '',
    this.spoken = false,
    this.apply,
  });
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: spoken
            ? 'پاسخ گفتاری انگلیسی با آوا'
            : 'آوا • گفتار و ترجمهٔ دوطرفه',
        icon: const Icon(Icons.record_voice_over_rounded),
        onPressed: () async {
          final result = await Ava.open(
            context,
            lang: 'en',
            seed: seed,
            prompt: prompt,
            locked: spoken,
            spoken: spoken,
          );
          if (!context.mounted || result == null) return;
          if (apply != null) apply!(result);
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                duration: const Duration(seconds: 6),
                content: Text(
                  '${result.en}\n${result.fa}',
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            );
        },
      );
}
