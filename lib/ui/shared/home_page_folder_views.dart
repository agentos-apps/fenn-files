part of 'home_page.dart';

extension _HomePageFolderViews on _SharedHomePageState {
  Widget _buildFolderArea(BlueBizColors colors, List<FsEntry> entries) {
    final state = widget.state;
    if (!state.isFolderTab) {
      return _buildSettingsPage(colors);
    }

    if (state.isActiveLoading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    if (state.hasActiveError) {
      return Center(
        child: Text(
          widget.text.invalidPath,
          style: TextStyle(color: colors.normalText),
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onSecondaryTapDown: _showBlankContextMenu,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.divider),
          ),
          child: entries.isEmpty
              ? Center(
                  child: Text(
                    widget.text.emptyFolder,
                    style: TextStyle(color: colors.subtleText),
                  ),
                )
              : widget.state.activeTab.viewMode == FolderViewMode.list
              ? _buildListView(colors, entries)
              : _buildGridView(colors, entries),
        ),
      ),
    );
  }

  Widget _buildListView(BlueBizColors colors, List<FsEntry> entries) {
    final sortedEntries = _sortedEntriesForList(entries);
    return LayoutBuilder(
      builder: (context, constraints) {
        final tableWidth = constraints.maxWidth - 24;
        final separatorsTotal = _listHeaderSeparatorWidth * 3;
        final columnsTotalWidth = (tableWidth - separatorsTotal - 2).clamp(
          320.0,
          double.infinity,
        );
        final col0 = _listColumnRatios[0] * columnsTotalWidth;
        final col1 = _listColumnRatios[1] * columnsTotalWidth;
        final col2 = _listColumnRatios[2] * columnsTotalWidth;
        final col3 = (columnsTotalWidth - col0 - col1 - col2)
            .clamp(1.0, double.infinity)
            .toDouble();
        final colWidths = <double>[col0, col1, col2, col3];

        Widget separator(int leftIndex) {
          return MouseRegion(
            cursor: SystemMouseCursors.resizeColumn,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (details) {
                _resizeListColumns(
                  leftColumnIndex: leftIndex,
                  deltaDx: details.delta.dx,
                  columnsTotalWidth: columnsTotalWidth,
                );
              },
              child: SizedBox(
                width: _listHeaderSeparatorWidth,
                child: Center(
                  child: Container(width: 1, height: 18, color: colors.divider),
                ),
              ),
            ),
          );
        }

        Widget headerCell({
          required String label,
          required _ListSortColumn column,
          required double width,
        }) {
          final selected = _sortColumn == column;
          return SizedBox(
            width: width,
            child: InkWell(
              onTap: () => _changeSort(column),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: selected
                            ? colors.highlightText
                            : colors.subtleText,
                      ),
                    ),
                  ),
                  Icon(
                    _sortAscending
                        ? CupertinoIcons.chevron_up
                        : CupertinoIcons.chevron_down,
                    size: 10,
                    color: selected ? colors.highlightText : Colors.transparent,
                  ),
                ],
              ),
            ),
          );
        }

        return Column(
          children: [
            Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: colors.panel,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
                border: Border(bottom: BorderSide(color: colors.divider)),
              ),
              child: Row(
                children: [
                  headerCell(
                    label: widget.text.name,
                    column: _ListSortColumn.name,
                    width: colWidths[0],
                  ),
                  separator(0),
                  headerCell(
                    label: widget.text.createdTime,
                    column: _ListSortColumn.createdTime,
                    width: colWidths[1],
                  ),
                  separator(1),
                  headerCell(
                    label: widget.text.updatedTime,
                    column: _ListSortColumn.updatedTime,
                    width: colWidths[2],
                  ),
                  separator(2),
                  headerCell(
                    label: widget.text.size,
                    column: _ListSortColumn.size,
                    width: colWidths[3],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                controller: _listScrollController,
                itemCount: sortedEntries.length,
                separatorBuilder: (_, index) =>
                    Divider(height: 1, color: colors.divider),
                itemBuilder: (context, index) {
                  final entry = sortedEntries[index];
                  final dragPaths = _dragSelectionForEntry(entry);
                  return Draggable<_DragPayload>(
                    data: _DragPayload(paths: dragPaths),
                    onDragStarted: () {
                      if (!_selectedEntryPaths.contains(entry.path)) {
                        _update(() {
                          _selectedEntryPaths
                            ..clear()
                            ..add(entry.path);
                          _selectionAnchorPath = entry.path;
                        });
                      }
                    },
                    feedback: Material(
                      color: Colors.transparent,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: colors.panel,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: colors.divider),
                        ),
                        child: Text(
                          '${dragPaths.length} item(s)',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.normalText,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    childWhenDragging: Opacity(
                      opacity: 0.6,
                      child: _buildListRowContent(
                        entry: entry,
                        colWidths: colWidths,
                        colors: colors,
                      ),
                    ),
                    child: DragTarget<_DragPayload>(
                      onWillAcceptWithDetails: (details) {
                        if (!entry.isDirectory) {
                          return false;
                        }
                        final sourcePaths = details.data.paths;
                        if (sourcePaths.isEmpty) {
                          return false;
                        }
                        return !sourcePaths.contains(entry.path);
                      },
                      onAcceptWithDetails: (details) {
                        _movePathsToDirectory(
                          sourcePaths: details.data.paths,
                          targetPath: entry.path,
                        );
                      },
                      builder: (context, candidateData, rejectedData) {
                        final dragHover = candidateData.isNotEmpty;
                        return Listener(
                          onPointerDown: (_) {
                            _keyboardFocusNode.requestFocus();
                            _handleEntryTap(entry, sortedEntries);
                          },
                          child: GestureDetector(
                            onDoubleTap: () {
                              if (_renamingEntryPath != null) {
                                return;
                              }
                              if (entry.isDirectory) {
                                widget.state.openFolderInCurrentTab(entry.path);
                              } else {
                                _openEntry(entry.path);
                              }
                            },
                            onSecondaryTapDown: (details) {
                              _ensureSelectionForContext(entry);
                              _showEntryContextMenu(details, entry);
                            },
                            child: _buildListRowContent(
                              entry: entry,
                              colWidths: colWidths,
                              colors: colors,
                              dragHover: dragHover,
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildListRowContent({
    required FsEntry entry,
    required List<double> colWidths,
    required BlueBizColors colors,
    bool dragHover = false,
  }) {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: dragHover
            ? colors.hover.withAlpha(44)
            : _rowBackgroundColor(colors, entry.path),
      ),
      foregroundDecoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: _selectedEntryPaths.contains(entry.path)
                ? colors.accent.withAlpha(180)
                : Colors.transparent,
            width: 2,
          ),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: colWidths[0],
            child: Row(
              children: [
                NativeFileIcon(
                  entry: entry,
                  size: _listEntryIconSize,
                  fallbackColor: entry.isDirectory
                      ? colors.accent
                      : colors.subtleText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _renamingEntryPath == entry.path
                      ? _buildInlineRenameField(
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: colors.fileNameText,
                          ),
                        )
                      : _EllipsisTooltipText(
                          entry.name,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: colors.fileNameText,
                          ),
                        ),
                ),
              ],
            ),
          ),
          SizedBox(width: _listHeaderSeparatorWidth),
          SizedBox(
            width: colWidths[1],
            child: _EllipsisTooltipText(
              _formatDate(entry.createdAt),
              style: TextStyle(fontSize: 11, color: colors.subtleText),
            ),
          ),
          SizedBox(width: _listHeaderSeparatorWidth),
          SizedBox(
            width: colWidths[2],
            child: _EllipsisTooltipText(
              _formatDate(entry.updatedAt),
              style: TextStyle(fontSize: 11, color: colors.subtleText),
            ),
          ),
          SizedBox(width: _listHeaderSeparatorWidth),
          SizedBox(
            width: colWidths[3],
            child: _EllipsisTooltipText(
              entry.isDirectory ? '-' : _formatSize(entry.size),
              style: TextStyle(fontSize: 11, color: colors.subtleText),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGridView(BlueBizColors colors, List<FsEntry> entries) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _gridViewportWidth = constraints.maxWidth;
        return GridView.builder(
          controller: _gridScrollController,
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 5,
            childAspectRatio: 1.35,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
          ),
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final entry = entries[index];
            final selected = _selectedEntryPaths.contains(entry.path);
            return Listener(
              onPointerDown: (_) {
                _keyboardFocusNode.requestFocus();
                _handleEntryTap(entry, entries);
              },
              child: GestureDetector(
                onDoubleTap: () {
                  if (_renamingEntryPath != null) {
                    return;
                  }
                  if (entry.isDirectory) {
                    widget.state.openFolderInCurrentTab(entry.path);
                  } else {
                    _openEntry(entry.path);
                  }
                },
                onSecondaryTapDown: (details) {
                  _ensureSelectionForContext(entry);
                  _showEntryContextMenu(details, entry);
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: selected ? colors.hover.withAlpha(18) : colors.panel,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected
                          ? colors.accent.withAlpha(180)
                          : colors.divider,
                    ),
                  ),
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          NativeFileIcon(
                            entry: entry,
                            size: _gridEntryIconSize,
                            fallbackColor: entry.isDirectory
                                ? colors.accent
                                : colors.subtleText,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Align(
                              alignment: Alignment.topRight,
                              child: Text(
                                entry.isDirectory
                                    ? widget.text.folder
                                    : _formatSize(entry.size),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  color: colors.subtleText,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: _renamingEntryPath == entry.path
                            ? _buildInlineRenameField(
                                style: TextStyle(
                                  color: colors.fileNameText,
                                  fontWeight: FontWeight.w400,
                                  fontSize: 14,
                                ),
                              )
                            : _EllipsisTooltipText(
                                entry.name,
                                style: TextStyle(
                                  color: colors.fileNameText,
                                  fontWeight: FontWeight.w400,
                                  fontSize: 14,
                                ),
                                maxLines: 2,
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
