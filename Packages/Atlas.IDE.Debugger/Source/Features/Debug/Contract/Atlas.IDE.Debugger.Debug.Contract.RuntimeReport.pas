/// <summary>Leck- und Absturzberichte im Editor als Vertrag: Bericht, Stapel, Rahmen, Befehle des Servers und
/// Logik.</summary>
/// <remarks>
/// Leck- und Absturzberichte im Editor (#74) als Vertrag für Logik und Hosting (#3093): Bericht, Stapel, Rahmen, die
/// Befehle des Servers und die Logik IAtlasDebugRuntimeReportLogic. Gerechnet wird in
/// Atlas.IDE.Debugger.Debug.Internals.RuntimeReport; das Hosting erreicht sie über TAtlasDebugRuntimeReportSlot
/// (Atlas.IDE.Debugger.Debug.Hosting.RunLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.RuntimeReport;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueDrafts;

const
  /// <summary>Befehl des Servers: Bericht lesen und Markierungen setzen.</summary>
  cAtlasRuntimeReportCommand = 'atlas.server.runtimeReport';
  /// <summary>Befehl des Servers: Markierungen entfernen.</summary>
  cAtlasRuntimeReportClearCommand = 'atlas.server.runtimeReport.clear';

type
  {$SCOPEDENUMS ON}
  TAtlasRuntimeReportKind = (None, Leaks, Crash);
  /// <summary>Stand der Map: keine, fehlt, ohne EXE nicht geprüft, passt, passt nicht.</summary>
  TAtlasRuntimeMapStatus = (None, Missing, Unchecked, Matches, Differs);

  {$SCOPEDENUMS OFF}

  TAtlasRuntimeFrame = record
    /// <summary>Hex mit $ oder ''.</summary>
    Address: string;
    Module: string;
    UnitName: string;
    Routine: string;
    /// <summary>Zeile ab 1; 0 ohne.</summary>
    Line: Integer;
    /// <summary>Datei im Projekt; '' außerhalb.</summary>
    FileName: string;
    /// <summary>„Unit.Routine“, ohne doppelten Unitnamen; sonst Adresse und Modul.</summary>
    function Location: string;
  end;

  TAtlasRuntimeStack = record
    Name: string;
    /// <summary>Nur Lecks: instance, string, unknown.</summary>
    LeakKind: string;
    Count: Integer;
    Size: Int64;
    Crashed: Boolean;
    /// <summary>Index der Erzeugungs- bzw. Absturzstelle in Frames; -1 ohne.</summary>
    Site: Integer;
    Frames: TArray<TAtlasRuntimeFrame>;
  end;

  TAtlasRuntimeReport = record
    Kind: TAtlasRuntimeReportKind;
    Source: string;
    Title: string;
    MapStatus: TAtlasRuntimeMapStatus;
    MapName: string;
    /// <summary>Zahl der Diagnosen, die der Server an Stellen im Projekt gehängt hat.</summary>
    Diagnostics: Integer;
    ExceptionClass: string;
    ExceptionMessage: string;
    Address: string;
    Module: string;
    Stacks: TArray<TAtlasRuntimeStack>;
  end;

  /// <summary>Stand des letzten lokalen Builds (build.sourceInfo); leere Felder unbekannt.</summary>
  TAtlasRuntimeBuildState = record
    /// <summary>Projekt (.dproj).</summary>
    Project: string;
    Platform: string;
    Branch: string;
    Commit: string;
    /// <summary>Mit nicht eingecheckten Änderungen gebaut.</summary>
    Dirty: Boolean;
  end;

  /// <summary>Logik des Laufzeitberichts für das Hosting.</summary>
  IAtlasDebugRuntimeReportLogic = interface
    ['{776DEEC7-1596-4338-8C0F-2DD388E99601}']
    /// <summary>Argumente des Befehls für Projekt und Text des Berichts.</summary>
    function Arguments(const AProject, AText: string): string;
    /// <summary>Argumente zum Entfernen der Markierungen.</summary>
    function ClearArguments(const AProject: string): string;
    /// <summary>Bericht aus der Antwort; False bei unlesbarer Antwort.</summary>
    function FromJson(const AJson: string; out AReport: TAtlasRuntimeReport): Boolean;
    /// <summary>Empfänger für die Antwort auf eine neue Anfrage: Er ruft ADone nur, solange danach keine weitere
    /// gestellt ist. Der Server löst Berichte nebenläufig auf, ein großer kann nach einem kleinen fertig
    /// werden.</summary>
    function NewestOnly(const ADone: TProc<string>): TProc<string>;
    /// <summary>Stapel des Berichts mit einem Eintrag „Issue anlegen …“; leer ohne Anbieter ADrafts (#2643).</summary>
    function IssueStacks(const ADrafts: IAtlasIssueDrafts; const AReport: TAtlasRuntimeReport): TArray<Integer>;
    /// <summary>Entwurf zum Stapel AStack bei ADrafts öffnen; ohne Anbieter nichts.</summary>
    procedure OpenIssue(const ADrafts: IAtlasIssueDrafts; const AReport: TAtlasRuntimeReport; AStack: Integer;
      const ABuild: TAtlasRuntimeBuildState);
  end;

implementation

uses
  System.StrUtils;

{ TAtlasRuntimeFrame }

function TAtlasRuntimeFrame.Location: string;
begin
  Result := Routine;
  if (UnitName <> '') and (Routine = '') then
  begin
    Result := UnitName;
  end
  else if (UnitName <> '') and not StartsText(UnitName + '.', Routine) then
  begin
    Result := UnitName + '.' + Routine;
  end;
  if Result = '' then
  begin
    Result := Trim(Address + ' ' + Module);
  end;
end;

end.
