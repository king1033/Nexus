import 'chat_models.dart';

/// What a fold holds.
enum StepFoldKind {
  /// A run of quick steps: thoughts, reads, searches, commands.
  steps,

  /// A finished turn's work, all before its answer.
  work,
}

/// Items [start] to [end] (exclusive) of a history, shown as one line that
/// opens to them.
class StepFold {
  const StepFold(
    this.kind,
    this.start,
    this.end, {
    this.worked,
    this.stopped = false,
  });

  final StepFoldKind kind;
  final int start;
  final int end;

  /// How long the turn worked, for [StepFoldKind.work].
  final Duration? worked;

  /// The user stopped the turn, for [StepFoldKind.work].
  final bool stopped;

  /// The same for as long as the fold stands: a run of steps grows at its
  /// end, never its start.
  (StepFoldKind, int) get key => (kind, start);
}

/// What one row of the history shows: the line of each fold it begins,
/// and its own item unless a closed fold hides it.
typedef StepRow = ({StepFold? work, StepFold? steps, bool item});

/// How a history folds: each run of at least two quick steps into one line
/// ("Read 3 files, ran 2 commands"), and each finished turn's work into
/// one line before its answer ("Worked for 4m 32s"). Edits, subagents and
/// the agent's words stand apart: they break a run. A plan's card is never
/// folded.
///
/// Thoughts one after another, nothing between them, show as one (see
/// [mergeThoughts]): its row is the first's, the others show nothing.
class StepFolds {
  StepFolds._(
    this._steps,
    this._work,
    this._liveEnd,
    this._turnEnds,
    this._continuedReplies,
    this._items,
    this._thoughtRuns,
    this._thoughtOf,
    this._latestTodos,
    this._supersededTodos,
  );

  /// Nothing folded.
  static final none = StepFolds._(
    const [],
    const [],
    null,
    const {},
    const {},
    const [],
    const {},
    const [],
    const {},
    const {},
  );

  /// Folds the [count] items given by [itemAt]. While [live], the last turn
  /// is under way: it does not fold yet.
  factory StepFolds.of(
    int count,
    ChatItem Function(int index) itemAt, {
    required bool live,
  }) {
    final items = [for (var i = 0; i < count; i++) itemAt(i)];
    final steps = List<StepFold?>.filled(count, null);
    final work = List<StepFold?>.filled(count, null);
    final turnEnds = <int, int>{};
    final continuedReplies = <int>{};
    final thoughtRuns = <int, int>{};
    final thoughtOf = List<int?>.filled(count, null);
    final latestTodos = <int>{};
    final supersededTodos = <int>{};

    final prompts = [
      for (var i = 0; i < count; i++)
        if (items[i]
            case UserMessageItem(queued: false, :final fromAgent, :final worked)
            when fromAgent == null || worked != null)
          i,
    ];

    // Within each turn (and before the first prompt, if any), only the latest
    // todo-list call renders as the floating task card; earlier todo snapshots
    // in the same turn are superseded and hidden so repeated TodoWrite calls
    // never clutter the conversation.
    void partitionTodos(int start, int end) {
      int? latest;
      for (var i = start; i < end; i++) {
        if (!hasTodoList(items[i])) continue;
        if (latest != null) supersededTodos.add(latest);
        latest = i;
      }
      if (latest != null) latestTodos.add(latest);
    }

    if (prompts.isEmpty) {
      partitionTodos(0, count);
    } else {
      if (prompts.first > 0) partitionTodos(0, prompts.first);
      for (var t = 0; t < prompts.length; t++) {
        final start = prompts[t] + 1;
        final end = t + 1 < prompts.length ? prompts[t + 1] : count;
        partitionTodos(start, end);
      }
    }

    for (var start = 0; start < count;) {
      if (items[start] is! ThinkingItem) {
        start++;
        continue;
      }
      var end = start + 1;
      while (end < count && items[end] is ThinkingItem) {
        end++;
      }
      if (end - start >= 2) {
        thoughtRuns[start] = end;
        thoughtOf.fillRange(start + 1, end, start);
      }
      start = end;
    }

    for (var start = 0; start < count;) {
      if (!isQuickStep(items[start])) {
        start++;
        continue;
      }
      var end = start;
      var actions = 0;
      while (end < count && isQuickStep(items[end])) {
        if (items[end] is! ThinkingItem) actions++;
        end++;
      }
      if (actions >= 2) {
        final fold = StepFold(StepFoldKind.steps, start, end);
        steps.fillRange(start, end, fold);
      }
      start = end;
    }

    for (var t = 0; t < prompts.length; t++) {
      final prompt = prompts[t];
      final message = items[prompt] as UserMessageItem;
      final worked = message.worked;
      if (worked == null) continue;
      var last = t + 1 < prompts.length ? prompts[t + 1] - 1 : count - 1;
      var bounded = false;
      for (var i = prompt + 1; i <= last; i++) {
        switch (items[i]) {
          case AssistantTextItem(unprompted: true):
            // Legacy prompts may lack a final reply marker. Keep the
            // following reply's prose out of the prompt-owned footer.
            last = i - 1;
            while (last > prompt &&
                (items[last] is AssistantTextItem ||
                    items[last] is ThinkingItem)) {
              last--;
            }
            bounded = true;
          case AssistantTextItem(finalReply: true):
            last = i;
            // Consecutive prose separated only by thoughts is still this
            // reply. A separately marked follow-up has its own footer.
            var lastFinal = i;
            for (var j = i + 1; j < count; j++) {
              final next = items[j];
              if (next is ThinkingItem) continue;
              if (next is! AssistantTextItem) break;
              if (next.unprompted) {
                // Only the last row of a follow-up may bear its marker.
                last = lastFinal;
                break;
              }
              if (next.finalReply) lastFinal = j;
              last = j;
            }
            for (var j = i; j < last; j++) {
              if (items[j] case AssistantTextItem(finalReply: true)) {
                continuedReplies.add(j);
              }
            }
            bounded = true;
          default:
            continue;
        }
        break;
      }
      // A later unprompted turn may still be live after a finished prompt.
      if (!bounded && live && t == prompts.length - 1) break;
      while (last > prompt &&
          (items[last] is UserMessageItem ||
              _isCompactionDivider(items[last]))) {
        last--;
      }
      // Ending in thoughts, it ends at the row they show in.
      if (last > prompt) turnEnds[thoughtOf[last] ?? last] = prompt;
      if (last <= prompt) continue;
      // The answer: the words after its last step, thoughts among them.
      // Stopped with none, all of it folds but what was said of why (an
      // error); ended so on its own, it shows as it is.
      var answer = last + 1;
      if (items[last] case final AssistantTextItem tail) {
        for (var i = last; i > prompt; i--) {
          if (items[i] case final AssistantTextItem text) {
            // An earlier intermediate message whose finalReply was cleared
            // (e.g. before a background task_notification) stays folded.
            if (tail.finalReply && !text.finalReply) break;
            answer = i;
          } else if (items[i] is! ThinkingItem) {
            break;
          }
        }
      } else if (message.stopped) {
        while (answer - 1 > prompt && items[answer - 1] is NoticeItem) {
          answer--;
        }
      } else {
        continue;
      }
      // Keep a plan and unsolicited teammate posts visible. Only fold the
      // work that followed the last of these boundaries.
      var start = prompt + 1;
      for (var i = answer - 1; i > prompt; i--) {
        if (items[i]
            case PlanItem() ||
                UserMessageItem(fromAgent: final String _, worked: null)) {
          start = i + 1;
          break;
        }
      }
      final hasWork = items
          .sublist(start, answer)
          .any((item) => !standsOutOfWork(item));
      if (!hasWork) continue;
      final fold = StepFold(
        StepFoldKind.work,
        start,
        answer,
        worked: worked,
        stopped: message.stopped,
      );
      work.fillRange(start, answer, fold);
    }

    var liveEnd = count;
    if (count > 0 && items[count - 1] is LiveStatusItem) liveEnd--;
    return StepFolds._(
      steps,
      work,
      live ? liveEnd : null,
      turnEnds,
      continuedReplies,
      items,
      thoughtRuns,
      thoughtOf,
      latestTodos,
      supersededTodos,
    );
  }

  final List<StepFold?> _steps;
  final List<StepFold?> _work;
  final List<ChatItem> _items;

  /// Where each run of thoughts shown as one ends, by where it starts.
  final Map<int, int> _thoughtRuns;

  /// For each thought shown in an earlier one's row, where that run starts.
  final List<int?> _thoughtOf;

  /// Indices of the latest todo-list call in each turn: shown as the expanded
  /// task card while earlier todo snapshots in the same turn are hidden.
  final Set<int> _latestTodos;

  /// Indices of earlier todo-list calls superseded by a newer one in the same
  /// turn: hidden from the chat stream so repeated TodoWrite calls do not stack.
  final Set<int> _supersededTodos;

  /// Whether row [index] is the latest todo-list call of its turn.
  bool isLatestTodo(int index) => _latestTodos.contains(index);

  /// Whether row [index] is an earlier todo-list call superseded by a newer one
  /// in the same turn.
  bool isSupersededTodo(int index) => _supersededTodos.contains(index);

  /// The runs of thoughts as one, as asked for.
  final Map<int, ThinkingItem> _merged = {};

  /// What row [index] shows of [item], the item there: the thoughts of the
  /// run it starts as one, else [item] itself.
  ChatItem shownAt(int index, ChatItem item) {
    final end = _thoughtRuns[index];
    if (end == null) return item;
    return _merged[index] ??= mergeThoughts([
      for (var i = index; i < end; i++) _items[i] as ThinkingItem,
    ]);
  }

  /// Whether item [index] is a thought shown in an earlier one's row.
  bool _mergedAway(int index) =>
      index < _thoughtOf.length && _thoughtOf[index] != null;

  /// The last item row [index] shows: of a run of thoughts it starts, the
  /// run's last.
  int _rowEnd(int index) => switch (_thoughtRuns[index]) {
    final end? => end - 1,
    null => index,
  };

  /// For the last item of each finished turn timed, its prompt's index.
  final Map<int, int> _turnEnds;

  /// The prompt of the finished turn item [index] ends, if it ends one.
  int? turnEndingAt(int index) => _turnEnds[index];

  final Set<int> _continuedReplies;

  /// A reply's final marker is followed by more prose in the same answer.
  bool replyContinuesAt(int index) => _continuedReplies.contains(index);

  /// Where the live turn's items end (before its status row); null when
  /// no turn is under way.
  final int? _liveEnd;

  /// The run of steps item [index] is in, if folded.
  StepFold? stepsAt(int index) => index < _steps.length ? _steps[index] : null;

  /// The turn's work item [index] is in, if folded.
  StepFold? workAt(int index) => index < _work.length ? _work[index] : null;

  /// What row [index] (holding [item]) shows, with the folds [isOpen]
  /// says are open.
  StepRow rowAt(int index, ChatItem item, bool Function(StepFold) isOpen) {
    final work = workAt(index);
    final workLine = work?.start == index ? work : null;
    if (work != null && !isOpen(work)) {
      // Pictures made stand out of it, as the answer would show them.
      return (work: workLine, steps: null, item: standsOutOfWork(item));
    }
    final own = !_mergedAway(index);
    final steps = stepsAt(index);
    if (steps == null) return (work: workLine, steps: null, item: own);
    final stepsLine = steps.start == index ? steps : null;
    // Closed, a run still under way shows its last step as it goes.
    final shown =
        own &&
        (isOpen(steps) ||
            (_rowEnd(index) == steps.end - 1 &&
                steps.end == _liveEnd &&
                isUnderWay(shownAt(index, item))));
    return (work: workLine, steps: stepsLine, item: shown);
  }
}

/// Whether [item] is a non-failed todo call that carries a full todo list
/// (`TodoWrite` or `TaskList` with parsed items).
bool hasTodoList(ChatItem item) {
  if (item is! ToolCallItem ||
      item.kind != ToolKind.todo ||
      item.status == ToolStatus.failed) {
    return false;
  }
  return switch (item.tool) {
    'TodoWrite' => switch (item.input['todos']) {
      final List todos => todos.any((e) => e is Map),
      _ => false,
    },
    'TaskList' => _taskLinePattern.hasMatch(item.output ?? ''),
    _ => false,
  };
}

final _taskLinePattern = RegExp(r'^#\S+ \[\w+\] .+', multiLine: true);

/// Whether [item] is a quick step, folded with others like it: a thought,
/// or a tool call that only looks around or runs something. Not an edit
/// (shown on its own), a subagent, a message to another agent, a question
/// to the user (with what they answered), a goal proposed, pictures made,
/// a todo list snapshot (shown as a card or milestone), a refused call, nor
/// a command left running in the background.
bool isQuickStep(ChatItem item) => switch (item) {
  ThinkingItem() => true,
  ToolCallItem(:final kind, :final status) =>
    status != ToolStatus.denied &&
        !hasTodoList(item) &&
        switch (kind) {
          ToolKind.edit ||
          ToolKind.agent ||
          ToolKind.message ||
          ToolKind.question ||
          ToolKind.goal ||
          ToolKind.image => false,
          _ => true,
        },
  TerminalItem(:final background) => !background,
  _ => false,
};

bool _isCompactionDivider(ChatItem item) =>
    item is NoticeItem && item.kind == NoticeKind.compaction;

/// Whether [item] shows though its turn's work is folded: a compaction
/// divider, pictures an image model made, or questions the user answered.
bool standsOutOfWork(ChatItem item) => switch (item) {
  NoticeItem(kind: NoticeKind.compaction) => true,
  ToolCallItem(
    kind: ToolKind.image,
    :final status,
    :final images,
    :final imageFiles,
  ) =>
    status == ToolStatus.succeeded &&
        (images.isNotEmpty || imageFiles.isNotEmpty),
  ToolCallItem(kind: ToolKind.question, :final status) =>
    status == ToolStatus.succeeded,
  _ => false,
};

/// Whether [item] is still going: a thought streaming, a call or command
/// running.
bool isUnderWay(ChatItem item) => switch (item) {
  ThinkingItem(:final streaming) => streaming,
  ToolCallItem(:final status) => status == ToolStatus.running,
  TerminalItem(:final status, :final background) =>
    status == CommandStatus.running && !background,
  _ => false,
};

/// [thoughts], one after another, as one: their words a blank line apart,
/// their times added up. A model may think in many parts in one reply
/// (each kept apart, to be sent back as it was), most without words: one
/// thought to the user, as long as they all took. Still streaming while
/// one of them is, its time counting on from where the others' ends.
ThinkingItem mergeThoughts(List<ThinkingItem> thoughts) {
  final took = thoughts.fold(0, (sum, thought) => sum + (thought.seconds ?? 0));
  final streaming = thoughts.where((thought) => thought.streaming).lastOrNull;
  return ThinkingItem(
    text: [
      for (final thought in thoughts)
        if (thought.text.trim() case final text when text.isNotEmpty) text,
    ].join('\n\n'),
    tokens: thoughts.fold(0, (sum, thought) => sum + thought.tokens),
    seconds: streaming == null ? took : null,
    startedAt: streaming?.startedAt?.subtract(Duration(seconds: took)),
  );
}

/// What a quick step did, as a run's line counts it.
enum StepAction { read, search, list, fetch, run, browse, use }

/// The steps of a run, counted by what they did.
class StepTally {
  StepTally(Iterable<ChatItem> items) {
    for (final item in items) {
      final action = switch (item) {
        ToolCallItem(:final kind) => switch (kind) {
          ToolKind.read => StepAction.read,
          ToolKind.grep || ToolKind.search => StepAction.search,
          ToolKind.listDir => StepAction.list,
          ToolKind.web => StepAction.fetch,
          ToolKind.command => StepAction.run,
          ToolKind.browser => StepAction.browse,
          _ => StepAction.use,
        },
        TerminalItem(:final command) => commandAction(command),
        _ => null,
      };
      if (action != null) counts[action] = (counts[action] ?? 0) + 1;
      if (item case ThinkingItem(:final seconds?)) thought += seconds;
    }
  }

  /// By action, in the order the line says them.
  final Map<StepAction, int> counts = {};

  /// Seconds spent thinking, all thoughts together.
  int thought = 0;
}

/// What a shell command does, as far as its words tell: one that only
/// prints files reads, one that looks for something searches. Anything
/// else (chained, redirected, editing in place) runs.
StepAction commandAction(String command) {
  var line = command.trim();
  // Where it runs says nothing of what it does.
  line = line.replaceFirst(RegExp(r'^cd\s+[^;&|]+&&\s*'), '');
  // Nor does where its errors go.
  line = line.replaceAll(RegExp(r'\s2>(&1|/dev/null)'), '');
  if (line.contains(RegExp(r'[\n;>]|&&|\|\|'))) return StepAction.run;
  final words = line.split('|').first.trim().split(RegExp(r'\s+'));
  return switch (words.first) {
    'cat' || 'head' || 'tail' || 'nl' || 'bat' || 'less' => StepAction.read,
    'sed' when words.contains('-n') && !words.any((w) => w.startsWith('-i')) =>
      StepAction.read,
    'grep' || 'egrep' || 'rg' || 'ag' || 'find' || 'fd' => StepAction.search,
    'ls' || 'tree' => StepAction.list,
    _ => StepAction.run,
  };
}
