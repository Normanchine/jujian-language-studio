"""句间 — local listening, reading and writing study app."""

from __future__ import annotations

import os
import sys
from pathlib import Path
from time import perf_counter

STARTED = perf_counter()


def windows_animations_enabled() -> bool:
    """Respect the Windows client-area animation accessibility setting."""
    if sys.platform != "win32":
        return True
    try:
        import ctypes

        enabled = ctypes.c_int(1)
        result = ctypes.windll.user32.SystemParametersInfoW(
            0x1042, 0, ctypes.byref(enabled), 0
        )
        return bool(enabled.value) if result else True
    except (AttributeError, OSError):
        return True


def use_windows_window_effects(window) -> None:
    """Ask DWM for a subtle shadow and rounded corners on the custom frame."""
    if sys.platform != "win32":
        return
    try:
        import ctypes

        class Margins(ctypes.Structure):
            _fields_ = [(name, ctypes.c_int) for name in ("left", "right", "top", "bottom")]

        hwnd = int(window.winId())
        dwm = ctypes.windll.dwmapi
        dwm.DwmSetWindowAttribute.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_void_p, ctypes.c_uint]
        dwm.DwmSetWindowAttribute.restype = ctypes.c_long
        # DWMWA_NCRENDERING_POLICY = 2, DWMNCRP_ENABLED = 2.
        render_policy = ctypes.c_int(2)
        dwm.DwmSetWindowAttribute(hwnd, 2, ctypes.byref(render_policy), ctypes.sizeof(render_policy))
        # DWMWA_WINDOW_CORNER_PREFERENCE = 33, DWMWCP_ROUND = 2.
        corners = ctypes.c_int(2)
        dwm.DwmSetWindowAttribute(hwnd, 33, ctypes.byref(corners), ctypes.sizeof(corners))
        dwm.DwmExtendFrameIntoClientArea.argtypes = [ctypes.c_void_p, ctypes.POINTER(Margins)]
        dwm.DwmExtendFrameIntoClientArea.restype = ctypes.c_long
        dwm.DwmExtendFrameIntoClientArea(hwnd, ctypes.byref(Margins(1, 1, 1, 1)))
    except (AttributeError, OSError, ValueError):
        pass


def main() -> int:
    if len(sys.argv) > 1 and sys.argv[1] == "--recording-job":
        from recording_job import main as recording_main
        return recording_main(sys.argv[2:])
    if len(sys.argv) > 1 and sys.argv[1] == "--youtube-check":
        from youtube_check import main as youtube_main
        return youtube_main()
    if len(sys.argv) > 1 and sys.argv[1] == "--release-check":
        from release_check import main as check_main
        return check_main()
    if len(sys.argv) > 1 and sys.argv[1] == "--transcribe-job":
        from transcribe_job import main as transcribe_main
        return transcribe_main(sys.argv[2:])
    if len(sys.argv) > 1 and sys.argv[1] == "--enrich-job":
        from enrich_job import main as enrich_main
        return enrich_main(sys.argv[2:])
    # The bundled Qt multimedia FFmpeg backend is preferred for local media.
    os.environ.setdefault("QT_MEDIA_BACKEND", "ffmpeg")
    os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Basic")
    from PySide6.QtCore import QUrl, QTimer
    from PySide6.QtGui import QIcon
    import PySide6.QtMultimedia
    from PySide6.QtQml import QQmlApplicationEngine
    from PySide6.QtWidgets import QApplication, QMenu, QSystemTrayIcon, QMessageBox
    from study import ASSETS, ROOT, StudyBridge
    from study_chat import StudyChat
    from download_service import DownloadBridge
    from model_settings import SettingsBridge
    from writing import WritingBridge
    from reading import ReadingBridge

    milestones = {"imports_seconds": round(perf_counter() - STARTED, 3)}
    app = QApplication(sys.argv)
    from core.paths import DATA
    from core.session import open_data_session
    try:
        data_lock = open_data_session(DATA)
    except Exception as exc:
        QMessageBox.critical(None, '数据恢复未完成', str(exc) + '\n原记录和恢复材料已保留；请检查备份目录。')
        return 1
    milestones["data_ready_seconds"] = round(perf_counter() - STARTED, 3)
    app.setApplicationName("句间")
    app.setOrganizationName("LocalStudy")
    app.setWindowIcon(QIcon(str(ASSETS / "assets" / "jujian.png")))
    bridge = StudyBridge()
    settings = SettingsBridge()
    downloads = DownloadBridge(settings)
    writer = WritingBridge()
    reading = ReadingBridge()
    conversation = StudyChat()
    bridge.sentenceCopied.connect(conversation.setQuote)
    milestones["bridges_ready_seconds"] = round(perf_counter() - STARTED, 3)
    settings.dataSafety.essaysRestored.connect(writer.refresh)
    QTimer.singleShot(1500, settings.dataSafety.automaticBackup)
    app.aboutToQuit.connect(reading.leave)
    app.aboutToQuit.connect(reading.paperImporter.close)
    app.aboutToQuit.connect(bridge.close)
    app.aboutToQuit.connect(writer.pauseTask)
    app.aboutToQuit.connect(downloads.close)
    app.aboutToQuit.connect(conversation.stop)
    from core.window_shell import WindowActions
    window_actions = WindowActions(app)
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("windowActions", window_actions)
    engine.rootContext().setContextProperty("study", bridge)
    engine.rootContext().setContextProperty("downloads", downloads)
    engine.rootContext().setContextProperty("settings", settings)
    engine.rootContext().setContextProperty("writer", writer)
    engine.rootContext().setContextProperty("reading", reading)
    engine.rootContext().setContextProperty("studyChat", conversation)
    engine.rootContext().setContextProperty("uiAnimationsEnabled", windows_animations_enabled())
    engine.load(QUrl.fromLocalFile(str(ASSETS / "qml" / "Main.qml")))
    if not engine.rootObjects():
        return 1
    window = engine.rootObjects()[0]
    # Size the initial window in logical pixels, including high-DPI displays.
    # Keep normal startup inside the work area without requiring maximization.
    available = window.screen().availableGeometry()
    from PySide6.QtCore import QSize
    limit = QSize(max(320, available.width() - 32), max(320, available.height() - 32))
    window.setMinimumSize(QSize(min(window.minimumWidth(), limit.width()),
                               min(window.minimumHeight(), limit.height())))
    window.resize(min(window.width(), limit.width()), min(window.height(), limit.height()))
    window_actions.attach(window, QSystemTrayIcon.isSystemTrayAvailable())
    bridge.recorder.reviewReady.connect(window_actions.restore)
    use_windows_window_effects(window)
    window.show()
    milestones["window_seconds"] = round(perf_counter() - STARTED, 3)

    def record_startup() -> None:
        import json
        from datetime import datetime
        milestones["event_loop_seconds"] = round(perf_counter() - STARTED, 3)
        milestones["time"] = datetime.now().isoformat(timespec="seconds")
        try:
            with (DATA / "startup.log").open("a", encoding="utf-8") as log:
                log.write(json.dumps(milestones) + "\n")
        except OSError:
            pass

    QTimer.singleShot(0, record_startup)
    QTimer.singleShot(250, bridge.preparePlayback)
    if QSystemTrayIcon.isSystemTrayAvailable():
        tray = QSystemTrayIcon(app.windowIcon(), app)
        tray.setToolTip("句间")
        menu = QMenu()

        menu.addAction("打开句间", window_actions.restore)
        stop_recording = menu.addAction("停止录音并打开句间")
        stop_recording.triggered.connect(lambda: (bridge.recorder.stop(), window_actions.restore()))
        stop_recording.setEnabled(False)
        bridge.recorder.changed.connect(lambda: stop_recording.setEnabled(bridge.recorder.active))
        menu.addSeparator()
        menu.addAction("退出句间", window_actions.exit)
        tray.setContextMenu(menu)
        tray.activated.connect(
            lambda reason: window_actions.restore()
            if reason in (QSystemTrayIcon.ActivationReason.Trigger,
                          QSystemTrayIcon.ActivationReason.DoubleClick) else None
        )
        tray.show()
        app.aboutToQuit.connect(tray.hide)
    result = app.exec()
    if window_actions.frame:
        app.removeNativeEventFilter(window_actions.frame)
    # Destroy QML while its Python context objects still exist.
    from PySide6.QtCore import QCoreApplication, QEvent
    engine.deleteLater()
    QCoreApplication.sendPostedEvents(None, QEvent.DeferredDelete)
    return result


if __name__ == "__main__":
    raise SystemExit(main())
