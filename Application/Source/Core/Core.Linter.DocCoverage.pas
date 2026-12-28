/// <summary>--doc-coverage: Doku-Abdeckung der Dateien des Ziels als Markdown oder JSON.</summary>
/// <remarks>
/// Host-Rolle Core: --doc-coverage &lt;Pfad&gt; (#2428). Doku-Abdeckung der Dateien des Ziels (Package, Ordner oder
/// Unit wie bei --check) mit dem Symbolindex wie --check und --query; Bericht als Markdown (--format text, Vorgabe)
/// oder JSON (--format json) auf stdout bzw. in --output. --fail-on &lt;Prozent&gt; setzt eine Untergrenze:
/// darunter Exit-Code 1.
/// Sichtbarkeit nach --doc-visibility (published, public, protected oder all; Vorgabe public, #4023), jede Unit mit
/// ihrem Kopf als eigenes Mitglied, Doku am Rumpf nach hints.xmlDocAtBody. Der Bericht nennt 20 Lücken oder so
/// viele wie --doc-limit (0 = alle, #4023).</remarks>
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
    /// <summary>Höchstzahl der Lücken aus --doc-limit; 0 = alle, '' = Vorgabe von TDocCoverageOptions. False bei
    /// negativer Zahl oder anderem Text.</summary>
    class function TryParseLimit(const AText: string; out ALimit: Integer): Boolean; static;
    /// <summary>Meldung zur unterschrittenen Untergrenze AMinimum; APercent abgerundet wie im Bericht, damit nicht
    /// zweimal derselbe Wert dasteht.</summary>
    class function BelowText(APercent, AMinimum: Double): string; static;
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
  Core.Linter.ProjectIndex,
  Atlas.Common.Semantics.Hints.Settings;

{$SCOPEDENUMS ON}

type
  TLinterDocCoverageText = (Formats, Minimum, Below, Visibility, Limit);

{$SCOPEDENUMS OFF}

  /// <summary>Geprüfte Angaben der Befehlszeile.</summary>
  TDocCoverageArguments = record
    /// <summary>JSON statt Markdown.</summary>
    Json: Boolean;
    /// <summary>Untergrenze in Prozent; -1 = keine.</summary>
    Minimum: Double;
    /// <summary>Sichtbarkeit und Höchstzahl der Lücken; BodyDocs ergänzt Coverage aus den Einstellungen.</summary>
    Coverage: TDocCoverageOptions;
  end;

const
  cTexts: array[TLinterDocCoverageText] of TAtlasText = (
    (De: '--doc-coverage gibt es mit --format text (Standard) oder json';
    En: '--doc-coverage exists with --format text (default) or json'),
    (De: '--fail-on erwartet bei --doc-coverage eine Untergrenze in Prozent (0 bis 100), nicht "%s"';
    En: '--fail-on expects a lower limit in percent (0 to 100) with --doc-coverage, not "%s"'),
    (De: 'Doku-Abdeckung %.1f %% liegt unter der Untergrenze %.1f %%';
    En: 'Documentation coverage %.1f %% is below the lower limit %.1f %%'),
    (De: '--doc-visibility erwartet published, public, protected oder all, nicht "%s"';
    En: '--doc-visibility expects published, public, protected or all, not "%s"'),
    (De: '--doc-limit erwartet eine Zahl ab 0 (0 = alle Lücken), nicht "%s"';
    En: '--doc-limit expects a number from 0 (0 = all gaps), not "%s"'));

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

class function TLinterDocCoverage.TryParseLimit(const AText: string; out ALimit: Integer): Boolean;
begin
  if Trim(AText) = '' then
  begin
    ALimit := TDocCoverageOptions.Default.Limit;
    Exit(True);
  end;
  Result := TryStrToInt(Trim(AText), ALimit) and (ALimit >= 0);
end;

function ReadDocText(const AFileName: string; out AText: string): Boolean;
begin
  Result := TLinterFiles.ReadText(AFileName, AText);
end;

/// <summary>Abdeckung der Dateien des Ziels mit dem Index des Projekts.</summary>
function Coverage(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget; const ASettings: TServerSettings;
  const AHost: TCoreLinterHost; const ACoverage: TDocCoverageOptions): TDocCoverageResult;
var
  mProject: TLinterProjectIndex;
  mCoverage: TDocCoverageOptions;
  mInput: TDocCoverageInput;
  mIndex: ISymbolIndex;
begin
  mCoverage := ACoverage;
  mCoverage.BodyDocs := THintSettings.From(ASettings).XmlDocAtBody;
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

/// <summary>--format, --fail-on, --doc-visibility und --doc-limit; False mit Fehlermeldung bei einem ungültigen
/// Wert.</summary>
function ReadArguments(const AOptions: TCommandLineOptions; out AArguments: TDocCoverageArguments): Boolean;
begin
  Result := False;
  AArguments.Coverage := TDocCoverageOptions.Default;
  AArguments.Json := SameText(AOptions.FormatText, 'json');
  if not AArguments.Json and (AOptions.FormatText <> '') and not SameText(AOptions.FormatText, 'text') then
  begin
    TLinterOutput.Error(cTexts[TLinterDocCoverageText.Formats].Text);
  end
  else if not TLinterDocCoverage.TryParseMinimum(AOptions.FailOnText, AArguments.Minimum) then
  begin
    TLinterOutput.Error(cTexts[TLinterDocCoverageText.Minimum].Fmt([AOptions.FailOnText]));
  end
  else if not TDocCoverageOptions.TryParseVisibility(AOptions.DocVisibilityText, AArguments.Coverage.Visibility) then
  begin
    TLinterOutput.Error(cTexts[TLinterDocCoverageText.Visibility].Fmt([AOptions.DocVisibilityText]));
  end
  else if not TLinterDocCoverage.TryParseLimit(AOptions.DocLimitText, AArguments.Coverage.Limit) then
  begin
    TLinterOutput.Error(cTexts[TLinterDocCoverageText.Limit].Fmt([AOptions.DocLimitText]));
  end
  else
  begin
    Result := True;
  end;
end;

class function TLinterDocCoverage.BelowText(APercent, AMinimum: Double): string;
begin
  Result := cTexts[TLinterDocCoverageText.Below].Fmt([TDocCoverageReport.TenthsPercent(APercent), AMinimum]);
end;

class function TLinterDocCoverage.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer;
var
  mArguments: TDocCoverageArguments;
  mTarget: TLinterTarget;
  mSettings: TServerSettings;
  mResult: TDocCoverageResult;
begin
  TLinterOutput.Warnings(AOptions);
  if not ReadArguments(AOptions, mArguments) or
    not TLinterTarget.ResolveOrCurrent(AOptions.DocCoverageTarget, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    mSettings := TLinterSettings.Load(mTarget.ConfigRoot);
    TFileEncodingDefaults.SetFolder(mTarget.ConfigRoot, mSettings.DefaultEncoding);
    mResult := Coverage(AOptions, mTarget, mSettings, AHost, mArguments.Coverage);
    if mArguments.Json then
    begin
      TLinterOutput.Write(AOptions, TDocCoverageReport.Json(mResult, mArguments.Coverage.Visibility));
    end
    else
    begin
      TLinterOutput.Write(AOptions, TDocCoverageReport.Markdown(mResult, mTarget.Title,
        mArguments.Coverage.Visibility));
    end;
    Result := TFindingsOutput.cExitClean;
    if (mArguments.Minimum >= 0) and (mResult.Percent < mArguments.Minimum) then
    begin
      TLinterOutput.Error(BelowText(mResult.Percent, mArguments.Minimum));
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
