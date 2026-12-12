"""The independent listening and reading conversation panel."""

from __future__ import annotations

import hashlib
import json
import threading
import time
from urllib.error import HTTPError, URLError
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, ProxyHandler, Request, build_opener

from PySide6.QtCore import QAbstractListModel, QModelIndex, QObject, Property, Qt, Signal, Slot

from core.paths import DATA
from core.storage import atomic_json

DEFAULT_ENDPOINT = "http://127.0.0.1:8080/v1"
KEY_SERVICE = "jujian-study-chat"
DEFAULT_FONT_SIZE = 14
MIN_FONT_SIZE = 11
MAX_FONT_SIZE = 24
INSTRUCTIONS = (
    "你是句间的日语和英语学习助手。用中文回答用户本次提出的问题。"
    "引用是供分析的学习材料，按用户指定的范围和深度讲解。"
    "可解释句法、词义、语气和翻译。需要更多语境时明确说明，不编造文章内容。"
)


def endpoint_parts(endpoint: str):
    parts = urlsplit(endpoint)
    if parts.scheme not in ("http", "https") or not parts.hostname or parts.username is not None:
        raise ValueError("请填写有效的 OpenAI 兼容接口地址。")
    if parts.query or parts.fragment:
        raise ValueError("接口地址请去掉查询参数和片段。")
    local = parts.hostname in ("localhost", "127.0.0.1", "::1")
    if parts.scheme == "http" and not local:
        raise ValueError("远程接口请使用 HTTPS。")
    origin = f"{parts.scheme}://{parts.hostname}:{parts.port or (443 if parts.scheme == 'https' else 80)}"
    return local, hashlib.sha256(origin.encode()).hexdigest()


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def keyring():
    import keyring as backend
    from keyring.backends.Windows import WinVaultKeyring

    vault = backend.get_keyring()
    if not isinstance(vault, WinVaultKeyring):
        raise RuntimeError("Windows 凭据管理器不可用。")
    return vault


def chat_request(endpoint, model, messages, use_key, cancelled, emit):
    local, key_user = endpoint_parts(endpoint)
    key = keyring().get_password(KEY_SERVICE, key_user) if use_key else ""
    headers = {"Authorization": f"Bearer {key}"} if key else {}
    handlers = [NoRedirect(), ProxyHandler({})] if local else [NoRedirect()]
    opener = build_opener(*handlers)
    suffix = "/chat/completions"
    base = endpoint.removesuffix(suffix)
    if not model:
        with opener.open(Request(base + "/models", headers=headers), timeout=15) as reply:
            models = json.load(reply)["data"]
        ids = [item["id"] for item in models if item.get("id")]
        if len(ids) != 1:
            raise ValueError("请在对话栏设置中填写已加载的模型 ID。")
        model = ids[0]
    if cancelled.is_set():
        return

    body = json.dumps({"model": model, "messages": messages, "stream": True, "temperature": 0.3},
                      ensure_ascii=False).encode("utf-8")
    headers["Content-Type"] = "application/json"
    request = Request(base + suffix, data=body, headers=headers)
    with opener.open(request, timeout=120) as reply:
        if reply.headers.get_content_type() == "application/json":
            result = json.load(reply)
            emit(result["choices"][0]["message"].get("content") or "")
            return
        pending = []
        updated = time.monotonic()
        complete = False
        for line in reply:
            if cancelled.is_set():
                return
            if not line.startswith(b"data:"):
                continue
            data = line[5:].strip()
            if data == b"[DONE]":
                complete = True
                break
            event = json.loads(data)
            if event.get("error"):
                raise ValueError("模型服务中断了回答。")
            choices = event.get("choices") or []
            if choices:
                complete = complete or bool(choices[0].get("finish_reason"))
                content = choices[0].get("delta", {}).get("content")
                if content:
                    pending.append(content)
            if pending and time.monotonic() - updated >= 0.04:
                emit("".join(pending))
                pending.clear()
                updated = time.monotonic()
        if pending:
            emit("".join(pending))
        if not complete:
            raise ValueError("连接在回答完成前断开了，可以重试。")


class StudyChat(QAbstractListModel):
    ROLE_NAMES = ("speaker", "body", "quotedText", "sourceLabel")
    changed = Signal()
    conversationChanged = Signal()
    _piece = Signal(int, str)
    _finished = Signal(int, str)

    def __init__(self, parent=None, config_path=None):
        super().__init__(parent)
        self._path = config_path or DATA / "study-chat.json"
        self._key_origins = set()
        self._font_size = DEFAULT_FONT_SIZE
        try:
            config = json.loads(self._path.read_text(encoding="utf-8"))
            self._endpoint = str(config.get("endpoint") or DEFAULT_ENDPOINT)
            self._model = str(config.get("model") or "")
            font_size = config.get("font_size")
            if type(font_size) is int and MIN_FONT_SIZE <= font_size <= MAX_FONT_SIZE:
                self._font_size = font_size
            saved_origins = config.get("key_origins")
            if isinstance(saved_origins, list):
                self._key_origins = {item for item in saved_origins if isinstance(item, str)}
        except (AttributeError, OSError, ValueError):
            self._endpoint, self._model = DEFAULT_ENDPOINT, ""
        self._rows = []
        self._turns = []
        self._quote = self._source = self._status = ""
        self._active = None
        self._failed = None
        self._request_number = 0
        self._answer = ""
        self._piece.connect(self._on_piece)
        self._finished.connect(self._on_finished)

    @Slot(QObject, result="QVariantMap")
    def workArea(self, window):
        area = window.screen().availableGeometry()
        return {"x": area.x(), "y": area.y(), "width": area.width(), "height": area.height()}

    @Slot(QObject, int, int)
    def resizeWindow(self, window, x, width):
        geometry = window.geometry()
        if x != geometry.x() or width != geometry.width():
            window.setGeometry(x, geometry.y(), width, geometry.height())

    def roleNames(self):
        return {Qt.UserRole + i: name.encode() for i, name in enumerate(self.ROLE_NAMES)}

    def rowCount(self, parent=QModelIndex()):
        return 0 if parent.isValid() else len(self._rows)

    def data(self, index, role=Qt.DisplayRole):
        offset = role - Qt.UserRole
        if index.isValid() and 0 <= offset < len(self.ROLE_NAMES) and 0 <= index.row() < len(self._rows):
            return self._rows[index.row()][offset]
        return None

    @Property(str, notify=changed)
    def endpoint(self):
        return self._endpoint

    @Property(str, notify=changed)
    def modelName(self):
        return self._model

    @Property(int, notify=changed)
    def fontSize(self):
        return self._font_size

    @Property(int, constant=True)
    def minimumFontSize(self):
        return MIN_FONT_SIZE

    @Property(int, constant=True)
    def maximumFontSize(self):
        return MAX_FONT_SIZE

    @Property(str, notify=changed)
    def quote(self):
        return self._quote

    @Property(str, notify=changed)
    def source(self):
        return self._source

    @Property(str, notify=changed)
    def status(self):
        return self._status

    @Property(bool, notify=changed)
    def busy(self):
        return self._active is not None

    @Property(bool, notify=changed)
    def canRetry(self):
        return self._failed is not None and not self.busy

    @Slot(str, str, str, result=bool)
    @Slot(str, str, str, int, result=bool)
    def saveConnection(self, endpoint, model, key, font_size=None):
        endpoint, model = endpoint.strip().rstrip("/"), model.strip()
        key_origins = self._key_origins.copy()
        font_size = self._font_size if font_size is None else font_size
        try:
            if not MIN_FONT_SIZE <= font_size <= MAX_FONT_SIZE:
                raise ValueError(f"字号可设为 {MIN_FONT_SIZE} 至 {MAX_FONT_SIZE} 像素。")
            _, key_user = endpoint_parts(endpoint)
            if key.strip():
                keyring().set_password(KEY_SERVICE, key_user, key.strip())
                key_origins.add(key_user)
            atomic_json(self._path, {
                "endpoint": endpoint, "model": model, "key_origins": sorted(key_origins), "font_size": font_size,
            })
        except (ValueError, RuntimeError, OSError) as exc:
            self._status = str(exc)
            self.changed.emit()
            return False
        except Exception:
            self._status = "无法保存对话接口的密钥。"
            self.changed.emit()
            return False
        self._endpoint, self._model, self._key_origins = endpoint, model, key_origins
        self._font_size = font_size
        self._status = ""
        self.changed.emit()
        return True

    @Slot(str, str)
    def setQuote(self, text, source):
        text, source = text.strip(), source.strip()
        if text and (text, source) != (self._quote, self._source):
            self._quote, self._source = text, source
            self.changed.emit()

    @Slot()
    def clearQuote(self):
        self._quote = self._source = ""
        self.changed.emit()

    def _append(self, speaker, body="", quote="", source=""):
        row = len(self._rows)
        self.beginInsertRows(QModelIndex(), row, row)
        self._rows.append([speaker, body, quote, source])
        self.endInsertRows()
        self.conversationChanged.emit()

    def _remove_end(self, count):
        first = len(self._rows) - count
        self.beginRemoveRows(QModelIndex(), first, len(self._rows) - 1)
        del self._rows[first:]
        self.endRemoveRows()

    @Slot(str, result=bool)
    def send(self, text):
        text = text.strip()
        if not text or self.busy:
            return False
        if self._failed:
            self._remove_end(2)
        turn = (text, self._quote, self._source)
        self._quote = self._source = ""
        self._start(turn, append_user=True)
        return True

    @Slot()
    def retry(self):
        if self.canRetry:
            turn = self._failed
            self._remove_end(1)
            self._start(turn, append_user=False)

    def _start(self, turn, *, append_user):
        text, quote, source = turn
        content = text
        if quote:
            content = f"学习材料引用（{source}）：\n{quote}\n\n我的问题：\n{text}"
        user = {"role": "user", "content": content}
        messages = [{"role": "system", "content": INSTRUCTIONS}, *self._turns, user]
        self._request_number += 1
        number = self._request_number
        cancelled = threading.Event()
        self._active = (cancelled, turn, user)
        self._failed = None
        self._answer = self._status = ""
        if append_user:
            self._append("user", text, quote, source)
        self._append("assistant")
        self.changed.emit()
        endpoint, model = self._endpoint, self._model
        key_origins = self._key_origins.copy()

        def run():
            error = ""
            try:
                _, key_user = endpoint_parts(endpoint)
                chat_request(endpoint, model, messages, key_user in key_origins, cancelled,
                             lambda piece: self._piece.emit(number, piece))
            except HTTPError as exc:
                error = {
                    401: "接口拒绝了密钥，请检查对话栏的连接设置。",
                    404: "接口或模型未找到，请检查地址和模型 ID。",
                    429: "请求过于频繁，请稍后重试。",
                }.get(exc.code, f"模型接口返回 HTTP {exc.code}。")
            except (URLError, TimeoutError, ConnectionError):
                error = "无法连接模型，请确认服务已启动并加载了模型。"
            except (ValueError, RuntimeError) as exc:
                error = str(exc)
            except Exception:
                error = "模型返回了无法读取的回答。"
            try:
                self._finished.emit(number, error)
            except RuntimeError:
                pass

        threading.Thread(target=run, daemon=True, name="study-chat").start()

    @Slot(int, str)
    def _on_piece(self, number, piece):
        if number != self._request_number or not self.busy:
            return
        self._answer += piece
        row = len(self._rows) - 1
        self._rows[row][1] = self._answer
        self.dataChanged.emit(self.index(row, 0), self.index(row, 0), [Qt.UserRole + 1])
        self.conversationChanged.emit()

    @Slot(int, str)
    def _on_finished(self, number, error):
        if number != self._request_number or not self.busy:
            return
        _, turn, user = self._active
        self._active = None
        if error or not self._answer.strip():
            self._failed = turn
            self._status = error or "模型没有返回正文，可以重试。"
        else:
            self._turns.extend((user, {"role": "assistant", "content": self._answer}))
        self.changed.emit()

    @Slot()
    def stop(self):
        if self._active:
            self._active[0].set()
            self._on_finished(self._request_number, "已停止生成。")

    @Slot()
    def newChat(self):
        self.stop()
        self.beginResetModel()
        self._rows.clear()
        self._turns.clear()
        self._failed = None
        self._status = self._answer = self._quote = self._source = ""
        self.endResetModel()
        self.changed.emit()
