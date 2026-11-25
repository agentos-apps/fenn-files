part of 'home_page.dart';

extension _HomePageNavBar on _SharedHomePageState {
  Widget _buildNavBar(BuildContext context, BlueBizColors colors) {
    final state = widget.state;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colors.chromeBottom.withAlpha(242),
        border: Border(bottom: BorderSide(color: colors.divider)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: widget.text.isZh
                ? (_isLeftSidebarOpen ? '收起左侧面板' : '展开左侧面板')
                : (_isLeftSidebarOpen
                      ? 'Collapse Left Panel'
                      : 'Expand Left Panel'),
            visualDensity: VisualDensity.compact,
            onPressed: _toggleLeftSidebarOpen,
            icon: Icon(
              _isLeftSidebarOpen
                  ? CupertinoIcons.sidebar_left
                  : CupertinoIcons.sidebar_right,
              size: 18,
            ),
          ),
          IconButton(
            tooltip: 'Back',
            visualDensity: VisualDensity.compact,
            onPressed: state.isFolderTab && state.activeTab.canGoBack
                ? state.goBack
                : null,
            icon: const Icon(CupertinoIcons.chevron_left, size: 18),
          ),
          IconButton(
            tooltip: 'Forward',
            visualDensity: VisualDensity.compact,
            onPressed: state.isFolderTab && state.activeTab.canGoForward
                ? state.goForward
                : null,
            icon: const Icon(CupertinoIcons.chevron_right, size: 18),
          ),
          IconButton(
            tooltip: 'Up',
            visualDensity: VisualDensity.compact,
            onPressed: state.isFolderTab ? state.goUpDirectory : null,
            icon: const Icon(CupertinoIcons.arrow_up, size: 18),
          ),
          IconButton(
            tooltip: 'Refresh',
            visualDensity: VisualDensity.compact,
            onPressed: state.isFolderTab ? state.loadEntriesForActiveTab : null,
            icon: const Icon(CupertinoIcons.refresh, size: 18),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: SizedBox(
              height: 34,
              child: TextField(
                controller: _addressController,
                enabled: state.isFolderTab,
                onSubmitted: (_) => _navigateByAddress(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: colors.normalText,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: colors.divider),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ToggleButtons(
            isSelected: [
              state.activeTab.viewMode == FolderViewMode.list,
              state.activeTab.viewMode == FolderViewMode.grid,
            ],
            onPressed: state.isFolderTab
                ? (index) {
                    state.setViewMode(
                      index == 0 ? FolderViewMode.list : FolderViewMode.grid,
                    );
                  }
                : null,
            borderRadius: BorderRadius.circular(10),
            selectedBorderColor: colors.accent,
            fillColor: colors.hover,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 30),
            children: const [
              Icon(CupertinoIcons.list_bullet, size: 16),
              Icon(CupertinoIcons.square_grid_2x2, size: 16),
            ],
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 190,
            child: SizedBox(
              height: 34,
              child: TextField(
                controller: _filterController,
                enabled: state.isFolderTab,
                onChanged: state.setFilter,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w300,
                  color: colors.normalText,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(CupertinoIcons.search, size: 16),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 30,
                    minHeight: 30,
                  ),
                  hintText: widget.text.filter,
                  hintStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w300,
                    color: colors.subtleText,
                  ),
                  suffixIcon: state.isFolderTab && _filterController.text.isNotEmpty
                      ? IconButton(
                          tooltip: widget.text.isZh ? '清除筛选' : 'Clear filter',
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            _filterController.clear();
                            state.setFilter('');
                          },
                          icon: const Icon(CupertinoIcons.clear_circled_solid, size: 14),
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 9,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: colors.divider),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            tooltip: widget.text.menu,
            onSelected: (value) {
              if (value == 'settings') {
                state.openSettingsTab(widget.text.settings);
              } else if (value == 'toggleHidden') {
                state.toggleShowHidden();
                widget.onShowHiddenChanged(state.showHidden);
              }
            },
            itemBuilder: (context) => [
              _menuItem(
                'toggleHidden',
                widget.text.showHidden,
                trailing: state.showHidden
                    ? Icon(
                        CupertinoIcons.check_mark,
                        size: 12,
                        color: colors.accent,
                      )
                    : const SizedBox(width: 12),
              ),
              const PopupMenuDivider(height: 8),
              _menuItem('settings', widget.text.settings),
            ],
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.divider),
                color: colors.panel,
              ),
              child: const Icon(CupertinoIcons.line_horizontal_3, size: 16),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: state.isRightPanelOpen
                ? (widget.text.isZh ? '收起右侧面板' : 'Collapse Right Panel')
                : (widget.text.isZh ? '展开右侧面板' : 'Expand Right Panel'),
            visualDensity: VisualDensity.compact,
            onPressed: _toggleRightPanelOpen,
            icon: Icon(
              state.isRightPanelOpen
                  ? CupertinoIcons.sidebar_right
                  : CupertinoIcons.sidebar_left,
              size: 18,
            ),
          ),
        ],
      ),
    );
  }
}
