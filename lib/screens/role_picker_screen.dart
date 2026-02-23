import 'package:flutter/material.dart';

import '../widgets/demo_banner.dart';
import '../widgets/theme_toggle_button.dart';

class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key, required this.onRoleSelected});

  final ValueChanged<String> onRoleSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('MedFinder'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: ThemeToggleButton(),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = constraints.maxWidth >= 900;
          final horizontalPadding = isDesktop ? 48.0 : 20.0;
          final titleStyle = isDesktop
              ? theme.textTheme.headlineSmall
              : theme.textTheme.titleLarge;

          return DemoBanner(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    24,
                    horizontalPadding,
                    32,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Choisissez votre rôle',
                        style: titleStyle?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Médecin: comparer les prix et la disponibilité. Parapharmacie: mettre à jour le stock pour plus de visibilité.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: () => onRoleSelected('doctor'),
                        child: const Text('Doctor'),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => onRoleSelected('pharmacy'),
                        child: const Text('Parapharmacy'),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Connexion requise pour les parapharmacies',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
