/// <summary>--doc-coverage: Doku-Abdeckung der Dateien des Ziels als Markdown oder JSON.</summary>
/// <remarks>
/// Host-Rolle Core: --doc-coverage &lt;Pfad&gt; (#2428). Doku-Abdeckung der Dateien des Ziels (Package, Ordner oder
/// Unit
/// wie bei --check) mit dem Symbolindex wie --check und --query; Bericht als Markdown (--format text, Vorgabe) oder
/// JSON (--format json) auf stdout bzw. in --output. --fail-on &lt;Prozent&gt; setzt eine Untergrenze: darunter
/// Exit-Code 1.
/// Sichtbarkeit nach --doc-visibility (published, public, protected oder all; Vorgabe public, #4023), jede Unit mit
/// ihrem Kopf als eigenes Mitglied, Doku am Rumpf nach hints.xmlDocAtBody, 20 Lücken im Bericht.</remarks>
unit Core.Linter.DocCoverage;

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
  Atlas.Common.Index.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Findings.Output,
  Atlas.Common.DocCoverage.Analysis,
  Atlas.Common.DocCoverage.Report,
  Atlas.Common.Localization.Texts,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.Files,
  Core.Linter.ProjectIndex;

{$SCOPEDENUMS ON}

type
  TLinterDocCoverageText = (Formats, Minimum, Below, Visibility);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterDocCoverageText] of TAtlasText = (
    (De: '--doc-coverage gibt es mit --format text (Standard) oder json';
    En: '--doc-coverage exists with --format text (default) or json'),
    (De: '--fail-on erwartet bei --doc-coverage eine Untergrenze in Prozent (0 bis 100), nicht "%s"';
    En: '--fail-on expects a lower limit in percent (0 to 100) with --doc-coverage, not "%s"'),
    (De: 'Doku-Abdeckung %.1f %% liegt unter der Untergrenze %.1f %%';
    En: 'Documentation coverage %.1f %% is below the lower limit %.1f %%'),
    (De: '--doc-visibility erwartet published, public, protected oder all, nicht "%s"';
    En: '--doc-visibility expects published, public, protected or all, not "%s"'));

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

/// <summary>Abdeckung der Dateien des Ziels mit dem Index des Projekts.</summary>
function Coverage(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget; const ASettings: TServerSettings;
  const AHost: TCoreLinterHost; AVisibility: TDocCoverageVisibility): TDocCoverageResult;
var
  mProject: TLinterProjectIndex;
  mCoverage: TDocCoverageOptions;
  mInput: TDocCoverageInput;
  mIndex: ISymbolIndex;
begin
  mCoverage := TDocCoverageOptions.Default;
  mCoverage.Visibility := AVisibility;
  mCoverage.BodyDocs := ASettings.Hints.XmlDocAtBody;
  mProject := TLinterProjectIndex.Create(AOptions, ATarget, ASettings, AHost);
  try
    // Auch Units in keinem Projekt der Gruppe zählen (#4023); Verwendungen aus dem Index der Gruppe.
    mIndex := mProject.Index;
    mInput := Default(TDocCoverageInput);
    mInput.Units := mProject.TargetUnits;
    mInput.Root := mProject.Root;
    mInput.ReadText := ReadDocText;
    mInput.UsageCount :=
      function(const AName: string): Integer
      begin
        Result := mIndex.UsageCount(AName);
      end;
    Result := TDocCoverage.Analyze(mInput, mCoverage);
  finally
    mProject.Free;
  end;
end;

/// <summary>--format, --fail-on und --doc-visibility; False mit Fehlermeldung bei einem ungültigen Wert.</summary>
function ReadArguments(const AOptions: TCommandLineOptions; out AJson: Boolean; out AMinimum: Double;
  out AVisibility: TDocCoverageVisibility): Boolean;
begin
  Result := False;
  AMinimum := -1;
  AVisibility := TDocCoverageVisibility.Public;
  AJson := SameText(AOptions.FormatText, 'json');
  if not AJson and (AOptions.FormatText <> '') and not SameText(AOptions.FormatText, 'text') then
  begin
    TLinterOutput.Error(cTexts[TLinterDocCoverageText.Formats].Text);
  end
  else if not TLinterDocCoverage.TryParseMinimum(AOptions.FailOnText, AMinimum) then
  begin
    TLinterOutput.Error(cTexts[TLinterDocCoverageText.Minimum].Fmt([AOptions.FailOnText]));
  end
  else if not TDocCoverageOptions.TryParseVisibility(AOptions.DocVisibilityText, AVisibility) then
  begin
    TLinterOutput.Error(cTexts[TLinterDocCoverageText.Visibility].Fmt([AOptions.DocVisibilityText]));
  end
  else
  begin
    Result := True;
  end;
end;

class function TLinterDocCoverage.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer;
var
  mJson: Boolean;
  mMinimum: Double;
  mVisibility: TDocCoverageVisibility;
  mTarget: TLinterTarget;
  mSettings: TServerSettings;
  mResult: TDocCoverageResult;
begin
  TLinterOutput.Warnings(AOptions);
  if not ReadArguments(AOptions, mJson, mMinimum, mVisibility) or
    not TLinterTarget.ResolveOrCurrent(AOptions.DocCoverageTarget, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    mSettings := TLinterSettings.Load(mTarget.ConfigRoot);
    TFileEncodingDefaults.SetFolder(mTarget.ConfigRoot, mSettings.DefaultEncoding);
    mResult := Coverage(AOptions, mTarget, mSettings, AHost, mVisibility);
    if mJson then
    begin
      TLinterOutput.Write(AOptions, TDocCoverageReport.Json(mResult, mVisibility));
    end
    else
    begin
      TLinterOutput.Write(AOptions, TDocCoverageReport.Markdown(mResult, mTarget.Title, mVisibility));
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
