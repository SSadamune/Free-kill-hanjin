"""Exercise local compatibility setup for both FreeKill core layouts."""
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'scripts'))
from prepare_runtime import apply, prepare_layout, qml_cores  # noqa: E402


class PrepareRuntimeTest(unittest.TestCase):
    def test_ui_checks_cover_installed_cores_and_allow_one_explicit_tree(self):
        with TemporaryDirectory() as directory:
            root = Path(directory).resolve()
            external = root / 'packages/freekill-core'
            (external / 'Fk').mkdir(parents=True)
            self.assertEqual(qml_cores(root), [root])
            (external / 'Fk/main.qml').touch()
            self.assertEqual(qml_cores(root), [root, external])
            for core in (root, external):
                self.assertEqual(qml_cores(root, core), [core])

    def test_console_and_online_paths_across_lobby_layouts(self):
        init = 'Fk/Pages/Common/Init.qml'
        create = 'Fk/Pages/Lobby/CreateRoom.qml'
        for launches, joins, button in [((12, 6), (12,), 8), ((4,), (6, 12), 14)]:
            with self.subTest(launches=launches), TemporaryDirectory() as directory:
                root = Path(directory)
                for name in (init, create):
                    (root / name).parent.mkdir(parents=True)
                (root / init).write_text(
                    ''.join(' ' * i + 'Backend.startServer(9527);\n' for i in launches)
                    + ''.join(' ' * i + 'serverDialog.show();\n' for i in joins)
                    + 'data.timeout ?? Config.preferredTimeout\n', encoding='utf-8')
                (root / create).write_text(' ' * button + 'id: okButton\nConfig.preferredTimeout\n',
                                           encoding='utf-8')
                pending = prepare_layout(root, {init, create})
                self.assertEqual(pending[root / init].count('ziqiaoConsoleStart = true;'), len(launches))
                self.assertEqual(pending[root / init].count('ziqiaoConsoleStart = false;'), len(joins))
                self.assertIn(' ' * button + 'enabled: false\n', pending[root / create])
                for path, data in pending.items():
                    path.write_text(data, encoding='utf-8')
                self.assertFalse(prepare_layout(root, {init, create}))

    def test_patches_each_installed_core_layout_and_is_idempotent(self):
        with TemporaryDirectory() as directory:
            runtime = Path(directory)
            packaged_core = runtime / 'packages/freekill-core'
            for layout in (runtime, packaged_core):
                (layout / 'lua').mkdir(parents=True)
                (layout / 'lua/freekill.lua').touch()
                (layout / 'lua/request.lua').write_text('  old\n', encoding='utf-8')

            with patch('prepare_runtime.replacements', return_value={
                'lua/request.lua': [('  old\n', '  new\n')],
            }), redirect_stdout(StringIO()) as output:
                apply(runtime)
                apply(runtime)

            for layout in (runtime, packaged_core):
                self.assertEqual((layout / 'lua/request.lua').read_text(encoding='utf-8'), '  new\n')
            self.assertIn('(2 files updated)', output.getvalue())
            self.assertIn('(0 files updated)', output.getvalue())
