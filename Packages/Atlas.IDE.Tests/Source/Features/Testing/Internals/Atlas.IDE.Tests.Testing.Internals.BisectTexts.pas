/// <summary>Zeilen der Meldungsansicht und Angaben für das Fenster der Suche nach dem Verursacher.</summary>
/// <remarks>
/// Zeilen und Fenster der Suche nach dem Verursacher (#2400), ohne VCL, Windows und Open Tools API, auch unter FPC
/// prüfbar: Aus dem Stand der Suche (Atlas.IDE.Tests.Testing.Internals.Bisect) entstehen die Zeilen der Meldungsansicht
/// (Beginn, je Lauf eine, Ergebnis) und, bei einem Verursacher oder einer Gruppe, die Angaben für das Fenster
/// (Atlas.IDE.Tests.Testing.Contract.Bisect). Der Ablauf in der IDE (Testing.Internals.BisectRun) schreibt sie
/// nur
/// noch hin.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BisectTexts;

interface

uses
  Atlas.IDE.Tests.Testing.Internals.Bisect,
  Atlas.IDE.Tests.Testing.Contract.Bisect;

type
  /// <summary>Ergebnis einer beendeten Suche für die Ausgabe.</summary>
  TAtlasBisectReport = record
    /// <summary>Zeile für die Meldungsansicht.</summary>
    Line: string;
    /// <summary>Es gibt einen Verursacher oder eine Gruppe: Das Fenster zeigt sie (Info).</summary>
    HasWindow: Boolean;
    Info: TAtlasBisectInfo;
  end;

  TAtlasBisectTexts = class
  public const
    /// <summary>So viele Namen stehen in einer Zeile der Meldungsansicht, danach „…“.</summary>
    cLineNames = 8;
  private
    /// <summary>Namen ANames durch Komma getrennt, höchstens cLineNames, dahinter die Zahl der übrigen.</summary>
    class function NamesText(const ANames: TArray<string>): string; static;
  public
    /// <summary>„3:40 min“.</summary>
    class function TimeText(ASeconds: Integer): string; static;
    /// <summary>Beginn der Suche: Zieltest, Zahl der Tests davor, erwartete Läufe.</summary>
    class function Started(ASearch: TAtlasTestBisect): string; static;
    /// <summary>Zeile zum nächsten Lauf: der Zieltest allein oder die Menge der Tests davor.</summary>
    class function StepLine(ASearch: TAtlasTestBisect): string; static;
    /// <summary>Die Tests nach dem Zieltest kommen hinzu, weil die Reihenfolge im Bericht nicht stimmte.</summary>
    class function WidenedLine(const ATarget: string): string; static;
    /// <summary>Zeile und Fenster zum Ausgang der beendeten Suche ASearch nach ASeconds Sekunden.</summary>
    class function Report(ASearch: TAtlasTestBisect; ASeconds: Integer): TAtlasBisectReport; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Internals.BisectGroup,
  Atlas.IDE.Tests.Testing.Internals.Texts;

{ TAtlasBisectTexts }

class function TAtlasBisectTexts.TimeText(ASeconds: Integer): string;
var
  mSeconds: Integer;
begin
  mSeconds := ASeconds;
  if mSeconds < 0 then
  begin
    mSeconds := 0;
  end;
  Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectTime, [mSeconds div 60, mSeconds mod 60]);
end;

class function TAtlasBisectTexts.NamesText(const ANames: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(ANames) do
  begin
    if mIndex >= cLineNames then
    begin
      Result := Result + ', …';
      Break;
    end;
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + ANames[mIndex];
  end;
end;

class function TAtlasBisectTexts.Started(ASearch: TAtlasTestBisect): string;
begin
  Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectStarted, [ASearch.Target, ASearch.Candidates,
    ASearch.Planned]);
end;

class function TAtlasBisectTexts.StepLine(ASearch: TAtlasTestBisect): string;
begin
  if ASearch.Step = TAtlasBisectStep.Alone then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectRunAlone, [ASearch.Runs + 1, ASearch.Planned]);
    Exit;
  end;
  Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectRunSet, [ASearch.Runs + 1, ASearch.Planned,
    ASearch.CurrentCount]);
end;

class function TAtlasBisectTexts.WidenedLine(const ATarget: string): string;
begin
  Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectWidened, [ATarget]);
end;

class function TAtlasBisectTexts.Report(ASearch: TAtlasTestBisect; ASeconds: Integer): TAtlasBisectReport;
var
  mTime: string;
begin
  Result := Default(TAtlasBisectReport);
  mTime := TimeText(ASeconds);
  case ASearch.Outcome of
    TAtlasBisectOutcome.Culprit:
      begin
        Result.HasWindow := True;
        Result.Line := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectCulprit, [ASearch.Target, ASearch.Culprits[0],
          ASearch.Runs, mTime]);
        Result.Info.Summary := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectCulpritText, [ASearch.Target,
          ASearch.Culprits[0]]);
      end;
    TAtlasBisectOutcome.Group:
      begin
        Result.HasWindow := True;
        Result.Line := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectGroup, [ASearch.Target,
          Length(ASearch.Culprits), NamesText(ASearch.Culprits), ASearch.Runs, mTime]);
        Result.Info.Summary := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectGroupText, [ASearch.Target,
          Length(ASearch.Culprits)]);
      end;
    TAtlasBisectOutcome.FailsAlone:
      Result.Line := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectFailsAlone, [ASearch.Target]);
    TAtlasBisectOutcome.NotReproducible:
      Result.Line := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectNotReproducible, [ASearch.Target,
        ASearch.Candidates]);
    TAtlasBisectOutcome.NoPredecessors:
      Result.Line := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectNoPredecessors, [ASearch.Target]);
    TAtlasBisectOutcome.Unstable:
      Result.Line := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectUnstable, [NamesText(ASearch.Culprits),
        ASearch.Target]);
    TAtlasBisectOutcome.Cancelled:
      Result.Line := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectCancelled, [ASearch.Runs]);
    TAtlasBisectOutcome.Running:
      ;
  end;
  if Result.HasWindow then
  begin
    Result.Info.Culprits := ASearch.Culprits;
    Result.Info.Stats := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.BisectStats, [ASearch.Runs, mTime]);
  end;
end;

end.
