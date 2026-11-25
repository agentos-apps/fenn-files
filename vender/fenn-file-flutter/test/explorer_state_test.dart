import 'package:flutter_test/flutter_test.dart';

import 'package:fenn_files/state/explorer_state.dart';

void main() {
  late ExplorerState state;

  setUp(() {
    state = ExplorerState(
      initialPath: '/tmp',
      userHomePath: '/tmp',
      initialLeftPaneWidth: 240,
      initialRightPaneWidth: 320,
      initialShowHidden: false,
    );
  });

  test('folderName uses basename on Windows-style paths', () {
    expect(state.folderName(r'C:\Users\foo\bar.txt'), 'bar.txt');
    expect(state.folderName(r'C:\Users\foo'), 'foo');
    expect(state.folderName(r'D:\'), 'D:');
  });

  test('folderName uses basename on posix paths', () {
    expect(state.folderName('/Users/foo/bar.txt'), 'bar.txt');
    expect(state.folderName('/Users/foo/'), 'foo');
  });
}
