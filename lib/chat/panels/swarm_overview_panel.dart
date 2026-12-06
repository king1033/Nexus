import 'dart:math' as math;

import 'package:bao_remote/acp.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../theme/codicons.dart';

/// A room-limited view of this conversation's roster and message board.
class SwarmOverviewPanel extends StatefulWidget {
  const SwarmOverviewPanel({
    super.key,
    required this.snapshot,
    required this.actionForWorker,
  });

  final SwarmSnapshot snapshot;
  final VoidCallback? Function(String name) actionForWorker;

  @override
  State<SwarmOverviewPanel> createState() => _SwarmOverviewPanelState();
}

class _SwarmOverviewPanelState extends State<SwarmOverviewPanel> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = widget.snapshot.title.trim();
    final border = BorderRadius.circular(8);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Material(
        color: AppColors.bubbleFill,
        shape: RoundedRectangleBorder(
          borderRadius: border,
          side: BorderSide(color: AppColors.bubbleBorder()),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: _open,
              child: InkWell(
                onTap: () => setState(() => _open = !_open),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(Codicons.organization, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.swarmOverview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        _open ? Codicons.chevronUp : Codicons.chevronDown,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_open)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: math.min(
                    240,
                    MediaQuery.sizeOf(context).height / 3,
                  ),
                ),
                child: _body(context, title),
              ),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, String title) {
    final l10n = context.l10n;
    final members = widget.snapshot.members;
    final posts = [
      for (final post in widget.snapshot.messages.reversed)
        if (!post.isBrief && post.text.trim().isNotEmpty) post,
    ];
    return CustomScrollView(
      key: const ValueKey('swarm-overview-scroll'),
      shrinkWrap: true,
      primary: false,
      slivers: [
        if (title.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
              child: Text(title, style: Theme.of(context).textTheme.titleSmall),
            ),
          ),
        SliverToBoxAdapter(child: _heading(context, l10n.swarmMembers)),
        if (members.isEmpty)
          SliverToBoxAdapter(child: _empty(l10n.swarmNoMembers))
        else
          SliverList.builder(
            itemCount: members.length,
            itemBuilder: (context, index) => _member(context, members[index]),
          ),
        SliverToBoxAdapter(child: _heading(context, l10n.swarmBoard)),
        if (posts.isEmpty)
          SliverToBoxAdapter(child: _empty(l10n.swarmNoPosts))
        else
          SliverList.builder(
            itemCount: posts.length,
            itemBuilder: (context, index) => _post(context, posts[index]),
          ),
      ],
    );
  }

  Widget _heading(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 7, 10, 3),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.labelMedium),
    ),
  );

  Widget _empty(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
    child: Text(text, style: TextStyle(color: AppColors.textMuted)),
  );

  Widget _member(BuildContext context, SwarmMember member) {
    final l10n = context.l10n;
    final status = switch (member.status) {
      SwarmMemberStatus.working => l10n.swarmWorking,
      SwarmMemberStatus.waiting => l10n.swarmWaiting,
      SwarmMemberStatus.stopped => l10n.swarmStopped,
      SwarmMemberStatus.killed => l10n.swarmTerminated,
    };
    final onTap = member.role == SwarmMemberRole.worker
        ? widget.actionForWorker(member.name)
        : null;
    final row = Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 5),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('@${member.name}'),
                if (member.currentActivity case final activity?
                    when activity.trim().isNotEmpty)
                  Text(activity, style: TextStyle(color: AppColors.textMuted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Text(status, style: TextStyle(color: AppColors.textMuted)),
            ),
          ),
          if (onTap != null) const Icon(Codicons.chevronRight, size: 16),
        ],
      ),
    );
    if (onTap != null) return InkWell(onTap: onTap, child: row);
    if (member.role == SwarmMemberRole.worker) {
      return Tooltip(message: l10n.swarmHistoryDetail, child: row);
    }
    return row;
  }

  Widget _post(BuildContext context, SwarmMessage post) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          post.channel == 'main'
              ? '@${post.agent}'
              : '@${post.agent} · #${post.channel}',
          style: Theme.of(context).textTheme.labelMedium,
        ),
        Text(post.text),
      ],
    ),
  );
}
