/// <summary>Entscheidungen der Herkunft eingereihter Methoden (#859) außerhalb von Aufrufstellen und Ablage, ohne IDE
/// prüfbar (#1967).</summary>
/// <remarks>
/// Welche Dateien Atlas nach Aufrufstellen durchsucht, wann ein Halt neu zugeordnet wird, wie die Herkunft gemeldet
/// wird und welcher Rahmen sich öffnen lässt. Atlas.IDE.Debugger.Debug.Hosting.AsyncOrigin fragt Debugger, Projekt und
/// Fenster.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.AsyncOriginFlow;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.AsyncOrigin;

type
  TAtlasOriginReport = Atlas.IDE.Debugger.Debug.Contract.AsyncOrigin.TAtlasOriginReport;

  TAtlasAsyncOriginFlow = class
  public
    /// <summary>Quelltext des Projekts, in dem Aufrufstellen stehen können (.pas, .dpr)?</summary>
    class function IsSource(const AFileName: string): Boolean; static;
    /// <summary>Neu zuordnen? Weitere Halte desselben Threads (AThreadId) an derselben Stelle (ASite) behalten die
    /// Zuordnung (AHas, AShownThread, AShownSite).</summary>
    class function Reassigns(AHas: Boolean; AShownThread: Cardinal; AShownSite: Integer; AThreadId: Cardinal;
      ASite: Integer): Boolean; static;
    /// <summary>Halt an einer Aufrufstelle gleich fortsetzen? Nur wenn allein der Haltepunkt von Atlas (AOwn) hielt: an
    /// der Zeile kein anderer (AForeign), dort endet kein Schritt (AAfterStep) und kein „Bis hier ausführen“
    /// (ARunTarget).</summary>
    class function ResumesAtSite(AOwn, AForeign, AAfterStep, ARunTarget: Boolean): Boolean; static;
    /// <summary>Wie die Herkunft gemeldet wird: gefunden oder nicht, und ob das Fenster „Aufrufstapel“ sie schon
    /// zeigt.</summary>
    class function ReportOf(AFound, ACallStackShown: Boolean): TAtlasOriginReport; static;
    /// <summary>Rahmen zur Zeile AItemId des Ergebnisfensters; -1 ohne Herkunft (AFound) oder außerhalb von ACount.
    /// </summary>
    class function FrameOf(AFound: Boolean; const AItemId: string; ACount: Integer): Integer; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasAsyncOriginFlow }

class function TAtlasAsyncOriginFlow.IsSource(const AFileName: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.pas') or SameText(ExtractFileExt(AFileName), '.dpr');
end;

class function TAtlasAsyncOriginFlow.Reassigns(AHas: Boolean; AShownThread: Cardinal; AShownSite: Integer;
  AThreadId: Cardinal; ASite: Integer): Boolean;
begin
  Result := not (AHas and (AShownThread = AThreadId) and (AShownSite = ASite));
end;

class function TAtlasAsyncOriginFlow.ResumesAtSite(AOwn, AForeign, AAfterStep, ARunTarget: Boolean): Boolean;
begin
  Result := AOwn and not (AForeign or AAfterStep or ARunTarget);
end;

class function TAtlasAsyncOriginFlow.ReportOf(AFound, ACallStackShown: Boolean): TAtlasOriginReport;
begin
  if not AFound then
  begin
    Result := TAtlasOriginReport.None;
  end
  else if ACallStackShown then
  begin
    Result := TAtlasOriginReport.Title;
  end
  else
  begin
    Result := TAtlasOriginReport.Results;
  end;
end;

class function TAtlasAsyncOriginFlow.FrameOf(AFound: Boolean; const AItemId: string; ACount: Integer): Integer;
begin
  Result := StrToIntDef(AItemId, -1);
  if not AFound or (Result < 0) or (Result >= ACount) then
  begin
    Result := -1;
  end;
end;

end.
