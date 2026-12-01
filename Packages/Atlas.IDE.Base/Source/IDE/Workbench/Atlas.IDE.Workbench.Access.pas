unit Atlas.IDE.Workbench.Access;

// Befehle von Base für die Editor-Funktionen (#2929): Rückgängig/Wiederholen (IAtlasUndoCommands), Suchen im
// Ergebnisfenster (IAtlasResultsCommands) und das Fenster „Atlas-Prüfung“ (IAtlasProblemsCommands).
// Atlas.IDE.CodeInsight.Composition.Editor setzt die Quellen beim Start (Use) und nimmt sie beim Abbau zurück.
// Ohne Quelle tun die Befehle nichts, Abfragen liefern False. Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Undo,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.Problems;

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

end.
