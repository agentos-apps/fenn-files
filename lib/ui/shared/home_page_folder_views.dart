part of 'home_page.dart';

extension _HomePageFolderViews on _SharedHomePageState {
  Widget _buildFolderArea(BlueBizColors colors, List<FsEntry> entries) {
    final state = widget.state;
    final filter = state.isFolderTab ? state.activeTab.filter.trim() : '';
    final visibleTotal = state.showHidden
        ? state.activeEntries.length
        : state.activeEntries
              .where(
                (entry) =>
                    !entry.name.startsWith('.') &&
                    !entry.name.startsWith('~\$'),
              )
              .length;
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

    return Focus(
      focusNode: _keyboardFocusNode,
      autofocus: !_isTerminalPanelOpen,
      canRequestFocus: true,
      onKeyEvent: (node, event) => _handleKeyboardEvent(event, entries),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          if (_renamingEntryPath != null) {
            return;
          }
          _terminalKeyboardCapture = false;
          _resyncKeyboardStateSafely();
          _keyboardFocusNode.requestFocus();
        },
        onSecondaryTapDown: (details) {
          _terminalKeyboardCapture = false;
          _resyncKeyboardStateSafely();
          _keyboardFocusNode.requestFocus();
          _showBlankContextMenu(details);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
          child: Column(
            children: [
              if (filter.isNotEmpty)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.panel,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.divider),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.text.isZh
                              ? '当前筛选："$filter"，显示 ${entries.length}/$visibleTotal 个项目'
                              : 'Filter "$filter" is active, showing ${entries.length}/$visibleTotal items',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.subtleText,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          _filterController.clear();
                          state.setFilter('');
                        },
                        child: Text(widget.text.isZh ? '清除' : 'Clear'),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.divider),
                  ),
                  child: entries.isEmpty
                      ? Center(
                          child: Text(
                            filter.isEmpty
                                ? widget.text.emptyFolder
                                : (widget.text.isZh
                                      ? '没有匹配当前筛选的文件'
                                      : 'No files match the current filter'),
                            style: TextStyle(color: colors.subtleText),
                          ),
                        )
                      : widget.state.activeTab.viewMode == FolderViewMode.list
                      ? _buildListView(colors, entries)
                      : _buildGridView(colors, entries),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildListView(BlueBizColors colors, List<FsEntry> entries) {
    final sortedEntries = _sortedEntriesForList(entries);
    return ValueListenableBuilder<bool>(
      valueListenable: _folderViewScrolling,
      builder: (context, preferFastIcon, _) {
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
          required FolderListSortColumn column,
          required double width,
        }) {
          final selected = widget.state.activeTab.listSortColumn == column;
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
                    widget.state.activeTab.listSortAscending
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
                    column: FolderListSortColumn.name,
                    width: colWidths[0],
                  ),
                  separator(0),
                  headerCell(
                    label: widget.text.createdTime,
                    column: FolderListSortColumn.createdTime,
                    width: colWidths[1],
                  ),
                  separator(1),
                  headerCell(
                    label: widget.text.updatedTime,
                    column: FolderListSortColumn.updatedTime,
                    width: colWidths[2],
                  ),
                  separator(2),
                  headerCell(
                    label: widget.text.size,
                    column: FolderListSortColumn.size,
                    width: colWidths[3],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _listScrollController,
                scrollCacheExtent: const ScrollCacheExtent.pixels(280),
                itemExtent: 35,
                itemCount: sortedEntries.length,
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
                        preferFastIcon: preferFastIcon,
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
                          onPointerDown: (event) {
                            if ((event.buttons & 1) == 0) {
                              return;
                            }
                            if (_renamingEntryPath == entry.path) {
                              return;
                            }
                            _resyncKeyboardStateSafely();
                            _terminalKeyboardCapture = false;
                            _keyboardFocusNode.requestFocus();
                            _handleEntryTap(entry, sortedEntries);
                          },
                          child: GestureDetector(
                            onDoubleTap: () {
                              _cancelPendingInlineRename();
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
                              preferFastIcon: preferFastIcon,
                              showBottomBorder:
                                  index < sortedEntries.length - 1,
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
      },
    );
  }

  Widget _buildListRowContent({
    required FsEntry entry,
    required List<double> colWidths,
    required BlueBizColors colors,
    bool dragHover = false,
    bool showBottomBorder = false,
    bool preferFastIcon = false,
  }) {
    final nameColor = _entryNameColor(colors, entry.path);
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: dragHover
            ? colors.hover.withAlpha(44)
            : _rowBackgroundColor(colors, entry.path),
        border: showBottomBorder
            ? Border(bottom: BorderSide(color: colors.divider))
            : null,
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
                  preferFastRendering: preferFastIcon,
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
                            color: nameColor,
                          ),
                        )
                      : _EllipsisTooltipText(
                          entry.name,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: nameColor,
                          ),
                        ),
                ),
              ],
            ),
          ),
          SizedBox(width: _listHeaderSeparatorWidth),
          SizedBox(
            width: colWidths[1],
            child: Text(
              _formatDate(entry.createdAt),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: colors.subtleText),
            ),
          ),
          SizedBox(width: _listHeaderSeparatorWidth),
          SizedBox(
            width: colWidths[2],
            child: Text(
              _formatDate(entry.updatedAt),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: colors.subtleText),
            ),
          ),
          SizedBox(width: _listHeaderSeparatorWidth),
          SizedBox(
            width: colWidths[3],
            child: Text(
              entry.isDirectory ? '-' : _formatSize(entry.size),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: colors.subtleText),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGridView(BlueBizColors colors, List<FsEntry> entries) {
    return ValueListenableBuilder<bool>(
      valueListenable: _folderViewScrolling,
      builder: (context, preferFastIcon, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
        _gridViewportWidth = constraints.maxWidth;
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (event) {
            if ((event.buttons & 1) == 0) {
              return;
            }
            final hitIndex = _gridIndexAtLocalPosition(
              localPosition: event.localPosition,
              viewportSize: constraints.biggest,
              itemCount: entries.length,
            );
            if (hitIndex != null) {
              return;
            }
            _resyncKeyboardStateSafely();
            _terminalKeyboardCapture = false;
            _keyboardFocusNode.requestFocus();
            _gridSelectionStartLocal = event.localPosition;
            _gridSelectionRectLocal = Rect.fromPoints(
              event.localPosition,
              event.localPosition,
            );
            _gridSelectionBase = Set<String>.from(_selectedEntryPaths);
            _gridSelectionWithModifier = _isMultiSelectModifierPressed();
            if (!_gridSelectionWithModifier) {
              _clearSelection();
            }
            _update(() {});
          },
          onPointerMove: (event) {
            final start = _gridSelectionStartLocal;
            if (start == null) {
              return;
            }
            final nextRect = Rect.fromPoints(start, event.localPosition);
            final selectedPaths = _pathsInGridSelectionRect(
              localRect: nextRect,
              viewportSize: constraints.biggest,
              entries: entries,
            );
            final base = _gridSelectionBase ?? const <String>{};
            final nextSelection = <String>{
              if (_gridSelectionWithModifier) ...base,
              if (!_gridSelectionWithModifier) ...selectedPaths,
            };
            if (_gridSelectionWithModifier) {
              for (final path in selectedPaths) {
                if (base.contains(path)) {
                  nextSelection.remove(path);
                } else {
                  nextSelection.add(path);
                }
              }
            }
            if (nextRect == _gridSelectionRectLocal &&
                _selectedEntryPaths.length == nextSelection.length &&
                _selectedEntryPaths.containsAll(nextSelection)) {
              return;
            }
            _update(() {
              _gridSelectionRectLocal = nextRect;
              _selectedEntryPaths
                ..clear()
                ..addAll(nextSelection);
              _selectionAnchorPath = _selectedEntryPaths.isEmpty
                  ? null
                  : _selectedEntryPaths.first;
              _previewTargetPath = _selectedEntryPaths.length == 1
                  ? _selectedEntryPaths.first
                  : null;
            });
          },
          onPointerUp: (_) => _endGridSelectionDrag(),
          onPointerCancel: (_) => _endGridSelectionDrag(),
          child: Stack(
            children: [
              GridView.builder(
                controller: _gridScrollController,
                scrollCacheExtent: const ScrollCacheExtent.pixels(320),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: _gridCrossAxisCount,
                  childAspectRatio: _gridChildAspectRatio,
                  mainAxisSpacing: _gridMainAxisSpacing,
                  crossAxisSpacing: _gridCrossAxisSpacing,
                ),
                itemCount: entries.length,
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  final selected = _selectedEntryPaths.contains(entry.path);
                  final nameColor = _entryNameColor(colors, entry.path);
                  return Listener(
                    onPointerDown: (event) {
                      if ((event.buttons & 1) == 0) {
                        return;
                      }
                      if (_renamingEntryPath == entry.path) {
                        return;
                      }
                      _resyncKeyboardStateSafely();
                      _terminalKeyboardCapture = false;
                      _keyboardFocusNode.requestFocus();
                      _handleEntryTap(entry, entries);
                    },
                    child: GestureDetector(
                      onDoubleTap: () {
                        _cancelPendingInlineRename();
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
                          color: selected
                              ? colors.hover.withAlpha(18)
                              : colors.panel,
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
                                  preferFastRendering: preferFastIcon,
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
                                        color: nameColor,
                                        fontWeight: FontWeight.w400,
                                        fontSize: 14,
                                      ),
                                    )
                                  : _EllipsisTooltipText(
                                      entry.name,
                                      style: TextStyle(
                                        color: nameColor,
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
              ),
              if (_gridSelectionRectLocal != null)
                Positioned.fromRect(
                  rect: _normalizedRect(_gridSelectionRectLocal!),
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.accent.withAlpha(28),
                        border: Border.all(
                          color: colors.accent.withAlpha(180),
                          width: 1.2,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
      },
    );
  }

  int? _gridIndexAtLocalPosition({
    required Offset localPosition,
    required Size viewportSize,
    required int itemCount,
  }) {
    final contentWidth =
        viewportSize.width -
        _gridPadding * 2 -
        _gridCrossAxisSpacing * (_gridCrossAxisCount - 1);
    if (contentWidth <= 0) {
      return null;
    }
    final tileWidth = contentWidth / _gridCrossAxisCount;
    final tileHeight = tileWidth / _gridChildAspectRatio;
    final strideX = tileWidth + _gridCrossAxisSpacing;
    final strideY = tileHeight + _gridMainAxisSpacing;

    final x = localPosition.dx - _gridPadding;
    final y =
        localPosition.dy +
        (_gridScrollController.hasClients ? _gridScrollController.offset : 0) -
        _gridPadding;
    if (x < 0 || y < 0) {
      return null;
    }

    final column = (x / strideX).floor();
    final row = (y / strideY).floor();
    if (column < 0 || column >= _gridCrossAxisCount || row < 0) {
      return null;
    }

    final withinX = x - column * strideX;
    final withinY = y - row * strideY;
    if (withinX > tileWidth || withinY > tileHeight) {
      return null;
    }

    final index = row * _gridCrossAxisCount + column;
    if (index < 0 || index >= itemCount) {
      return null;
    }
    return index;
  }

  Set<String> _pathsInGridSelectionRect({
    required Rect localRect,
    required Size viewportSize,
    required List<FsEntry> entries,
  }) {
    final rect = _normalizedRect(localRect);
    final contentWidth =
        viewportSize.width -
        _gridPadding * 2 -
        _gridCrossAxisSpacing * (_gridCrossAxisCount - 1);
    if (contentWidth <= 0) {
      return const <String>{};
    }
    final tileWidth = contentWidth / _gridCrossAxisCount;
    final tileHeight = tileWidth / _gridChildAspectRatio;
    final strideX = tileWidth + _gridCrossAxisSpacing;
    final strideY = tileHeight + _gridMainAxisSpacing;
    final scrollOffset = _gridScrollController.hasClients
        ? _gridScrollController.offset
        : 0.0;

    final result = <String>{};
    for (var index = 0; index < entries.length; index += 1) {
      final row = index ~/ _gridCrossAxisCount;
      final column = index % _gridCrossAxisCount;
      final tileRect = Rect.fromLTWH(
        _gridPadding + column * strideX,
        _gridPadding + row * strideY - scrollOffset,
        tileWidth,
        tileHeight,
      );
      if (tileRect.overlaps(rect)) {
        result.add(entries[index].path);
      }
    }
    return result;
  }

  Rect _normalizedRect(Rect rect) {
    final left = rect.left <= rect.right ? rect.left : rect.right;
    final right = rect.left <= rect.right ? rect.right : rect.left;
    final top = rect.top <= rect.bottom ? rect.top : rect.bottom;
    final bottom = rect.top <= rect.bottom ? rect.bottom : rect.top;
    return Rect.fromLTRB(left, top, right, bottom);
  }

  void _endGridSelectionDrag() {
    if (_gridSelectionStartLocal == null && _gridSelectionRectLocal == null) {
      return;
    }
    _update(() {
      _gridSelectionStartLocal = null;
      _gridSelectionRectLocal = null;
      _gridSelectionBase = null;
      _gridSelectionWithModifier = false;
    });
  }
}
