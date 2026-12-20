import 'package:flutter/material.dart';

import '../services/security_service.dart';
import '../theme/app_theme.dart';

enum PinScreenMode { unlock, setup }

/// 4 haneli PIN kilit ekranı (açılış kilidi ve yeni PIN belirleme için ortak bileşen)
class PinLockScreen extends StatefulWidget {
  final PinScreenMode mode;
  final VoidCallback? onUnlocked;
  final ValueChanged<String>? onPinCreated;

  const PinLockScreen({
    super.key,
    required this.mode,
    this.onUnlocked,
    this.onPinCreated,
  });

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  String _input = '';
  String? _firstPin; // Setup modunda onay adımı için
  String? _error;

  void _onDigit(String digit) {
    if (_input.length >= 4) return;
    setState(() {
      _input += digit;
      _error = null;
    });

    if (_input.length == 4) {
      Future.delayed(const Duration(milliseconds: 120), _handleComplete);
    }
  }

  void _onBackspace() {
    if (_input.isEmpty) return;
    setState(() {
      _input = _input.substring(0, _input.length - 1);
      _error = null;
    });
  }

  void _handleComplete() {
    if (!mounted) return;
    if (widget.mode == PinScreenMode.unlock) {
      if (SecurityManager().verifyPin(_input)) {
        widget.onUnlocked?.call();
      } else {
        setState(() {
          _error = 'Hatalı PIN, tekrar deneyin';
          _input = '';
        });
      }
      return;
    }

    // Setup mode
    if (_firstPin == null) {
      setState(() {
        _firstPin = _input;
        _input = '';
      });
    } else {
      if (_firstPin == _input) {
        widget.onPinCreated?.call(_input);
      } else {
        setState(() {
          _error = 'PIN eşleşmedi, baştan girin';
          _firstPin = null;
          _input = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = widget.mode == PinScreenMode.unlock
        ? 'Cüzdan Kilitli'
        : (_firstPin == null ? 'Yeni 4 Haneli PIN Belirle' : 'PIN\'i Tekrar Girin');
    final subtitle = widget.mode == PinScreenMode.unlock
        ? 'Devam etmek için 4 haneli PIN kodunuzu girin'
        : (_firstPin == null
            ? 'Uygulama açılışında sorulacak 4 rakam seçin'
            : 'Doğrulamak için aynı 4 rakamı tekrar girin');

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: widget.mode == PinScreenMode.setup
          ? AppBar(title: const Text('Uygulama Kilidi'))
          : null,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lock_outline_rounded,
                  size: 34,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (i) {
                  final filled = i < _input.length;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled
                          ? theme.colorScheme.primary
                          : theme.colorScheme.surfaceContainerHighest,
                      border: Border.all(
                        color: _error != null
                            ? FinansAppColors.expenseRed
                            : (filled ? theme.colorScheme.primary : theme.dividerColor),
                        width: 2,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 22,
                child: _error != null
                    ? Text(
                        _error!,
                        style: const TextStyle(
                          color: FinansAppColors.expenseRed,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      )
                    : null,
              ),
              const Spacer(),
              _buildKeypad(theme),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKeypad(ThemeData theme) {
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', 'back'],
    ];

    return Column(
      children: rows.map((row) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: row.map((key) {
              if (key.isEmpty) {
                return const SizedBox(width: 74, height: 64);
              }
              if (key == 'back') {
                return SizedBox(
                  width: 74,
                  height: 64,
                  child: IconButton(
                    onPressed: _onBackspace,
                    icon: const Icon(Icons.backspace_outlined, size: 26),
                  ),
                );
              }
              return SizedBox(
                width: 74,
                height: 64,
                child: Material(
                  color: theme.colorScheme.surface,
                  shape: CircleBorder(side: BorderSide(color: theme.dividerColor)),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _onDigit(key),
                    child: Center(
                      child: Text(
                        key,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: kTabularFigures,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }
}
