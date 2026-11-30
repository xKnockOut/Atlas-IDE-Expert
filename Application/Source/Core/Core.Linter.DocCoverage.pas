unit Core.Linter.DocCoverage;

// Host-Rolle Core: --doc-coverage <Pfad> (#2428). Doku-Abdeckung der Dateien des Ziels (Package, Ordner oder Unit
// wie bei --check) mit dem Symbolindex wie --check und --query; Bericht als Markdown (--format text, Vorgabe) oder
// JSON (--format json) auf stdout bzw. in --output. --fail-on <Prozent> setzt eine Untergrenze: darunter Exit-Code 1.
// Sichtbarkeit public, Doku am Rumpf nach hints.xmlDocAtBody, 20 Lücken im Bericht.

interface

uses
  Core.CommandLine,
  Core.Linter.Host;

type
  TLinterDocCoverage = class
  public
    /// <summary>Exit-Code 0; 1 unter der Untergrenze aus --fail-on; 3 bei Aufruffehlern.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer; static;
    /// <summary>Untergrenze aus --fail-on: "80", "80%" oder "72.5" (0 bis 100); '' = keine (AMinimum -1). False
    /// bei anderem Text.</summary>
    class function TryParseMinimum(const AText: string; out AMinimum: Double): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Diagnostics.CheckProfile,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.DocCoverage.Analysis,
  Atlas.Common.DocCoverage.Report,
  Atlas.Common.Localization.Texts,
  Core.WorkspaceGroup,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.Files,
  Core.Linter.Index;

{$SCOPEDENUMS ON}

type
  TLinterDocCoverageText = (Formats, Minimum, Below);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterDocCoverageText] of TAtlasText = (
    (De: '--doc-coverage gibt es mit --format text (Standard) oder json';
    En: '--doc-coverage exists with --format text (default) or json'),
    (De: '--fail-on erwartet bei --doc-coverage eine Untergrenze in Prozent (0 bis 100), nicht "%s"';
    En: '--fail-on expects a lower limit in percent (0 to 100) with --doc-coverage, not "%s"'),
    (De: 'Doku-Abdeckung %.1f %% liegt unter der Untergrenze %.1f %%';
    En: 'Documentation coverage %.1f %% is below the lower limit %.1f %%'));

class function TLinterDocCoverage.TryParseMinimum(const AText: string; out AMinimum: Double): Boolean;
var
  mText: string;
  mFormat: TFormatSettings;
begin
  AMinimum := -1;
  mText := Trim(AText);
  if mText = '' then
  begin
    Exit(True);
  end;
  if mText.EndsWith('%') then
  begin
    mText := Trim(Copy(mText, 1, Length(mText) - 1));
  end;
  mFormat := TFormatSettings.Invariant;
  Result := TryStrToFloat(StringReplace(mText, ',', '.', []), AMinimum, mFormat) and (AMinimum >= 0) and
    (AMinimum <= 100);
  if not Result then
  begin
    AMinimum := -1;
  end;
end;

function ReadDocText(const AFileName: string; out AText: string): Boolean;
begin
  Result := TLinterFiles.ReadText(AFileName, AText);
end;

/// <summary>Index der Gruppe, sonst (ohne Projekt) ein eigener aus AFiles wie bei --check.</summary>
function Coverage(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget; const ASettings: TServerSettings;
  const AHost: TCoreLinterHost): TDocCoverageResult;
var
  mOptions: TCommandLineOptions;
  mGroup: TCoreWorkspaceGroup;
  mTimings: TCheckTimings;
  mFiles: TArray<string>;
  mRoot: string;
  mSources: TPascalSourceFunc;
  mIndex: ISymbolIndex;
  mCoverage: TDocCoverageOptions;
begin
  mCoverage := TDocCoverageOptions.Default;
  mCoverage.BodyDocs := ASettings.Hints.XmlDocAtBody;
  mFiles := TLinterFiles.Collect(ATarget.Target, ASettings, AHost.InstalledVersions, mRoot, mSources);
  // Der Index des Projekts wie bei --check: Ziel .dproj wählt das Projekt der Gruppe.
  mOptions := AOptions;
  mOptions.CheckTarget := ATarget.Target;
  mTimings := Default(TCheckTimings);
  mGroup := TLinterIndex.Load(mOptions, ATarget.ConfigRoot, mTimings, nil, AHost);
  try
    if Length(mGroup.AllFiles) > 0 then
    begin
      mIndex := mGroup.Index;
    end
    else
    begin
      mIndex := TLinterFiles.IndexOf(mFiles, mSources);
    end;
    Result := TDocCoverage.FromIndex(mIndex, '', mFiles, mRoot, ReadDocText, mCoverage);
  finally
    TLinterIndex.Release(mGroup);
  end;
end;

class function TLinterDocCoverage.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer;
var
  mJson: Boolean;
  mMinimum: Double;
  mTarget: TLinterTarget;
  mSettings: TServerSettings;
  mResult: TDocCoverageResult;
begin
  TLinterOutput.Warnings(AOptions);
  mJson := SameText(AOptions.FormatText, 'json');
  if not mJson and (AOptions.FormatText <> '') and not SameText(AOptions.FormatText, 'text') then
  begin
    TLinterOutput.Error(cTexts[TLinterDocCoverageText.Formats].Text);
    Exit(TFindingsOutput.cExitFailure);
  end;
  if not TLinterDocCoverage.TryParseMinimum(AOptions.FailOnText, mMinimum) then
  begin
    TLinterOutput.Error(cTexts[TLinterDocCoverageText.Minimum].Fmt([AOptions.FailOnText]));
    Exit(TFindingsOutput.cExitFailure);
  end;
  if not TLinterTarget.ResolveOrCurrent(AOptions.DocCoverageTarget, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    mSettings := TLinterSettings.Load(mTarget.ConfigRoot);
    TFileEncodingDefaults.SetFolder(mTarget.ConfigRoot, mSettings.DefaultEncoding);
    mResult := Coverage(AOptions, mTarget, mSettings, AHost);
    if mJson then
    begin
      TLinterOutput.Write(AOptions, TDocCoverageReport.Json(mResult, TDocCoverageVisibility.Public));
    end
    else
    begin
      TLinterOutput.Write(AOptions, TDocCoverageReport.Markdown(mResult, mTarget.Title,
        TDocCoverageVisibility.Public));
    end;
    Result := TFindingsOutput.cExitClean;
    if (mMinimum >= 0) and (mResult.Percent < mMinimum) then
    begin
      TLinterOutput.Error(Format(cTexts[TLinterDocCoverageText.Below].Text, [mResult.Percent, mMinimum],
        FormatSettings));
      Result := TFindingsOutput.cExitFindings;
    end;
  except
    on E: Exception do
    begin
      TLinterOutput.Error(E.Message);
      Result := TFindingsOutput.cExitFailure;
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.DocCoverage', cTexts);

end.
