/// <summary>Quellen des Dialogs „An Issue anhängen …“, die aus der IDE kommen: Bericht des Debuggers und
/// Startprojekt.</summary>
/// <remarks>
/// Quellen des Dialogs „An Issue anhängen …“ (#1276), die aus der IDE kommen (das Bild des Formulars im Designer
/// liefert Atlas.IDE.Tracker.Issues.Hosting.DesignerImage):
/// - aus dem Bericht des Debuggers (#1455, von der Shell aus der Registry der Module): der
///   debuggte Prozess, das gestartete Projekt, die Debug-Notiz (#582) und der
///   Exception-Verlauf (#517).
/// Ohne Modul, das eine Debug-Sitzung kennt, liefern die Abfragen leere Werte.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.Attach.Sources;

interface

uses
  Atlas.IDE.Base.Foundation.DebugReport;

type
  TAtlasIdeAttachSources = record
  public const
    /// <summary>Höchstens so viele Einträge des Exception-Verlaufs.</summary>
    cMaxExceptions = 20;
  public
    /// <summary>Kennung des debuggten Prozesses; 0 ohne.</summary>
    class function ProcessId(const AReport: IAtlasDebugReportSource): Cardinal; static;
    /// <summary>Beim Debuggen das gestartete Projekt; '' ohne.</summary>
    class function LaunchProject(const AReport: IAtlasDebugReportSource): string; static;
    /// <summary>Debug-Notiz des aktuellen Halts mit Dateiname; False, wenn das Programm nicht angehalten ist oder
    /// kein Modul eine Debug-Sitzung kennt.</summary>
    class function DebugNote(const AReport: IAtlasDebugReportSource;
      out AMarkdown, AFileName: string): Boolean; static;
    /// <summary>Exception-Verlauf der Sitzung als Text, neueste zuerst; '' ohne Einträge.</summary>
    class function ExceptionsText(const AReport: IAtlasDebugReportSource;
      out ACount: Integer): string; static;
  end;

implementation

{ TAtlasIdeAttachSources }

class function TAtlasIdeAttachSources.ProcessId(const AReport: IAtlasDebugReportSource): Cardinal;
begin
  Result := 0;
  if AReport <> nil then
  begin
    Result := AReport.DebuggedProcessId;
  end;
end;

class function TAtlasIdeAttachSources.LaunchProject(const AReport: IAtlasDebugReportSource): string;
begin
  Result := '';
  if AReport <> nil then
  begin
    Result := AReport.LaunchProject;
  end;
end;

class function TAtlasIdeAttachSources.DebugNote(const AReport: IAtlasDebugReportSource;
  out AMarkdown, AFileName: string): Boolean;
begin
  AMarkdown := '';
  AFileName := '';
  Result := (AReport <> nil) and AReport.DebugNote(AMarkdown, AFileName);
end;

class function TAtlasIdeAttachSources.ExceptionsText(const AReport: IAtlasDebugReportSource;
  out ACount: Integer): string;
begin
  Result := '';
  ACount := 0;
  if AReport <> nil then
  begin
    Result := AReport.ExceptionsText(cMaxExceptions, ACount);
  end;
end;

end.
