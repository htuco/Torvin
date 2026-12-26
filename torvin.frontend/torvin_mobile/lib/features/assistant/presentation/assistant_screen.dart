import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:torvin_core/torvin_core.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/widgets/header_action_button.dart';
import '../../../app/widgets/load_more_listener.dart';
import '../../../app/widgets/paged_list_footer.dart';
import '../data/assistant_models.dart';
import '../data/assistant_suggestions.dart';
import '../data/assistant_providers.dart';
import 'assistant_message.dart';
import 'vin_avatar.dart';
import 'vin_pose.dart';

/// Razgovor s Vinom (skica 19 iz prijave). Asistent samo objašnjava: sve akcije korisnik radi na njihovim ekranima.
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  /// Isto ograničenje kao na serveru.
  static const int maxQuestionLength = 500;

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  late List<String> _suggestions = ref.read(assistantSuggestionsProvider).next();

  final TextEditingController _question = TextEditingController();
  final ValueNotifier<Offset> _look = ValueNotifier(Offset.zero);

  /// Veliki i mali Vin su isti lik, pa pri prelasku iz praznog ekrana u razgovor nastavlja iz svoje poze.
  final GlobalKey _vinKey = GlobalKey();

  /// Poslano pitanje koje još čeka odgovor.
  String? _pending;
  String? _error;
  bool _closing = false;
  VinState _vin = VinState.hello;

  bool get _busy => _pending != null || _closing;

  @override
  void dispose() {
    _question.dispose();
    _look.dispose();
    super.dispose();
  }

  Future<void> _send([String? suggestion]) async {
    if (_busy) {
      return;
    }
    final question = (suggestion ?? _question.text).trim();
    if (question.isEmpty) {
      setState(() => _error = 'Unesite pitanje.');
      return;
    }

    // Koliko je poruka bilo prije pitanja: isto pitanje od ranije ne smije proći kao snimljeno
    final before = ref.read(chatHistoryProvider).value?.totalCount;
    FocusScope.of(context).unfocus();
    _question.clear();
    setState(() {
      _pending = question;
      _error = null;
      _vin = VinState.thinking;
    });

    ApiException? failure;
    try {
      await ref.read(assistantRepositoryProvider).ask(question);
    } on ApiException catch (error) {
      failure = error;
    }
    if (!mounted) {
      return;
    }

    // I poslije greške: kad klijent odustane od čekanja, server je odgovor možda ipak snimio
    var saved = false;
    ApiException? historyFailure;
    try {
      ref.invalidate(chatHistoryProvider);
      // Nova transakcija ili promjena statusa kartice mora biti u prikazu uz novi odgovor
      ref.invalidate(chatCardsProvider);
      ref.invalidate(chatTransactionsProvider);
      ref.invalidate(chatRecipientsProvider);
      final history = await ref.read(chatHistoryProvider.future);
      saved = before != null &&
          history.totalCount > before &&
          history.items.any((message) => message.fromUser && message.content == question);
    } on ApiException catch (error) {
      historyFailure = error;
    }
    if (!mounted) {
      return;
    }

    setState(() {
      _pending = null;
      if (failure == null || (failure.statusCode == 0 && saved)) {
        // Odgovor je snimljen, pa se pitanje ne vraća u polje: ponovno slanje bi ga udvostručilo
        _error = historyFailure == null ? null : 'Pitanje je poslano, ali se razgovor nije učitao. Otvorite ekran ponovo.';
        _vin = historyFailure == null ? VinState.answering : VinState.error;
      } else {
        _question.text = question;
        _error = failure.message;
        _vin = VinState.error;
      }
    });
  }

  void _edited(String _) {
    if (_error != null) {
      setState(() {
        _error = null;
        _vin = VinState.idle;
      });
    }
  }

  Future<void> _newConversation() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Nova konverzacija',
      message: 'Trenutni razgovor se zatvara i više se neće prikazivati.',
      confirmLabel: 'Započni novu',
      icon: LucideIcons.squarePen,
    );
    if (!confirmed || !mounted) {
      return;
    }

    setState(() => _closing = true);
    try {
      await ref.read(assistantRepositoryProvider).closeConversation();
      if (mounted) {
        ref.invalidate(chatHistoryProvider);
        setState(() {
          _error = null;
          _vin = VinState.hello;
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        showTorvinSnackBar(context, error.message, isError: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _closing = false;
          _suggestions = ref.read(assistantSuggestionsProvider).next();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final history = ref.watch(chatHistoryProvider);
    final page = history.value;
    final hasMessages = page != null && page.items.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vin'),
        actions: [
          HeaderActionButton(
            tooltip: 'Česta pitanja',
            icon: LucideIcons.circleQuestionMark,
            onPressed: () => context.push(AppRoutes.faq),
          ),
          const SizedBox(width: AppConstants.spacingSM),
          HeaderActionButton(
            tooltip: hasMessages ? 'Nova konverzacija' : 'Nema razgovora za zatvaranje',
            icon: LucideIcons.squarePen,
            onPressed: hasMessages && !_busy ? _newConversation : null,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: page != null
                ? (page.items.isEmpty && _pending == null ? _welcome(theme) : _conversation(page))
                : history.hasError
                    // Razmak docka već zauzima polje ispod, pa ga greška ne dodaje drugi put
                    ? MediaQuery.removePadding(
                        context: context,
                        removeBottom: true,
                        child: ErrorState.screen(
                          title: 'Razgovor se nije učitao',
                          message: ApiException.messageOf(history.error!),
                          onRetry: () => ref.invalidate(chatHistoryProvider),
                        ),
                      )
                    : const SkeletonList(padding: EdgeInsets.all(AppConstants.spacingLG)),
          ),
          _composer(theme),
        ],
      ),
    );
  }

  /// Prazan razgovor: veliki Vin, koji prati prst, i prijedlozi pitanja.
  Widget _welcome(ThemeData theme) {
    return LayoutBuilder(
      builder: (context, constraints) {
        void follow(Offset position) => _look.value = Offset(
              (position.dx / constraints.maxWidth * 2 - 1).clamp(-1, 1),
              (position.dy / constraints.maxHeight * 2 - 1).clamp(-1, 1),
            );
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) => follow(event.localPosition),
          onPointerMove: (event) => follow(event.localPosition),
          onPointerUp: (_) => _look.value = Offset.zero,
          child: ListView(
            padding: const EdgeInsets.all(AppConstants.spacingLG),
            children: [
              Center(child: VinAvatar(key: _vinKey, state: _vin, size: 200, look: _look)),
              Text('Zdravo, ja sam Vin.', textAlign: TextAlign.center, style: ScreenStateLayout.titleStyle(theme)),
              const SizedBox(height: AppConstants.spacingRow),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppConstants.screenStateMessageWidth),
                  child: Text(
                    'Pitajte o karticama, transakcijama ili korištenju aplikacije.',
                    textAlign: TextAlign.center,
                    style: ScreenStateLayout.messageStyle(theme),
                  ),
                ),
              ),
              const SizedBox(height: AppConstants.spacingLG),
              for (final suggestion in _suggestions)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppConstants.spacingSM),
                  child: OutlinedButton(onPressed: _busy ? null : () => _send(suggestion), child: Text(suggestion)),
                ),
            ],
          ),
        );
      },
    );
  }

  /// Vin u traci, a ispod poruke. Lista je obrnuta, pa je najnovija poruka na dnu, a starije stižu skrolom nagore.
  Widget _conversation(PagedList<ChatMessage> page) {
    final pending = _pending;
    return Column(
      children: [
        VinAvatar(key: _vinKey, state: _vin, size: 72),
        Expanded(
          child: LoadMoreListener(
            onLoadMore: () => ref.read(chatHistoryProvider.notifier).loadMore(),
            child: ListView(
              reverse: true,
              padding: const EdgeInsets.fromLTRB(
                AppConstants.spacingLG,
                0,
                AppConstants.spacingLG,
                AppConstants.spacingMD,
              ),
              children: [
                if (pending != null) ...[
                  const TypingBubble(),
                  AssistantMessage.user(pending),
                ],
                for (final message in page.items)
                  message.fromUser
                      ? AssistantMessage.user(message.content)
                      : AssistantMessage.vin(message.content, sources: message.sources),
                PagedListFooter(
                  page: page,
                  title: 'Starije poruke se nisu učitale',
                  onRetry: () => ref.read(chatHistoryProvider.notifier).loadMore(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _composer(ThemeData theme) {
    // Dock (a s otvorenom tastaturom i ona) pokriva dno taba, pa polje stoji iznad njega
    final bottom = MediaQuery.paddingOf(context).bottom;
    final scheme = theme.colorScheme;
    final error = _error;
    final inputTheme = theme.inputDecorationTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppConstants.spacingLG,
        AppConstants.spacingSM,
        AppConstants.spacingLG,
        AppConstants.spacingSM + bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _question,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: AssistantScreen.maxQuestionLength,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  style: theme.textTheme.bodyLarge,
                  onSubmitted: (_) => _send(),
                  onChanged: _edited,
                  decoration: InputDecoration(
                    hintText: 'Upišite pitanje…',
                    counterText: '',
                    // Tema drži polje na tačno 48, a ovo raste s tekstom
                    constraints: const BoxConstraints(minHeight: AppConstants.buttonHeight),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppConstants.spacingMD,
                      vertical: AppConstants.spacingRow,
                    ),
                    enabledBorder: error != null ? inputTheme.errorBorder : null,
                    focusedBorder: error != null ? inputTheme.focusedErrorBorder : null,
                  ),
                ),
              ),
              const SizedBox(width: AppConstants.spacingSM),
              IconButton.filled(
                tooltip: _busy ? 'Sačekajte odgovor' : 'Pošalji',
                // Tema daje ikonama providnu podlogu, pa se boje primarnog dugmeta zadaju ovdje
                style: IconButton.styleFrom(
                  fixedSize: const Size.square(AppConstants.buttonHeight),
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  disabledBackgroundColor: scheme.surfaceContainerHigh,
                  disabledForegroundColor: scheme.onSurfaceVariant,
                  overlayColor: Colors.transparent,
                  side: _busy ? BorderSide(color: scheme.outline) : null,
                ),
                icon: const Icon(LucideIcons.arrowUp),
                onPressed: _busy ? null : _send,
              ),
            ],
          ),
          FieldNote(error: error),
          const SizedBox(height: AppConstants.spacingXS),
          Text(
            'Asistent ne daje finansijske savjete',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
