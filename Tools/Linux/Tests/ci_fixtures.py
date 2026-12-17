"""Gemeinsame Hilfen der Tests für Tools/CI (#4056): Skripte laden und aufgezeichnete Antworten der GitHub-API
(Ordner fixtures/ci) statt Netz. Die Antworten sind echte, auf die benutzten Felder gekürzte Aufzeichnungen."""
import importlib.util
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
FIXTURES = os.path.join(HERE, 'fixtures', 'ci')
REPO = 'repos/xknockout/atlas-ide-expert'


def load_script(file_name, module_name):
    spec = importlib.util.spec_from_file_location(module_name, os.path.join(HERE, '..', '..', 'CI', file_name))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def fixture_text(name):
    with open(os.path.join(FIXTURES, name), encoding='utf-8') as f:
        return f.read()


def fixture_json(name):
    return json.loads(fixture_text(name))


class FakeApi:
    """Liefert je API-Pfad eine aufgezeichnete Antwort (Dateiname in fixtures/ci, Objekt, Bytes oder eine Ausnahme,
    die der Aufruf auslöst; eine Liste liefert ihre Einträge nacheinander). Unbekannte Pfade sind ein Fehler im Test.
    Schreibende Aufrufe landen in sent."""

    def __init__(self, answers):
        self.answers = answers
        self.calls = []
        self.sent = []

    def _answer(self, path):
        self.calls.append(path)
        if path not in self.answers:
            raise AssertionError('Unerwarteter API-Aufruf: ' + path)
        value = self.answers[path]
        if isinstance(value, list):
            value = value.pop(0) if len(value) > 1 else value[0]
        if isinstance(value, Exception):
            raise value
        if isinstance(value, str) and value.endswith(('.json', '.txt')):
            return fixture_text(value)
        return value

    def json(self, path):
        value = self._answer(path)
        return json.loads(value) if isinstance(value, str) else value

    def text(self, path):
        return self._answer(path)

    def binary(self, path):
        return self._answer(path)

    def send(self, method, path, body):
        self.sent.append((method, path, body))
        return self._answer(method + ' ' + path)
