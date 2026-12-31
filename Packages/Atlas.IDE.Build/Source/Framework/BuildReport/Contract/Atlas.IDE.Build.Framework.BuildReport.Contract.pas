/// <summary>Datentypen des Berichts über Compilermeldungen: Builds je Ziel, gruppierte Meldungen, neu und
/// behoben.</summary>
/// <remarks>
/// Bericht über Compilermeldungen (#518), Vertrag ohne VCL und Open Tools API: die Datentypen, die der Verlauf der
/// Builds (Atlas.IDE.Build.Framework.BuildReport.History) liefert und das Fenster „Compilermeldungen“ zeigt. Ein Build
/// eines Ziels, der Bericht aus dem jüngsten Stand je Ziel gegen den davor: Meldungen mit der Liste ihrer Ziele,
/// gruppiert nach Unit, Meldungsnummer oder Schweregrad, dazu „neu“ und „behoben“ gegenüber dem vorigen Build.
/// </remarks>
unit Atlas.IDE.Build.Framework.BuildReport.Contract;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract;

type
  /// <summary>Wonach die Meldungen gruppiert werden.</summary>
  TAtlasMessageGrouping = (ByUnit, ByCode, BySeverity);

  /// <summary>Verhältnis zum vorigen Build desselben Ziels.</summary>
  TAtlasMessageChange = (Unchanged, Added, Fixed);

  TAtlasSeverities = set of TAtlasCompilerSeverity;

  /// <summary>Urteil über die Dauer eines Builds (#570, Rechnung:
  /// Atlas.IDE.Build.Framework.BuildReport.Assessment).</summary>
  TAtlasSlowBuildVerdict = record
    Slow: Boolean;
    /// <summary>Median der Vergleichsbuilds in ms; 0 ohne Urteil.</summary>
    MedianMs: Int64;
    /// <summary>Zahl der Vergleichsbuilds.</summary>
    Samples: Integer;
    /// <summary>Dauer des neuen Builds im Verhältnis zum Median in Prozent (250 = 2,5-fach); 0 ohne Urteil.</summary>
    Percent: Integer;
  end;

  /// <summary>Ein Build eines Projekts für ein Ziel.</summary>
  TAtlasBuildRecord = record
    Time: TDateTime;
    Project: string;
    Platform: string;
    Configuration: string;
    DurationMs: Int64;
    /// <summary>Art des Builds (Make, Build, …); nur gleiche Arten sind vergleichbar (#570).</summary>
    Kind: TAtlasCompileKind;
    /// <summary>Wer den Build anstieß: '' = Benutzer, sonst Auftraggeber (z. B. "internal-fix" bei einem Neubau von
    /// Atlas, #570).</summary>
    RequestedBy: string;
    Succeeded: Boolean;
    /// <summary>Fehler einschließlich fataler.</summary>
    Errors: Integer;
    Warnings: Integer;
    Hints: Integer;
    /// <summary>Nur bei den letzten beiden Builds eines Ziels; sonst leer.</summary>
    Messages: TArray<TAtlasCompilerMessage>;
    /// <summary>Plattform und Konfiguration als Schlüssel des Ziels („Win32|Debug“).</summary>
    function Target: string;
    /// <summary>Build aus den Meldungen, dem Projekt des Compiles und dem Ergebnis; zählt Fehler, Warnungen und
    /// Hinweise.</summary>
    class function Create(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean; ATime: TDateTime): TAtlasBuildRecord; static;
  end;

  /// <summary>Wahrscheinlicher Folgefehler (#560): die Meldung, aus der er sich ergibt.</summary>
  TAtlasFollowUp = record
    /// <summary>False: Ursache oder unabhängige Meldung.</summary>
    IsFollowUp: Boolean;
    CauseFile: string;
    /// <summary>1-basiert.</summary>
    CauseLine: Integer;
    CauseCode: string;
  end;

  /// <summary>Zeile, in der die Routine beginnt, die Zeile ALine von AFileName enthält; 0 = unbekannt.</summary>
  TAtlasRoutineStart = reference to function(const AFileName: string; ALine: Integer): Integer;

  /// <summary>Text der Datei AFileName, wie der Compiler ihn sah (Editorpuffer vor Platte); '' = nicht lesbar.
  /// </summary>
  TAtlasRoutineText = reference to function(const AFileName: string): string;

  TAtlasReportItem = record
    Message: TAtlasCompilerMessage;
    /// <summary>Folgefehler einer anderen Meldung des Builds (#560); nur bei Fehlern.</summary>
    FollowUp: TAtlasFollowUp;
    /// <summary>Ziele (Plattformen), in denen die Meldung vorkommt bzw. (behoben) vorkam; alphabetisch.</summary>
    Targets: TArray<string>;
    Change: TAtlasMessageChange;
    /// <summary>Die Ziele mit „, “ verbunden.</summary>
    function TargetsText: string;
  end;

  TAtlasReportGroup = record
    /// <summary>Schlüssel der Gruppe (groß geschrieben; bei BySeverity die Ordnungszahl); '' für Meldungen ohne
    /// Datei bzw. Nummer.</summary>
    Key: string;
    /// <summary>Anzeigename: Dateiname der Unit, Meldungsnummer; '' ohne; bei BySeverity der Schweregrad auf
    /// Englisch (TAtlasCompilerMessages.SeverityText).</summary>
    Title: string;
    /// <summary>Schweregrad der Gruppe bei BySeverity; sonst der höchste in der Gruppe.</summary>
    Severity: TAtlasCompilerSeverity;
    Items: TArray<TAtlasReportItem>;
  end;

  TAtlasReportFilter = record
    /// <summary>Teil von Datei, Nummer, Text oder Ziel; Groß- und Kleinschreibung egal; '' = alles.</summary>
    Text: string;
    Severities: TAtlasSeverities;
    /// <summary>Nur neue und behobene Meldungen.</summary>
    OnlyChanges: Boolean;
    /// <summary>Alles zeigen: Fehler, Warnungen und Hinweise, ohne Suchtext.</summary>
    class function All: TAtlasReportFilter; static;
    /// <summary>Passt AItem zum Filter?</summary>
    function Accepts(const AItem: TAtlasReportItem): Boolean;
  end;

  TAtlasMessageReport = record
    Project: string;
    Grouping: TAtlasMessageGrouping;
    /// <summary>Meldungen des jetzigen Stands nach Filter, gruppiert; ohne die behobenen.</summary>
    Groups: TArray<TAtlasReportGroup>;
    /// <summary>Behoben seit dem vorigen Build, nach Filter.</summary>
    Fixed: TArray<TAtlasReportItem>;
    /// <summary>Meldungen des jetzigen Stands vor dem Filter.</summary>
    Total: Integer;
    /// <summary>Meldungen in Groups.</summary>
    Shown: Integer;
    /// <summary>Neue Meldungen vor dem Filter.</summary>
    AddedCount: Integer;
    /// <summary>Behobene Meldungen vor dem Filter.</summary>
    FixedCount: Integer;
    /// <summary>Wahrscheinliche Folgefehler unter den Meldungen des jetzigen Stands vor dem Filter (#560).</summary>
    FollowUpCount: Integer;
    /// <summary>Gibt es mindestens ein Ziel mit einem Build davor? Sonst ist nichts neu oder behoben.</summary>
    Comparable: Boolean;
    /// <summary>Zeit des jüngsten Builds im Stand bzw. des jüngsten verglichenen davor; 0 ohne.</summary>
    CurrentTime: TDateTime;
    PreviousTime: TDateTime;
    /// <summary>Namen der Ziele des Stands: Plattform, bei mehreren Konfigurationen mit ihr.</summary>
    Targets: TArray<string>;
  end;

implementation

uses
  System.StrUtils;

{ TAtlasBuildRecord }

function TAtlasBuildRecord.Target: string;
begin
  Result := Platform + '|' + Configuration;
end;

class function TAtlasBuildRecord.Create(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded: Boolean; ATime: TDateTime): TAtlasBuildRecord;
var
  mMessage: TAtlasCompilerMessage;
begin
  Result := Default(TAtlasBuildRecord);
  Result.Time := ATime;
  Result.Project := AProject.FileName;
  Result.Platform := AProject.Platform;
  Result.Configuration := AProject.Configuration;
  Result.DurationMs := AProject.DurationMs;
  Result.Kind := AProject.Kind;
  Result.RequestedBy := AProject.RequestedBy;
  Result.Succeeded := ASucceeded;
  Result.Messages := Copy(AMessages);
  for mMessage in AMessages do
  begin
    if (mMessage.Severity = TAtlasCompilerSeverity.Error) or (mMessage.Severity = TAtlasCompilerSeverity.Fatal) then
    begin
      Inc(Result.Errors);
    end
    else if mMessage.Severity = TAtlasCompilerSeverity.Warning then
    begin
      Inc(Result.Warnings);
    end
    else if mMessage.Severity = TAtlasCompilerSeverity.Hint then
    begin
      Inc(Result.Hints);
    end;
  end;
end;

{ TAtlasReportItem }

function TAtlasReportItem.TargetsText: string;
begin
  Result := string.Join(', ', Targets);
end;

{ TAtlasReportFilter }

class function TAtlasReportFilter.All: TAtlasReportFilter;
begin
  Result := Default(TAtlasReportFilter);
  Result.Severities := [TAtlasCompilerSeverity.Hint, TAtlasCompilerSeverity.Warning, TAtlasCompilerSeverity.Error,
    TAtlasCompilerSeverity.Fatal];
end;

function TAtlasReportFilter.Accepts(const AItem: TAtlasReportItem): Boolean;
var
  mQuery: string;
begin
  Result := AItem.Message.Severity in Severities;
  if Result and OnlyChanges then
  begin
    Result := AItem.Change <> TAtlasMessageChange.Unchanged;
  end;
  mQuery := Trim(Text);
  if Result and (mQuery <> '') then
  begin
    Result := ContainsText(AItem.Message.FileName, mQuery) or ContainsText(AItem.Message.Code, mQuery) or
      ContainsText(AItem.Message.Text, mQuery) or ContainsText(AItem.TargetsText, mQuery);
  end;
end;

end.
