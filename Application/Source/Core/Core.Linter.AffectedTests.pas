/// <summary>--affected-tests: statt der Prüfung die Tests, die eine Änderung gegenüber der Basis betrifft.</summary>
/// <remarks>
/// Host-Rolle Core: --affected-tests (#1353). Statt der Prüfung die DUnitX-Tests, die eine Änderung gegenüber
/// der Basis betrifft, mit --units die Testunits, die diese Units einbinden (#4053); Ziel ist das Testprojekt
/// (.dproj), die Projektgruppe (.groupproj) oder ein Ordner.</remarks>
unit Core.Linter.AffectedTests;

interface

uses
  Atlas.Common.Configuration.Contract,
  Core.CommandLine,
  Core.Linter.Host,
  Atlas.Common.Documents.Contract;

type
  TLinterAffectedTests = class
  public
    const
      /// <summary>Alle Tests nötig (eine Datei nicht zuzuordnen, Testprogramm geändert, Analyse unvollständig).
      /// </summary>
      cExitAllTests = 2;
    /// <summary>Betroffene Tests als text, json oder dunitx (--format) auf stdout bzw. in --output. Exit-Code 0;
    /// 2, wenn alle Tests nötig sind; 3 bei Fehlern oder mit tests.affected = false.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer; static;
    /// <summary>Testprogramme: das Ziel bzw. die Projekte der Gruppe, sonst testUnits.project, sonst alle
    /// DUnitX-Programme unter AAllFiles.</summary>
    class function ProgramsOf(const ATarget, AConfigRoot: string; const ASettings: TServerSettings;
      const AAllFiles: TArray<string>; const AEncodings: IFileEncodings): TArray<string>; static;
  end;

implementation

uses
  Core.WorkspaceGroup,
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Diagnostics.CheckProfile,
  Atlas.Common.Findings.Output,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Testing.AffectedTests.Report,
  Atlas.Common.Testing.AffectedTests.Types,
  Core.Bootstrap,
  Core.AffectedTests,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.Files,
  Core.Linter.Index,
  Atlas.Common.Localization.Texts,
  Core.VersionControlChanges,
  Atlas.Common.Semantics.References,
  Atlas.Common.Semantics.References.Settings,
  Atlas.Common.Testing.Settings,
  Atlas.Common.Testing.TestUnits.Settings;

type
{$SCOPEDENUMS ON}
  TLinterAffectedText = (TurnOn, FormatInvalid, UnitsOrBase);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterAffectedText] of TAtlasText = (
    (De: '%s; einschalten mit "tests": {"affected": true}'; En: '%s; turn on with "tests": {"affected": true}'),
    (De: '--affected-tests kennt --format text, json, dunitx und fpclist, nicht "%s"';
    En: '--affected-tests knows --format text, json, dunitx and fpclist, not "%s"'),
    (De: '--affected-tests: --units und die Basis "%s" schließen sich aus';
    En: '--affected-tests: --units and the base "%s" exclude each other'));

/// <summary>Hauptdateien der Projekte der Gruppe AGroupFile.</summary>
function GroupPrograms(const AGroupFile: string; const ASettings: TServerSettings;
  const AEncodings: IFileEncodings): TArray<string>;
var
  mProject: string;
begin
  Result := nil;
  for mProject in TCoreBootstrap.LoadGroup(TPath.GetFullPath(AGroupFile), AEncodings, nil) do
  begin
    Result := Result + [TLinterFiles.MainSourceOf(mProject, ASettings, AEncodings)];
  end;
end;

{ TLinterAffectedTests }

class function TLinterAffectedTests.ProgramsOf(const ATarget, AConfigRoot: string; const ASettings: TServerSettings;
  const AAllFiles: TArray<string>; const AEncodings: IFileEncodings): TArray<string>;
var
  mReadText: TReferenceReadText;
begin
  mReadText := TCoreAffectedTests.FileReader(AEncodings);
  if SameText(ExtractFileExt(ATarget), '.dproj') then
  begin
    Result := TArray<string>.Create(TLinterFiles.MainSourceOf(ATarget, ASettings, AEncodings));
  end
  else if SameText(ExtractFileExt(ATarget), '.groupproj') then
  begin
    Result := TCoreAffectedTests.TestPrograms(GroupPrograms(ATarget, ASettings, AEncodings), mReadText);
  end
  else if TTestUnitSettings.From(ASettings).Project <> '' then
  begin
    Result := TArray<string>.Create(ChangeFileExt(TPath.GetFullPath(TPath.Combine(AConfigRoot,
      TTestUnitSettings.From(ASettings).Project)), '.dpr'));
  end
  else
  begin
    Result := TCoreAffectedTests.TestPrograms(AAllFiles, mReadText);
  end;
end;

/// <summary>Auftrag der Analyse: Dateien der Gruppe, Testprogramme und der Testbereich.</summary>
function RequestOf(AGroup: TCoreWorkspaceGroup; const ASettings: TServerSettings; const APrograms: TArray<string>;
  const AReadText: TReferenceReadText): TAffectedRequest;
begin
  Result := Default(TAffectedRequest);
  Result.Files := AGroup.AllFiles;
  Result.TestPrograms := APrograms;
  Result.Options := TImpactOptions.Default;
  Result.Options.References := TReferenceSettings.From(ASettings);
  Result.Options.Tests := TCoreAffectedTests.TestScope(TTestUnitSettings.From(ASettings).Pattern, APrograms, AReadText);
end;

/// <summary>Testunits zu --units über den Uses-Graphen von AGroup, über alle Ebenen (#4053); Exception mit dem
/// Grund bei unbekannten Units.</summary>
function AnalyzeUnits(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget;
  const ASettings: TServerSettings; AGroup: TCoreWorkspaceGroup; const AHost: TCoreLinterHost): TAffectedResult;
var
  mReadText: TReferenceReadText;
  mRequest: TAffectedRequest;
  mError: string;
begin
  mReadText := TCoreAffectedTests.FileReader(AHost.Encodings);
  mRequest := RequestOf(AGroup, ASettings, TLinterAffectedTests.ProgramsOf(ATarget.Target, ATarget.ConfigRoot,
    ASettings, AGroup.AllFiles, AHost.Encodings), mReadText);
  if not TCoreAffectedTests.ForUnits(AGroup.UsesGraph, AOptions.UnitFilter, 0, ATarget.ConfigRoot,
    mRequest.Options.Tests, Result, mError) then
  begin
    raise EArgumentException.Create(mError);
  end;
end;

/// <summary>Analyse über den Index von AGroup gegenüber --affected-base.</summary>
function Analyze(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget; const ASettings: TServerSettings;
  AGroup: TCoreWorkspaceGroup; const AHost: TCoreLinterHost): TAffectedResult;
var
  mReadText: TReferenceReadText;
  mQuery: TCoreAffectedQuery;
  mAccess: TCoreVcsAccess;
  mResolver: TNameResolver;
  mRequest: TAffectedRequest;
begin
  mReadText := TCoreAffectedTests.FileReader(AHost.Encodings);
  mRequest := RequestOf(AGroup, ASettings, TLinterAffectedTests.ProgramsOf(ATarget.Target, ATarget.ConfigRoot,
    ASettings, AGroup.AllFiles, AHost.Encodings), mReadText);
  mQuery := Default(TCoreAffectedQuery);
  mQuery.WorkingDir := ATarget.ConfigRoot;
  mQuery.Base := AOptions.AffectedBase;
  mQuery.IncludeUncommitted := AOptions.IncludeUncommitted;
  // Über eine Variable halten: Detect gibt einen Probelauf frei, bevor es den nächsten startet.
  mAccess := AHost.Vcs();
  mResolver := TNameResolver.Create(AGroup.Index, AGroup.UnitLoader());
  try
    mResolver.Namespaces := AGroup.Main.State.Namespaces;
    Result := TCoreAffectedTests.Run(mAccess, ASettings, mQuery,
      TCoreAffectedSources.New(mResolver, AGroup.Index, mReadText,
      AGroup.Main.State.SourceFunc(AGroup.Index)), mRequest, nil);
  finally
    mResolver.Free;
  end;
end;

/// <summary>Ausgabe und Exit-Code. Mit dunitx auf stdout nur das Argument; der Bericht mit Gründen für Menschen
/// auf stderr (pre-commit-Hook, CI-Protokoll).</summary>
function Finish(const AOptions: TCommandLineOptions; var AFound: TAffectedResult; AFormat: TAffectedFormat;
  const ARoot: string): Integer;
var
  mOutput, mArgument: string;
begin
  if (AFormat = TAffectedFormat.DUnitX) and not TAffectedReport.DUnitXArgument(AFound, mArgument) then
  begin
    // Zu viele Namen für eine Befehlszeile: dann ohne --run alle.
    AFound.All := True;
    AFound.AllReason := TCoreAffectedTests.TooManyForRun;
  end;
  if AFormat = TAffectedFormat.FpcList then
  begin
    mOutput := TAffectedReport.FpcList(AFound, TAffectedFpcLists.Load(ARoot));
  end
  else
  begin
    mOutput := TAffectedReport.Render(AFound, AFormat);
  end;
  if AFormat = TAffectedFormat.DUnitX then
  begin
    TLinterOutput.Error(TrimRight(TAffectedReport.ToText(AFound)));
    if mOutput <> '' then
    begin
      mOutput := mOutput + sLineBreak;
    end;
  end;
  TLinterOutput.Write(AOptions, mOutput);
  Result := TFindingsOutput.cExitClean;
  if AFound.All then
  begin
    Result := TLinterAffectedTests.cExitAllTests;
  end;
end;

/// <summary>Einstellungen, Index und Analyse; Exit-Code.</summary>
function Report(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget; AFormat: TAffectedFormat;
  const AHost: TCoreLinterHost): Integer;
var
  mSettings: TServerSettings;
  mGroup: TCoreWorkspaceGroup;
  mTimings: TCheckTimings;
  mFound: TAffectedResult;
begin
  mSettings := TLinterSettings.Load(ATarget.ConfigRoot);
  if not TTestsSettings.From(mSettings).Affected then
  begin
    TLinterOutput.Error(cTexts[TLinterAffectedText.TurnOn].Fmt([TCoreAffectedTests.OffMessage]));
    Exit(TFindingsOutput.cExitFailure);
  end;
  AHost.Encodings.SetFolder(ATarget.ConfigRoot, mSettings.DefaultEncoding);
  // Zeiten nur für --timings beim Prüfen; hier unbenutzt.
  mTimings := Default(TCheckTimings);
  mGroup := TLinterIndex.Load(AOptions, ATarget.ConfigRoot, mTimings, nil, AHost);
  try
    if AOptions.UnitFilter <> nil then
    begin
      mFound := AnalyzeUnits(AOptions, ATarget, mSettings, mGroup, AHost);
    end
    else
    begin
      mFound := Analyze(AOptions, ATarget, mSettings, mGroup, AHost);
    end;
    Result := Finish(AOptions, mFound, AFormat, ATarget.ConfigRoot);
  finally
    TLinterIndex.Release(mGroup);
  end;
end;

/// <summary>Format aus AOptions; False mit Meldung auf stderr bei einem unbekannten und bei --units neben einer Basis:
/// Eine der beiden Angaben bliebe sonst unbemerkt ohne Wirkung.</summary>
function ArgumentsValid(const AOptions: TCommandLineOptions; out AFormat: TAffectedFormat): Boolean;
begin
  Result := TAffectedReport.TryParseFormat(AOptions.FormatText, AFormat);
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterAffectedText.FormatInvalid].Fmt([AOptions.FormatText]));
  end
  else if (AOptions.UnitFilter <> nil) and (AOptions.AffectedBase <> '') then
  begin
    TLinterOutput.Error(cTexts[TLinterAffectedText.UnitsOrBase].Fmt([AOptions.AffectedBase]));
    Result := False;
  end;
end;

class function TLinterAffectedTests.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost):
  Integer;
var
  mFormat: TAffectedFormat;
  mTarget: TLinterTarget;
begin
  TLinterOutput.Warnings(AOptions);
  if not ArgumentsValid(AOptions, mFormat) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  if not TLinterTarget.ResolveOrCurrent(AOptions.CheckTarget, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    Result := Report(AOptions, mTarget, mFormat, AHost);
  except
    on E: Exception do
    begin
      TLinterOutput.Error(E.Message);
      Result := TFindingsOutput.cExitFailure;
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.AffectedTests', cTexts);

end.
