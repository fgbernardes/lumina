import 'avatar_defaults.dart';
import 'avatar_recipe.dart';

/// Limites da migração 0049.
const kMaxChildProfiles = 10;
const kMaxProfileNameLength = 40;
const kMaxChildTaskLength = 120;

/// Por fazer, feita e confirmada por um adulto. Os nomes são os da base de
/// dados.
enum ChildTaskStatus { todo, done, confirmed }

class ChildTask {
  const ChildTask({
    required this.id,
    required this.title,
    this.status = ChildTaskStatus.todo,
  });

  final String id;
  final String title;
  final ChildTaskStatus status;
}

/// Uma criança sem conta. Só tem nome, avatar e tarefas simples: não há email,
/// idade, pontos, compras nem despesas.
class ChildProfile {
  const ChildProfile({
    required this.id,
    required this.name,
    this.recipe,
    this.tasks = const [],
  });

  final String id;
  final String name;

  /// Nula enquanto ninguém o desenhar.
  final PersonAvatarRecipe? recipe;
  final List<ChildTask> tasks;

  PersonAvatarRecipe get look {
    if (recipe case final drawn?) return drawn;
    final base = defaultPersonAvatar(id);
    // De origem, uma criança não sai de cabelo grisalho nem branco.
    final aged = const {
      'cabelo-grisalho',
      'cabelo-branco',
    }.contains(base.colors.hair);
    return base.copyWith(
      ageBand: AvatarAgeBand.crianca,
      colors: aged ? base.colors.copyWith(hair: 'cabelo-castanho') : null,
    );
  }
}
