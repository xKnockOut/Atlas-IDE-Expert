/// <summary>--merge-risks: statt der Prüfung die Fehler, die erst beim Zusammenführen zweier Branches
/// entstehen.</summary>
/// <remarks>
/// Host-Rolle Core: --merge-risks (#3637). Index und Einstellungen kommen wie bei --check aus dem Projekt, dem Ordner
/// oder der Datei aus --check (Standard: aktueller Ordner); der Lauf selbst (Prüfregeln, Git) kommt als
/// TLinterMergeRiskRun von der Shell und ist derselbe wie bei get_merge_risks.</remarks>
unit Core.Linter.MergeRisks;

interface

uses
  Core.CommandLine,
  Core.Linter.Host,
  Core.MergeRisks,
  Core.WorkspaceGroup;

type
  /// <summary>Lauf über den fertigen Index von AGroup; Fehler stehen im Ergebnis.</summary>
  TLinterMergeRiskRun = reference to function(AGroup: TCoreWorkspaceGroup; const ARequest: TMergeRiskRequest):
    TMergeRiskResult;

  /// <summary>--merge-risks des Linters: Bericht und Exit-Code.</summary>
  TLinterMergeRisks = class
  public
    const
      /// <summary>Ebenen der Nutzer ohne --depth, wie bei get_merge_risks.</summary>
      cDefaultDepth = 1;
    /// <summary>Bericht als text oder json (--format) auf stdout bzw. in --output; Exit-Code nach ExitCodeOf, 3 auch
    /// bei ungültigen Angaben (auch jedem Format außer text und json), fehlendem Ziel aus --check und unfertigem
    /// Index.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost;
      const ARun: TLinterMergeRiskRun): Integer; static;
    /// <summary>1 bei neuen Fehlern oder Textkonflikten, 3, wenn die Prüfung nicht oder nicht für alle Units möglich
    /// war (Fehler, Git zu alt, Index ohne RTL, mehr als TMergeRisks.cMaxUnits Units), sonst 0.</summary>
    class function ExitCodeOf(const AResult: TMergeRiskResult): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Diagnostics.CheckProfile,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Core.Linter.Index,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.VcsProjects;

type
{$SCOPEDENUMS ON}
  /// <summary>Meldungen zu ungültigen Angaben.</summary>
  TLinterMergeRiskText = (DepthInvalid, FormatInvalid);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterMergeRiskText] of TAtlasText = (
    (De: '--depth erwartet eine Zahl von 0 bis %d, nicht "%s"'; En: '--depth expects a number from 0 to %d, not "%s"'),
    (De: '--merge-risks: --format erwartet text oder json, nicht "%s"';
    En: '--merge-risks: --format expects text or json, not "%s"'));

/// <summary>Tiefe aus --depth; False mit Meldung auf stderr bei anderem Text als 0 bis TMergeRisks.cMaxDepth.</summary>
function TryDepth(const AText: string; out ADepth: Integer): Boolean;
begin
  ADepth := TLinterMergeRisks.cDefaultDepth;
  Result := (AText = '') or (TryStrToInt(AText, ADepth) and (ADepth >= 0) and (ADepth <= TMergeRisks.cMaxDepth));
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterMergeRiskText.DepthInvalid].Fmt([TMergeRisks.cMaxDepth, AText]));
  end;
end;

/// <summary>Ist AText ein Format des Berichts (leer, text oder json)? Sonst False mit Meldung auf stderr.</summary>
function FormatValid(const AText: string): Boolean;
begin
  Result := (AText = '') or SameText(AText, 'text') or SameText(AText, 'json');
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterMergeRiskText.FormatInvalid].Fmt([AText]));
  end;
end;

/// <summary>Bericht des Laufs: JSON immer in die Ausgabe, Text nur vom geprüften Stand, sonst auf stderr.</summary>
procedure WriteReport(const AOptions: TCommandLineOptions; const AResult: TMergeRiskResult);
begin
  if AOptions.CheckFormat = TFindingsFormat.Json then
  begin
    TLinterOutput.Write(AOptions, TMergeRisks.Json(AResult));
  end
  else if AResult.Status = TMergeRiskStatus.Done then
  begin
    TLinterOutput.Write(AOptions, TrimRight(TMergeRisks.Text(AResult)) + sLineBreak);
  end
  else
  begin
    TLinterOutput.Error(TrimRight(TMergeRisks.Text(AResult)));
  end;
end;

/// <summary>Index des Ziels, Lauf und Ausgabe; Exit-Code. ARequest hat Tiefe, Branch und Ziel der Befehlszeile.
/// </summary>
function Report(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost; const ARun: TLinterMergeRiskRun;
  const ATarget: TLinterTarget; ARequest: TMergeRiskRequest): Integer;
var
  mOptions: TCommandLineOptions;
  mGroup: TCoreWorkspaceGroup;
  mTimings: TCheckTimings;
  mResult: TMergeRiskResult;
begin
  mOptions := AOptions;
  mOptions.CheckTarget := ATarget.Target;
  // Zeiten nur für --timings beim Prüfen; hier unbenutzt.
  mTimings := Default(TCheckTimings);
  mGroup := TLinterIndex.Load(mOptions, ATarget.ConfigRoot, mTimings, nil, AHost);
  try
    // Mit halbem Index wären Befunde falsch; die Meldung dazu schreibt TLinterIndex.
    if not mGroup.WaitForIndex(0) then
    begin
      Exit(TFindingsOutput.cExitFailure);
    end;
    ARequest.Folder := ATarget.ConfigRoot;
    ARequest.MainBranch := TCoreVcsProjects.MainBranchFor(mGroup.Main.Configuration.Settings.VcsProjects,
      ATarget.ConfigRoot);
    mResult := ARun(mGroup, ARequest);
  finally
    TLinterIndex.Release(mGroup);
  end;
  WriteReport(AOptions, mResult);
  Result := TLinterMergeRisks.ExitCodeOf(mResult);
end;

{ TLinterMergeRisks }

class function TLinterMergeRisks.ExitCodeOf(const AResult: TMergeRiskResult): Integer;
begin
  Result := TFindingsOutput.cExitClean;
  if AResult.Status <> TMergeRiskStatus.Done then
  begin
    Result := TFindingsOutput.cExitFailure;
  end
  else if (AResult.Findings <> nil) or (AResult.Conflicts <> nil) then
  begin
    Result := TFindingsOutput.cExitFindings;
  end
  else if not AResult.CheckAvailable or (AResult.Omitted > 0) then
  begin
    Result := TFindingsOutput.cExitFailure;
  end;
end;

class function TLinterMergeRisks.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost;
  const ARun: TLinterMergeRiskRun): Integer;
var
  mTarget: TLinterTarget;
  mRequest: TMergeRiskRequest;
begin
  Result := TFindingsOutput.cExitFailure;
  TLinterOutput.Warnings(AOptions);
  mRequest := Default(TMergeRiskRequest);
  mRequest.Branch := AOptions.MergeBranch;
  mRequest.Target := AOptions.MergeTarget;
  if not TryDepth(AOptions.MergeDepthText, mRequest.Depth) or not FormatValid(AOptions.FormatText) or
    not TLinterTarget.ResolveOrCurrent(AOptions.CheckTarget, mTarget) then
  begin
    Exit;
  end;
  try
    Result := Report(AOptions, AHost, ARun, mTarget, mRequest);
  except
    on E: Exception do
    begin
      TLinterOutput.Error(E.Message);
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.MergeRisks', cTexts);

end.
