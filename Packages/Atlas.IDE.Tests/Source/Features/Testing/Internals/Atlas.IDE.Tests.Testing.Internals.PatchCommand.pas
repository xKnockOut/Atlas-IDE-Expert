/// <summary>Befehl „Geänderter Code ohne Test“: geänderte Zeilen mit dem Abdeckungsbericht schneiden.</summary>
/// <remarks>
/// Befehl „Geänderter Code ohne Test“ (#2405): fragt den laufenden Server im Hintergrund (atlas/changedLines für den
/// Arbeitsbereich der Datei im oberen Editor, Basis und Tage nach problems.newCode.base und problems.newCode.days),
/// schneidet die geänderten Zeilen mit dem geladenen Abdeckungsbericht und schreibt die Zusammenfassung („Geänderter
/// Code gegenüber main: 41 Zeilen in 3 Units, 33 abgedeckt (80 %)“) und je Unit eine Zeile in die Meldungsansicht;
/// bei Lücken springt die Zeile zur ersten nicht abgedeckten Zeile. Ist ein Bericht älter als die Änderung, steht
/// „Abdeckung veraltet“ dabei: Atlas führt selbst keinen Abdeckungslauf aus, die Meldung sagt, wie der Bericht
/// neu entsteht und geladen wird.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.PatchCommand;

interface

uses
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tests.Testing.Internals.PatchCoverage,
  Atlas.IDE.Tests.Testing.Internals.OutputCommand;

type
  /// <summary>Unterbau (Ausgabe, Scope, Stand der späten Antwort) in TAtlasIdeOutputCommand.</summary>
  TAtlasIdePatchCoverage = class(TAtlasIdeOutputCommand)
  private
    /// <summary>Antwort AJson von atlas/changedLines lesen und auswerten; ohne Antwort eine Meldung.</summary>
    procedure Answered(const AJson: string);
    /// <summary>Abdeckung der geänderten Zeilen AChanges messen und die Zusammenfassung ausgeben.</summary>
    procedure Report(const AChanges: TAtlasPatchChanges);
    /// <summary>Je Unit eine Zeile und je Lücke eine anklickbare Zeile ausgeben.</summary>
    procedure ReportUnits(const AResult: TAtlasPatchResult);
  public
    /// <summary>Befehl sichtbar: „Testabdeckung“ (tests.coverage) an.</summary>
    class function Wanted(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>Befehl „Geänderter Code ohne Test“.</summary>
    procedure Run;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Tests.Testing.Internals.CoverageMarks,
  Atlas.IDE.Tests.Testing.Internals.PatchTexts,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.Plugin.Settings.Access;

const
  // git und svn dürfen bei großen Arbeitskopien dauern; der Server begrenzt sich selbst.
  cTimeoutMs = 60000;

function UriToPath(AUri: string): string;
begin
  Result := TLspSessionJson.UriToPath(AUri);
end;

/// <summary>Quelltext im oberen Editor, dessen Arbeitsbereich gefragt wird; '' ohne.</summary>
function TopSource: string;
var
  mFile: string;
  mLine: Integer;
begin
  Result := '';
  if TAtlasTestsHost.Ide.TopEditor(mFile, mLine) then
  begin
    Result := mFile;
  end;
end;

{ TAtlasIdePatchCoverage }

class function TAtlasIdePatchCoverage.Wanted(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := ASettings.Enabled and ASettings.TestCoverage;
end;

procedure TAtlasIdePatchCoverage.Answered(const AJson: string);
var
  mChanges: TAtlasPatchChanges;
begin
  FState.Busy := False;
  if (AJson = '') or not TAtlasChangedLines.FromJson(AJson, UriToPath, mChanges) then
  begin
    FOutput.Say(TAtlasPatchStrings.Text(TAtlasPatchTextId.Failed));
  end
  else
  begin
    Report(mChanges);
  end;
  FOutput.ShowView;
end;

procedure TAtlasIdePatchCoverage.ReportUnits(const AResult: TAtlasPatchResult);
var
  mUnit: TAtlasPatchUnit;
  mFileName: string;
begin
  for mUnit in AResult.Units do
  begin
    if Length(mUnit.Missing) = 0 then
    begin
      FOutput.Say(TAtlasPatchStrings.UnitLine(mUnit));
    end
    else
    begin
      FOutput.Jump(mUnit.FileName, TAtlasPatchStrings.UnitLine(mUnit), mUnit.Missing[0].First, 0);
    end;
  end;
  for mFileName in AResult.Unmeasured do
  begin
    FOutput.Jump(mFileName, TAtlasPatchStrings.Fmt(TAtlasPatchTextId.UnitUnmeasured, [ExtractFileName(mFileName)]),
      0, 0);
  end;
end;

procedure TAtlasIdePatchCoverage.Report(const AChanges: TAtlasPatchChanges);
var
  mResult: TAtlasPatchResult;
begin
  mResult := TAtlasPatchCoverage.Measure(AChanges, TAtlasTestsCoverageMarks.LinesOf,
    TAtlasTestsCoverageMarks.SourceNewer);
  if mResult.Total = 0 then
  begin
    FOutput.Say(TAtlasPatchStrings.Text(TAtlasPatchTextId.Nothing));
  end
  else
  begin
    FOutput.Say(TAtlasPatchStrings.Title(AChanges, mResult));
  end;
  ReportUnits(mResult);
  if AChanges.Substituted then
  begin
    FOutput.Say(TAtlasPatchStrings.Text(TAtlasPatchTextId.SvnNoBranch));
  end;
  if mResult.Stale then
  begin
    FOutput.Say(TAtlasPatchStrings.Text(TAtlasPatchTextId.Stale));
  end;
end;

procedure TAtlasIdePatchCoverage.Run;
var
  mSettings: TAtlasPluginSettings;
  mFileName: string;
  mSelf: TAtlasIdePatchCoverage;
  mState: IInterface;
begin
  if FState.Busy then
  begin
    Exit;
  end;
  mFileName := TopSource;
  if not TAtlasTestsCoverageMarks.Loaded then
  begin
    FOutput.Say(TAtlasPatchStrings.Text(TAtlasPatchTextId.NoReport));
    FOutput.ShowView;
    Exit;
  end;
  if mFileName = '' then
  begin
    FOutput.Say(TAtlasPatchStrings.Text(TAtlasPatchTextId.NoFile));
    FOutput.ShowView;
    Exit;
  end;
  mSettings := TAtlasSettings.Current;
  mSelf := Self;
  mState := FStateRef;
  FState.Busy := Assigned(FScopeOf) and TAtlasTestsHost.RunRequestAsync(FScopeOf(), TAtlasFeature.Build,
    TAtlasTestsServerRequest.Create(TAtlasChangedLines.cMethod,
    TAtlasChangedLines.Params(TLspSessionJson.PathToUri(mFileName), mSettings.ProblemsNewCodeBase,
    mSettings.ProblemsNewCodeDays, True), cTimeoutMs, CancelledFor(mState)),
    procedure(AJson: string)
    begin
      // Der Befehl kann vor der Antwort gehen (Modul abgemeldet): dann nichts mehr anfassen (Regel 3).
      if IsAlive(mState) then
      begin
        mSelf.Answered(AJson);
      end;
    end);
  if FState.Busy then
  begin
    FOutput.Say(TAtlasPatchStrings.Text(TAtlasPatchTextId.Running));
  end
  else
  begin
    FOutput.Say(TAtlasPatchStrings.Text(TAtlasPatchTextId.NoServer));
  end;
  FOutput.ShowView;
end;

end.
