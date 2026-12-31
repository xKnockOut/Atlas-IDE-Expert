/// <summary>Teil der Kompositionswurzel für das Änderungsprotokoll über mehrere Dateien (#721).</summary>
/// <remarks>
/// Hält TAtlasIdeUndo, solange das Feature „Undo“ läuft, und reicht die Befehle an Menü, Palette, Tasten und das
/// Anwenden von Änderungen des Servers weiter. Ohne laufendes Protokoll tun sie nichts. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Shell.Composition.Undo;

interface

uses
  Atlas.Plugin.Undo.Contract;

/// <summary>Änderungsprotokoll mit Ziel und Sicherung aus dem Kern anlegen.</summary>
procedure StartUndo;
/// <summary>Änderungsprotokoll freigeben; gesicherte Sätze bleiben.</summary>
procedure StopUndo;
/// <summary>Läuft das Änderungsprotokoll?</summary>
function UndoStarted: Boolean;
/// <summary>undo.multiFile* neu übernehmen.</summary>
procedure ApplyUndoSettings;
/// <summary>Die Aktion AAction mit den geänderten Dateien AFiles protokollieren.</summary>
procedure RecordChange(const AAction: string; const AFiles: TArray<TAtlasFileChange>);
/// <summary>Letzte Atlas-Änderung zurücknehmen.</summary>
procedure UndoLastChange;
/// <summary>Zuletzt zurückgenommene Atlas-Änderung wiederherstellen.</summary>
procedure RedoLastChange;
/// <summary>Liste „Atlas-Änderungen“ im Ergebnisfenster zeigen.</summary>
procedure ShowChangeList;

implementation

uses
  System.SysUtils,
  Atlas.ToolsApi.Undo.Changes,
  Atlas.IDE.Base.Shell.Composition.HostAdapters,
  Atlas.IDE.Base.Shell.Composition.Session;

var
  /// <summary>Laufendes Änderungsprotokoll; nil ohne.</summary>
  GUndo: TAtlasIdeUndo;

procedure StartUndo;
begin
  if GUndo = nil then
  begin
    GUndo := TAtlasIdeUndo.Create(NewUndoTarget, NewUndoStore, Warnings(), GuardLogs());
  end;
end;

procedure StopUndo;
begin
  FreeAndNil(GUndo);
end;

function UndoStarted: Boolean;
begin
  Result := GUndo <> nil;
end;

procedure ApplyUndoSettings;
begin
  if GUndo <> nil then
  begin
    GUndo.ApplySettings;
  end;
end;

procedure RecordChange(const AAction: string; const AFiles: TArray<TAtlasFileChange>);
begin
  if GUndo <> nil then
  begin
    GUndo.Add(AAction, AFiles);
  end;
end;

procedure UndoLastChange;
begin
  if GUndo <> nil then
  begin
    GUndo.UndoLast;
  end;
end;

procedure RedoLastChange;
begin
  if GUndo <> nil then
  begin
    GUndo.RedoLast;
  end;
end;

procedure ShowChangeList;
begin
  if GUndo <> nil then
  begin
    GUndo.ShowList;
  end;
end;

end.
