unit Atlas.IDE.Workbench.Access;

// Befehle von Base für die Editor-Funktionen (#2929): Rückgängig/Wiederholen (IAtlasUndoCommands), Suchen im
// Ergebnisfenster (IAtlasResultsCommands), das Fenster „Atlas-Prüfung“ (IAtlasProblemsCommands) und die Befunde
// der Dateien (IAtlasProblemStore), Sprünge im Verlauf und zwischen Austrittspunkten (IAtlasNavigationCommands) und
// die Debugwerte im Hover (IAtlasDebugValueLookup).
// Atlas.IDE.CodeInsight.Composition.Editor setzt die Quellen beim Start (Use) und nimmt sie beim Abbau zurück.
// Ohne Quelle tun die Befehle nichts, Abfragen liefern False bzw. nichts. Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.Undo,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.Navigation,
  Atlas.IDE.Base.Foundation.DebugValues;

type
  TAtlasUndoCommands = class
  private class var
    FSource: IAtlasUndoCommands;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasUndoCommands); static;
    /// <summary>Letzte Änderung von Atlas rückgängig machen.</summary>
    class procedure UndoLast; static;
    /// <summary>Zuletzt rückgängig gemachte Änderung wiederholen.</summary>
    class procedure RedoLast; static;
  end;

  TAtlasResultsCommands = class
  private class var
    FSource: IAtlasResultsCommands;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasResultsCommands); static;
    /// <summary>Verwendungen des Symbols am Cursor im Ergebnisfenster.</summary>
    class procedure FindReferences; static;
    /// <summary>Implementierungen des Symbols am Cursor im Ergebnisfenster.</summary>
    class procedure FindImplementations; static;
    /// <summary>Aufrufdiagramm erlaubt? Ohne Quelle False.</summary>
    class function CallDiagramAllowed: Boolean; static;
    /// <summary>Aufrufdiagramm der Routine am Cursor.</summary>
    class procedure ShowCallDiagram; static;
    /// <summary>Auswirkungen anzeigen erlaubt? Ohne Quelle False.</summary>
    class function ImpactAllowed: Boolean; static;
    /// <summary>Auswirkungen des Symbols am Cursor.</summary>
    class procedure ShowImpact; static;
    /// <summary>Verwendungen von AName an der Stelle (0-basiert); ADone erhält die Zahl der Treffer.</summary>
    class procedure ShowReferences(const AFileName: string; ALine, ACharacter: Integer; const AName: string;
      const ADone: TProc<Integer>); static;
  end;

  TAtlasProblemsCommands = class
  private class var
    FSource: IAtlasProblemsCommands;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasProblemsCommands); static;
    /// <summary>Fenster „Atlas-Prüfung“ zeigen.</summary>
    class procedure ShowWindow; static;
    /// <summary>Nächster bzw. vorheriger Befund im sichtbaren Fenster; ohne Quelle False.</summary>
    class function StepWindow(AForward: Boolean): Boolean; static;
    /// <summary>Obere Datei jetzt prüfen.</summary>
    class procedure CheckFileNow; static;
  end;

  TAtlasEditorProblems = class
  private class var
    FSource: IAtlasProblemStore;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasProblemStore); static;
    /// <summary>Läuft ein Controller mit Problemspeicher? Ohne Quelle False.</summary>
    class function Available: Boolean; static;
    /// <summary>Wächst mit jeder Änderung; -1 ohne Quelle oder Controller.</summary>
    class function Version: Integer; static;
    /// <summary>Alle Befunde der Datei.</summary>
    class function ForFile(const AFileName: string): TArray<TAtlasProblem>; static;
    /// <summary>Stand der Befunde der Datei; 0 ohne Eintrag.</summary>
    class function Stamp(const AFileName: string): Integer; static;
    /// <summary>Zeile ALine (0-basiert) des geprüften Textes; False, wenn er nicht bekannt ist.</summary>
    class function LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean; static;
    /// <summary>Inaktive {$IFDEF}-Zweige der Datei.</summary>
    class function Inactive(const AFileName: string): TArray<TAtlasProblem>; static;
    /// <summary>Ungenutzte uses-Einträge der Datei.</summary>
    class function UnusedUses(const AFileName: string): TArray<TAtlasProblem>; static;
    /// <summary>Spalten inaktiver Bereiche in der Zeile (0-basiert).</summary>
    class function InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
      static;
    /// <summary>Spalten ungenutzter uses-Einträge in der Zeile (0-basiert).</summary>
    class function UsesSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>; static;
    /// <summary>Spalten verschiebbarer uses-Einträge in der Zeile (0-basiert).</summary>
    class function MovableSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
      static;
  end;

  TAtlasNavigationCommands = class
  private class var
    FSource: IAtlasNavigationCommands;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasNavigationCommands); static;
    /// <summary>Im Verlauf zurück springen.</summary>
    class procedure GoBack; static;
    /// <summary>Im Verlauf vor springen.</summary>
    class procedure GoForward; static;
    /// <summary>Zur letzten Änderung springen.</summary>
    class procedure GoLastEdit; static;
    /// <summary>Gibt es einen Schritt zurück? Ohne Quelle False.</summary>
    class function CanGoBack: Boolean; static;
    /// <summary>Gibt es einen Schritt vor? Ohne Quelle False.</summary>
    class function CanGoForward: Boolean; static;
    /// <summary>Zum nächsten (ABackward: vorherigen) Austrittspunkt; ohne Quelle False.</summary>
    class function TryExitPointJump(ABackward: Boolean): Boolean; static;
  end;

  TAtlasDebugValues = class
  private class var
    FSource: IAtlasDebugValueLookup;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasDebugValueLookup); static;
    /// <summary>Angemeldete Quelle der Debugwerte; nil ohne Quelle oder Modul.</summary>
    class function Current: IAtlasDebugValueSource; static;
    /// <summary>Ist mit einer Quelle ein Prozess angehalten?</summary>
    class function Stopped: Boolean; static;
    /// <summary>Ergänzungen des Debuggers zum Wert im Hover; False ohne Quelle oder Modul.</summary>
    class function Details(out ADetails: IAtlasDebugValueDetails): Boolean; static;
  end;

implementation

{ TAtlasUndoCommands }

class procedure TAtlasUndoCommands.Use(const ASource: IAtlasUndoCommands);
begin
  FSource := ASource;
end;

class procedure TAtlasUndoCommands.UndoLast;
begin
  if FSource <> nil then
  begin
    FSource.UndoLast;
  end;
end;

class procedure TAtlasUndoCommands.RedoLast;
begin
  if FSource <> nil then
  begin
    FSource.RedoLast;
  end;
end;

{ TAtlasResultsCommands }

class procedure TAtlasResultsCommands.Use(const ASource: IAtlasResultsCommands);
begin
  FSource := ASource;
end;

class procedure TAtlasResultsCommands.FindReferences;
begin
  if FSource <> nil then
  begin
    FSource.FindReferences;
  end;
end;

class procedure TAtlasResultsCommands.FindImplementations;
begin
  if FSource <> nil then
  begin
    FSource.FindImplementations;
  end;
end;

class function TAtlasResultsCommands.CallDiagramAllowed: Boolean;
begin
  Result := (FSource <> nil) and FSource.CallDiagramAllowed;
end;

class procedure TAtlasResultsCommands.ShowCallDiagram;
begin
  if FSource <> nil then
  begin
    FSource.ShowCallDiagram;
  end;
end;

class function TAtlasResultsCommands.ImpactAllowed: Boolean;
begin
  Result := (FSource <> nil) and FSource.ImpactAllowed;
end;

class procedure TAtlasResultsCommands.ShowImpact;
begin
  if FSource <> nil then
  begin
    FSource.ShowImpact;
  end;
end;

class procedure TAtlasResultsCommands.ShowReferences(const AFileName: string; ALine, ACharacter: Integer;
  const AName: string; const ADone: TProc<Integer>);
begin
  if FSource <> nil then
  begin
    FSource.ShowReferences(AFileName, ALine, ACharacter, AName, ADone);
  end;
end;

{ TAtlasProblemsCommands }

class procedure TAtlasProblemsCommands.Use(const ASource: IAtlasProblemsCommands);
begin
  FSource := ASource;
end;

class procedure TAtlasProblemsCommands.ShowWindow;
begin
  if FSource <> nil then
  begin
    FSource.ShowWindow;
  end;
end;

class function TAtlasProblemsCommands.StepWindow(AForward: Boolean): Boolean;
begin
  Result := (FSource <> nil) and FSource.StepWindow(AForward);
end;

class procedure TAtlasProblemsCommands.CheckFileNow;
begin
  if FSource <> nil then
  begin
    FSource.CheckFileNow;
  end;
end;

{ TAtlasEditorProblems }

class procedure TAtlasEditorProblems.Use(const ASource: IAtlasProblemStore);
begin
  FSource := ASource;
end;

class function TAtlasEditorProblems.Available: Boolean;
begin
  Result := (FSource <> nil) and FSource.Available;
end;

class function TAtlasEditorProblems.Version: Integer;
begin
  Result := -1;
  if FSource <> nil then
  begin
    Result := FSource.Version;
  end;
end;

class function TAtlasEditorProblems.ForFile(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.ForFile(AFileName);
  end;
end;

class function TAtlasEditorProblems.Stamp(const AFileName: string): Integer;
begin
  Result := 0;
  if FSource <> nil then
  begin
    Result := FSource.Stamp(AFileName);
  end;
end;

class function TAtlasEditorProblems.LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
begin
  AText := '';
  Result := (FSource <> nil) and FSource.LineText(AFileName, ALine, AText);
end;

class function TAtlasEditorProblems.Inactive(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.Inactive(AFileName);
  end;
end;

class function TAtlasEditorProblems.UnusedUses(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.UnusedUses(AFileName);
  end;
end;

class function TAtlasEditorProblems.InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer):
  TArray<TAtlasColumnSpan>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.InactiveSpans(AFileName, ALine, ATabWidth);
  end;
end;

class function TAtlasEditorProblems.UsesSpans(const AFileName: string; ALine, ATabWidth: Integer):
  TArray<TAtlasColumnSpan>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.UsesSpans(AFileName, ALine, ATabWidth);
  end;
end;

class function TAtlasEditorProblems.MovableSpans(const AFileName: string; ALine, ATabWidth: Integer):
  TArray<TAtlasColumnSpan>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.MovableSpans(AFileName, ALine, ATabWidth);
  end;
end;

{ TAtlasNavigationCommands }

class procedure TAtlasNavigationCommands.Use(const ASource: IAtlasNavigationCommands);
begin
  FSource := ASource;
end;

class procedure TAtlasNavigationCommands.GoBack;
begin
  if FSource <> nil then
  begin
    FSource.GoBack;
  end;
end;

class procedure TAtlasNavigationCommands.GoForward;
begin
  if FSource <> nil then
  begin
    FSource.GoForward;
  end;
end;

class procedure TAtlasNavigationCommands.GoLastEdit;
begin
  if FSource <> nil then
  begin
    FSource.GoLastEdit;
  end;
end;

class function TAtlasNavigationCommands.CanGoBack: Boolean;
begin
  Result := (FSource <> nil) and FSource.CanGoBack;
end;

class function TAtlasNavigationCommands.CanGoForward: Boolean;
begin
  Result := (FSource <> nil) and FSource.CanGoForward;
end;

class function TAtlasNavigationCommands.TryExitPointJump(ABackward: Boolean): Boolean;
begin
  Result := (FSource <> nil) and FSource.TryExitPointJump(ABackward);
end;

{ TAtlasDebugValues }

class procedure TAtlasDebugValues.Use(const ASource: IAtlasDebugValueLookup);
begin
  FSource := ASource;
end;

class function TAtlasDebugValues.Current: IAtlasDebugValueSource;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.Source;
  end;
end;

class function TAtlasDebugValues.Stopped: Boolean;
var
  mSource: IAtlasDebugValueSource;
begin
  mSource := Current;
  Result := (mSource <> nil) and mSource.Stopped;
end;

class function TAtlasDebugValues.Details(out ADetails: IAtlasDebugValueDetails): Boolean;
begin
  ADetails := nil;
  Result := (FSource <> nil) and FSource.Details(ADetails);
end;

end.
