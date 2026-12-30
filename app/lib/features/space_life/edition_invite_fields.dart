import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lumina/core/i18n/gen/app_localizations.dart';
import 'package:lumina/core/theme/lumina_tokens.dart';
import 'package:lumina/domain/models/space_edition.dart';

/// Campos do formulário «Gerar convite» da Edição Especial Lumina AVA.
///
/// Contém o nome, o email e a pré-visualização do código.
class EditionInviteFields extends StatelessWidget {
  const EditionInviteFields({
    super.key,
    required this.edition,
    required this.nameController,
    required this.emailController,
    required this.busy,
    required this.onChanged,
    required this.onSubmitted,
  });

  final SpaceEdition edition;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final bool busy;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final preview = previewEditionCode(edition, nameController.text);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: LuminaSpacing.md,
      children: [
        Semantics(
          header: true,
          child: Text(t.editionInviteTitle, style: text.titleMedium),
        ),
        Text(t.editionInviteHint),
        TextFormField(
          key: const Key('edition-name'),
          controller: nameController,
          enabled: !busy,
          maxLength: maxEditionInviteNameLength,
          // Não corta o nome antes de retirar os espaços das pontas, como no servidor.
          maxLengthEnforcement: MaxLengthEnforcement.none,
          buildCounter:
              (
                context, {
                required int currentLength,
                required bool isFocused,
                required int? maxLength,
              }) {
                final length = editionInviteNameRuneLength(nameController.text);
                final remaining = (maxEditionInviteNameLength - length).clamp(
                  0,
                  maxEditionInviteNameLength,
                );
                return Semantics(
                  label: MaterialLocalizations.of(context)
                      .remainingTextFieldCharacterCount(remaining),
                  excludeSemantics: true,
                  child: Text(
                    '$length/$maxEditionInviteNameLength',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: length > maxEditionInviteNameLength
                          ? Theme.of(context).colorScheme.error
                          : null,
                    ),
                  ),
                );
              },
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: t.editionInviteName),
          onChanged: (_) => onChanged(),
          validator: (value) {
            if (editionInviteNameRuneLength(value ?? '') >
                maxEditionInviteNameLength) {
              return t.accountNameLength;
            }
            if (previewEditionCode(edition, value ?? '') == null) {
              // O ARB está reservado: corrige aqui o limite antigo desta mensagem.
              return t.editionInviteNameInvalid.replaceAll(
                '40',
                '$maxEditionInviteNameLength',
              );
            }
            return null;
          },
        ),
        TextFormField(
          key: const Key('edition-email'),
          controller: emailController,
          enabled: !busy,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: InputDecoration(labelText: t.editionInviteEmail),
          onFieldSubmitted: (_) => onSubmitted(),
          validator: (value) => isEditionInviteEmailValid(value ?? '')
              ? null
              : t.authEmailInvalid,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(t.editionInvitePreview, style: text.titleSmall),
            Text(
              preview ?? t.editionInvitePreviewEmpty,
              key: const Key('edition-preview'),
              style: preview == null ? null : text.titleLarge,
            ),
            Text(t.editionInvitePreviewHint, style: text.bodySmall),
          ],
        ),
      ],
    );
  }
}
