part of 'home_page.dart';

extension _HomePageTabStrip on _SharedHomePageState {
  Future<void> _openDefaultFolderInNewTab() async {
    final state = widget.state;
    if (!state.isFolderTab) {
      return;
    }
    final target = Directory(_defaultFolderPath).existsSync()
        ? _defaultFolderPath
        : state.userHomePath;
    await _openFolderInNewTab(target);
  }

  Future<void> _openDefaultFolderInTabRightOf(int tabIndex) async {
    final state = widget.state;
    final target = Directory(_defaultFolderPath).existsSync()
        ? _defaultFolderPath
        : state.userHomePath;
    final ok = await state.openFolderInTabRightOf(tabIndex, target);
    if (!ok) {
      _showSnack(widget.text.invalidPath);
    }
  }

  Future<void> _showTabStripBlankContextMenu(TapDownDetails details) async {
    final state = widget.state;
    final t = widget.text;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        details.globalPosition.dx,
        details.globalPosition.dy,
        details.globalPosition.dx,
        details.globalPosition.dy,
      ),
      items: [
        _menuItem('newTab', t.newTab, enabled: state.isFolderTab),
        _menuItem(
          'reopenClosedTab',
          t.reopenClosedTab,
          enabled: state.canReopenClosedTab,
        ),
      ],
    );
    if (action == 'newTab') {
      await _openDefaultFolderInNewTab();
    } else if (action == 'reopenClosedTab') {
      await state.reopenClosedTab();
    }
  }

  Future<void> _showTabContextMenu(
    TapDownDetails details, {
    required int tabIndex,
  }) async {
    final state = widget.state;
    if (tabIndex < 0 || tabIndex >= state.tabs.length) {
      return;
    }
    final t = widget.text;
    final tab = state.tabs[tabIndex];
    final isFolderTab = tab.kind == ExplorerTabKind.folder;
    final canClose = state.tabs.length > 1;
    final canCloseRight = tabIndex < state.tabs.length - 1;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        details.globalPosition.dx,
        details.globalPosition.dy,
        details.globalPosition.dx,
        details.globalPosition.dy,
      ),
      items: [
        _menuItem('newTabRight', t.newTabToRight),
        _menuItem('favorite', t.addFavorite, enabled: isFolderTab),
        const PopupMenuDivider(height: 8),
        _menuItem('close', t.close, enabled: canClose),
        _menuItem('closeOthers', t.closeOtherTabs, enabled: canClose),
        _menuItem('closeRight', t.closeTabsToTheRight, enabled: canCloseRight),
      ],
    );
    if (action == null) {
      return;
    }

    switch (action) {
      case 'newTabRight':
        if (isFolderTab) {
          final ok = await state.openFolderInTabRightOf(
            tabIndex,
            tab.currentPath,
          );
          if (!ok) {
            _showSnack(widget.text.invalidPath);
          }
        } else {
          await _openDefaultFolderInTabRightOf(tabIndex);
        }
        break;
      case 'favorite':
        if (isFolderTab) {
          _addFavoriteFolder(tab.currentPath);
        }
        break;
      case 'close':
        state.closeTab(tabIndex);
        break;
      case 'closeOthers':
        state.closeOtherTabs(tabIndex);
        break;
      case 'closeRight':
        state.closeTabsToRight(tabIndex);
        break;
      default:
        break;
    }
  }

  List<int> _visibleTabIndicesForWidth({
    required double availableWidth,
    required List<double> tabWidths,
    required int activeIndex,
  }) {
    final count = tabWidths.length;
    if (count == 0 || availableWidth <= 0) {
      return const <int>[];
    }
    final safeActive = activeIndex.clamp(0, count - 1);
    if (tabWidths[safeActive] > availableWidth) {
      return <int>[safeActive];
    }

    final totalWidth = tabWidths.fold<double>(0, (sum, width) => sum + width);
    if (totalWidth <= availableWidth) {
      return List<int>.generate(count, (index) => index);
    }

    var bestStart = safeActive;
    var bestEnd = safeActive;
    var start = 0;
    var widthSum = 0.0;
    for (var end = 0; end < count; end += 1) {
      widthSum += tabWidths[end];
      while (widthSum > availableWidth && start <= end) {
        widthSum -= tabWidths[start];
        start += 1;
      }
      if (start > safeActive) {
        break;
      }
      if (end >= safeActive) {
        final rangeCount = end - start + 1;
        final bestCount = bestEnd - bestStart + 1;
        if (rangeCount > bestCount) {
          bestStart = start;
          bestEnd = end;
        }
      }
    }

    return List<int>.generate(bestEnd - bestStart + 1, (i) => bestStart + i);
  }

  Widget _buildTabActionButton({
    required IconData icon,
    required String tooltip,
    required BlueBizColors colors,
    required VoidCallback? onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: SizedBox(
          width: _tabActionButtonWidth,
          height: _tabItemHeight,
          child: Center(child: Icon(icon, size: 16, color: colors.normalText)),
        ),
      ),
    );
  }

  Widget _buildVerticalResizer({
    required ValueChanged<double> onDrag,
    required BlueBizColors colors,
    VoidCallback? onDragEnd,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (details) => onDrag(details.delta.dx),
        onHorizontalDragEnd: (_) => onDragEnd?.call(),
        onHorizontalDragCancel: () => onDragEnd?.call(),
        child: Container(width: 1, color: colors.divider.withAlpha(160)),
      ),
    );
  }

  Widget _buildHorizontalResizer({
    required ValueChanged<double> onDrag,
    required BlueBizColors colors,
    VoidCallback? onDragEnd,
  }) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeRow,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: (details) => onDrag(details.delta.dy),
        onVerticalDragEnd: (_) => onDragEnd?.call(),
        onVerticalDragCancel: () => onDragEnd?.call(),
        child: Container(height: 1, color: colors.divider.withAlpha(160)),
      ),
    );
  }

  Widget _buildTabStrip(BuildContext context, BlueBizColors colors) {
    final isMac = Platform.isMacOS;
    final state = widget.state;
    return Container(
      height: _tabStripHeight,
      padding: EdgeInsets.only(left: isMac ? 78 : 10, right: 8, top: 2),
      decoration: BoxDecoration(
        color: colors.chromeTop.withAlpha(240),
        border: Border(bottom: BorderSide(color: colors.divider)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidths = List<double>.filled(
            state.tabs.length,
            _tabWidth + _tabGap,
          );
          final visibleWithoutOverflow = _visibleTabIndicesForWidth(
            availableWidth: constraints.maxWidth - _tabActionButtonWidth,
            tabWidths: tabWidths,
            activeIndex: state.activeTabIndex,
          );
          final needsOverflow =
              visibleWithoutOverflow.length < state.tabs.length;
          final trailingButtonsWidth = needsOverflow
              ? (_tabActionButtonWidth * 2 + _tabGap)
              : 0.0;
          final visibleIndices = _visibleTabIndicesForWidth(
            availableWidth: constraints.maxWidth - trailingButtonsWidth,
            tabWidths: tabWidths,
            activeIndex: state.activeTabIndex,
          );
          final visibleSet = visibleIndices.toSet();
          final overflowIndices = List<int>.generate(
            state.tabs.length,
            (index) => index,
          ).where((index) => !visibleSet.contains(index)).toList();
          final showInlineNewButton = overflowIndices.isEmpty;
          final tabsAreaWidth = constraints.maxWidth - trailingButtonsWidth;

          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SizedBox(
                width: tabsAreaWidth.clamp(0, constraints.maxWidth),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final index in visibleIndices)
                      Padding(
                        padding: EdgeInsets.only(right: _tabGap),
                        child: _buildExplorerTab(
                          tabIndex: index,
                          colors: colors,
                        ),
                      ),
                    if (showInlineNewButton)
                      _buildTabActionButton(
                        icon: Icons.add,
                        tooltip: widget.text.newTab,
                        colors: colors,
                        onPressed: _openDefaultFolderInNewTab,
                      ),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onSecondaryTapDown: _showTabStripBlankContextMenu,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ],
                ),
              ),
              if (overflowIndices.isNotEmpty) ...[
                PopupMenuButton<int>(
                  tooltip: widget.text.moreTabs,
                  onSelected: (tabIndex) {
                    state.selectTab(tabIndex);
                    state.loadEntriesForActiveTab();
                  },
                  itemBuilder: (context) => overflowIndices
                      .map(
                        (tabIndex) => PopupMenuItem<int>(
                          value: tabIndex,
                          height: _menuItemHeight,
                          child: Row(
                            children: [
                              Icon(
                                state.tabs[tabIndex].kind ==
                                        ExplorerTabKind.settings
                                    ? Icons.settings_outlined
                                    : CupertinoIcons.folder,
                                size: 12,
                                color: colors.subtleText,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  state.tabs[tabIndex].title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: colors.normalText,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                  child: _buildTabActionButton(
                    icon: Icons.more_horiz,
                    tooltip: widget.text.moreTabs,
                    colors: colors,
                    onPressed: null,
                  ),
                ),
                SizedBox(width: _tabGap),
              ],
              if (!showInlineNewButton)
                _buildTabActionButton(
                  icon: Icons.add,
                  tooltip: widget.text.newTab,
                  colors: colors,
                  onPressed: _openDefaultFolderInNewTab,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildExplorerTab({
    required int tabIndex,
    required BlueBizColors colors,
  }) {
    final state = widget.state;
    final tab = state.tabs[tabIndex];
    final isActive = tabIndex == state.activeTabIndex;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        state.selectTab(tabIndex);
        state.loadEntriesForActiveTab();
      },
      onSecondaryTapDown: (details) {
        unawaited(_showTabContextMenu(details, tabIndex: tabIndex));
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: _tabItemHeight,
        width: _tabWidth,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isActive ? colors.activeTab : colors.inactiveTab,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
          border: Border.all(color: colors.divider),
        ),
        child: Row(
          children: [
            Icon(
              tab.kind == ExplorerTabKind.settings
                  ? Icons.settings_outlined
                  : CupertinoIcons.folder,
              size: 13,
              color: isActive ? colors.highlightText : colors.subtleText,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                tab.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: isActive ? colors.highlightText : colors.subtleText,
                  fontWeight: isActive ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ),
            if (state.tabs.length > 1)
              GestureDetector(
                onTap: () => state.closeTab(tabIndex),
                child: Icon(
                  CupertinoIcons.xmark,
                  size: 11,
                  color: colors.subtleText,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
