/// <summary>Entscheidungen des Fensters „Variablen“, ohne IDE prüfbar.</summary>
/// <remarks>
/// Entscheidungen des Fensters „Variablen“ (#853), ohne IDE prüfbar (#1967): Text unten im Fenster (ohne Server,
/// Anzahl, Stand der Suche), vorige Zeile für atlas.server.debugVariables und ob ein Ausdruck als neue Überwachung
/// taugt. Die IDE (Atlas.IDE.Debugger.Debug.Hosting.Variables) liest den Halt, fragt den Server und zeigt an.</remarks>
unit Atlas.IDE.Debugger.Debug.VariablesFlow;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Contract.Variables;

{$SCOPEDENUMS ON}

type
  TAtlasVariablesFlow = class
  public
    /// <summary>Text unten für den Reiter ATab mit ACount Zeilen: ohne Server (nicht im Reiter Überwachung) der
    /// Hinweis, ohne Suche die Anzahl, sonst der Stand der Suche ASearch.</summary>
    class function Status(const ASearch: IAtlasVariableSearch; ATab: TAtlasVariablesTab; ACount: Integer;
      ASearchDone, AHasServer: Boolean): TAtlasVariablesStatus; static;
    /// <summary>Zeile des vorigen Halts für den Server: nur in derselben Datei, sonst -1.</summary>
    class function PreviousLine(const APreviousFile: string; APreviousLine: Integer;
      const AFileName: string): Integer; static;
    /// <summary>Taugt AExpression als neue Überwachung in AWatches (nicht leer, noch nicht da)?</summary>
    class function CanAddWatch(const AWatches: IAtlasEvalList; const AExpression: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasVariablesFlow }

class function TAtlasVariablesFlow.Status(const ASearch: IAtlasVariableSearch; ATab: TAtlasVariablesTab;
  ACount: Integer; ASearchDone, AHasServer: Boolean): TAtlasVariablesStatus;
begin
  Result := Default(TAtlasVariablesStatus);
  Result.Count := ACount;
  Result.Evaluations := ASearch.Evaluations;
  Result.Hits := ASearch.HitCount;
  if not AHasServer and (ATab <> TAtlasVariablesTab.Watch) then
  begin
    Result.Kind := TAtlasVariablesStatusKind.NoServer;
  end
  else if not ASearch.Active then
  begin
    Result.Kind := TAtlasVariablesStatusKind.Count;
  end
  else if not ASearchDone then
  begin
    Result.Kind := TAtlasVariablesStatusKind.Searching;
  end
  else if ASearch.Truncated then
  begin
    Result.Kind := TAtlasVariablesStatusKind.Truncated;
  end
  else
  begin
    Result.Kind := TAtlasVariablesStatusKind.Hits;
  end;
end;

class function TAtlasVariablesFlow.PreviousLine(const APreviousFile: string; APreviousLine: Integer;
  const AFileName: string): Integer;
begin
  Result := -1;
  if SameText(APreviousFile, AFileName) then
  begin
    Result := APreviousLine;
  end;
end;

class function TAtlasVariablesFlow.CanAddWatch(const AWatches: IAtlasEvalList; const AExpression: string): Boolean;
begin
  Result := (Trim(AExpression) <> '') and (AWatches.Find(Trim(AExpression)) = nil);
end;

end.
