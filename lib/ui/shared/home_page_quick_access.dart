part of 'home_page.dart';

extension _HomePageQuickAccess on _SharedHomePageState {
  Widget _buildQuickAccess(BlueBizColors colors) {
    final state = widget.state;
    final paths = state.quickAccessPaths();
    final favoritePaths = _favorites;
    final volumePaths = state.externalVolumePaths();

    return Container(
      decoration: BoxDecoration(
        color: colors.sidebar,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
            colors: colors,
            title: widget.text.system,
            collapsed: _isFolderSectionCollapsed,
            onTap: _toggleFolderSectionCollapsed,
          ),
          if (!_isFolderSectionCollapsed)
            _buildQuickAccessList(
              colors: colors,
              paths: paths,
              onSecondaryTapDown: (details, path) async {
                final action = await showMenu<String>(
                  context: context,
                  position: RelativeRect.fromLTRB(
                    details.globalPosition.dx,
                    details.globalPosition.dy,
                    details.globalPosition.dx,
                    details.globalPosition.dy,
                  ),
                  items: [
                    _menuItem('newTab', widget.text.newTab),
                    const PopupMenuDivider(height: 8),
                    _menuItem('setDefault', widget.text.setAsDefaultFolder),
                  ],
                );
                if (action == 'newTab') {
                  await _openFolderInNewTab(path);
                } else if (action == 'setDefault') {
                  _setDefaultFolder(path);
                }
              },
              defaultFolderPath: _defaultFolderPath,
            ),
          _buildSectionHeader(
            colors: colors,
            title: widget.text.favorite,
            collapsed: _isFavoriteSectionCollapsed,
            onTap: _toggleFavoriteSectionCollapsed,
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                if (!_isFavoriteSectionCollapsed)
                  _buildQuickAccessList(
                    colors: colors,
                    paths: favoritePaths,
                    onSecondaryTapDown: (details, path) async {
                      final action = await showMenu<String>(
                        context: context,
                        position: RelativeRect.fromLTRB(
                          details.globalPosition.dx,
                          details.globalPosition.dy,
                          details.globalPosition.dx,
                          details.globalPosition.dy,
                        ),
                        items: [
                          _menuItem('newTab', widget.text.newTab),
                          const PopupMenuDivider(height: 8),
                          _menuItem(
                            'setDefault',
                            widget.text.setAsDefaultFolder,
                          ),
                          const PopupMenuDivider(height: 8),
                          _menuItem(
                            'removeFavorite',
                            widget.text.removeFavorite,
                          ),
                        ],
                      );
                      if (action == 'newTab') {
                        await _openFolderInNewTab(path);
                      } else if (action == 'setDefault') {
                        _setDefaultFolder(path);
                      } else if (action == 'removeFavorite') {
                        await _removeFavoriteFolder(path);
                      }
                    },
                    defaultFolderPath: _defaultFolderPath,
                  ),
                _buildSectionHeader(
                  colors: colors,
                  title: widget.text.volume,
                  collapsed: _isVolumeSectionCollapsed,
                  onTap: _toggleVolumeSectionCollapsed,
                ),
                if (!_isVolumeSectionCollapsed)
                  _buildQuickAccessList(
                    colors: colors,
                    paths: volumePaths,
                    onSecondaryTapDown: (details, path) async {
                      final action = await showMenu<String>(
                        context: context,
                        position: RelativeRect.fromLTRB(
                          details.globalPosition.dx,
                          details.globalPosition.dy,
                          details.globalPosition.dx,
                          details.globalPosition.dy,
                        ),
                        items: [
                          _menuItem('newTab', widget.text.newTab),
                          const PopupMenuDivider(height: 8),
                          _menuItem(
                            'setDefault',
                            widget.text.setAsDefaultFolder,
                          ),
                        ],
                      );
                      if (action == 'newTab') {
                        await _openFolderInNewTab(path);
                      } else if (action == 'setDefault') {
                        _setDefaultFolder(path);
                      }
                    },
                    defaultFolderPath: _defaultFolderPath,
                    trailingBuilder: (path, isDefault) {
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isDefault)
                            Padding(
                              padding: const EdgeInsets.only(right: 2),
                              child: Icon(
                                CupertinoIcons.star_fill,
                                size: 12,
                                color: colors.accent,
                              ),
                            ),
                          IconButton(
                            tooltip: widget.text.eject,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 20,
                              height: 20,
                            ),
                            splashRadius: 12,
                            icon: Icon(
                              CupertinoIcons.eject,
                              size: 12,
                              color: colors.subtleText,
                            ),
                            onPressed: () => _ejectVolume(path),
                          ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required BlueBizColors colors,
    required String title,
    required bool collapsed,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
        child: Row(
          children: [
            Icon(
              collapsed
                  ? CupertinoIcons.chevron_right
                  : CupertinoIcons.chevron_down,
              size: 12,
              color: colors.subtleText,
            ),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                color: colors.subtleText,
                fontSize: 14,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAccessList({
    required BlueBizColors colors,
    required List<String> paths,
    required Future<void> Function(TapDownDetails details, String path)?
    onSecondaryTapDown,
    required String defaultFolderPath,
    IconData leadingIcon = CupertinoIcons.folder,
    Widget Function(String path, bool isDefault)? trailingBuilder,
  }) {
    final state = widget.state;
    return ListView.builder(
      shrinkWrap: true,
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: paths.length,
      itemBuilder: (context, index) {
        final path = paths[index];
        final isDefault = path == defaultFolderPath;
        final selected =
            state.isFolderTab && state.activeTab.currentPath == path;
        return Tooltip(
          message: path,
          waitDuration: const Duration(milliseconds: 300),
          child: DragTarget<_DragPayload>(
            onWillAcceptWithDetails: (details) {
              final dragPaths = details.data.paths;
              return dragPaths.isNotEmpty && !dragPaths.contains(path);
            },
            onAcceptWithDetails: (details) {
              _movePathsToDirectory(
                sourcePaths: details.data.paths,
                targetPath: path,
              );
            },
            builder: (context, candidateData, rejectedData) {
              final dragHover = candidateData.isNotEmpty;
              return GestureDetector(
                onSecondaryTapDown: onSecondaryTapDown == null
                    ? null
                    : (details) => onSecondaryTapDown(details, path),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: dragHover ? colors.hover.withAlpha(40) : null,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  // ListTile paints its selected color and ink splashes on the
                  // nearest Material. Without this transparent Material the
                  // colored sidebar container above would hide them (and make
                  // Flutter report "ListTile background color or ink splashes
                  // may be invisible"), while the DecoratedBox's drag-hover
                  // color stays visible underneath.
                  child: Material(
                    type: MaterialType.transparency,
                    child: ListTile(
                      dense: true,
                      minLeadingWidth: 18,
                      leading: Icon(
                        leadingIcon,
                        size: 16,
                        color: isDefault
                            ? colors.accent
                            : (selected ? colors.accent : colors.subtleText),
                      ),
                      title: Text(
                        state.folderName(path),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          color: selected
                              ? colors.highlightText
                              : colors.normalText,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      trailing: trailingBuilder != null
                          ? trailingBuilder(path, isDefault)
                          : (isDefault
                                ? Icon(
                                    CupertinoIcons.star_fill,
                                    size: 12,
                                    color: colors.accent,
                                  )
                                : null),
                      selected: selected,
                      selectedTileColor: colors.hover,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      onTap: () async {
                        final ok = await state.openFolderInCurrentTab(path);
                        if (!ok) {
                          _showSnack(widget.text.invalidPath);
                        }
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
