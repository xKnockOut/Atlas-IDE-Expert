/// <summary>--leak-gaps: an welchen Stellen eines Leckberichts keine Regel anschlägt.</summary>
/// <remarks>
/// Host-Rolle Core: --leak-gaps &lt;Bericht&gt; (#3840). Liest den Leckbericht eines Testlaufs (ATLAS_LEAK_TRACE=1),
/// prüft
/// das Ziel aus --check mit allen Regeln (wie --check, ohne Ausgabe) und gibt aus, an welchen Create-Stellen im
/// Quelltext des Ziels ein Leck übrig blieb und keine Regel meldet. Das Ziel sollte das Testprojekt sein, damit die
/// Units mit Create-Stellen darin liegen. --map löst Rahmen auf, die der Bericht nicht aufgelöst hat. Ausgabe als
/// Text (Standard) oder JSON (--format json) auf stdout bzw. in --output; mit --fail-on-match Exit-Code 1, wenn es
/// Stellen ohne Befund gibt. Nur lesend.</remarks>
unit Core.Linter.LeakGaps;

interface

uses
  Atlas.Common.Findings.Output,
  Atlas.Common.Leaks.Contract,
  Core.CommandLine,
  Core.Linter.Host;

type
  TLinterLeakGaps = class
  public
    /// <summary>Befunde der geprüften Dateien als Zeilenliste für den Abgleich; die Zeile ab 1.</summary>
    class function FindingsOf(const AChecked: TArray<TCheckedFile>): TArray<TLeakGapFinding>; static;
    /// <summary>Exit-Code 0; 1 mit --fail-on-match und Stellen ohne Befund; 3 bei Aufruffehlern.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Leaks.Gaps,
  Atlas.Common.Leaks.ReportReader,
  Atlas.Common.Localization.Texts,
  Atlas.Text.MapFile,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.Files,
  Core.Linter.Check;

{$SCOPEDENUMS ON}

type
  TLinterLeakGapsText = (Formats, Unreadable, MapUnreadable);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterLeakGapsText] of TAtlasText = (
    (De: '--leak-gaps gibt es mit --format text (Standard) oder json';
    En: '--leak-gaps exists with --format text (default) or json'),
    (De: 'Der Leckbericht %s lässt sich nicht lesen'; En: 'The leak report %s cannot be read'),
    (De: 'Die Map-Datei %s lässt sich nicht lesen: %s'; En: 'The map file %s cannot be read: %s'));

{ TLinterLeakGaps }

class function TLinterLeakGaps.FindingsOf(const AChecked: TArray<TCheckedFile>): TArray<TLeakGapFinding>;
var
  mChecked: TCheckedFile;
  mFinding: TRuleFinding;
  mItem: TLeakGapFinding;
  mCount: Integer;
begin
  mCount := 0;
  for mChecked in AChecked do
  begin
    mCount := mCount + Length(mChecked.Findings);
  end;
  SetLength(Result, mCount);
  mCount := 0;
  for mChecked in AChecked do
  begin
    for mFinding in mChecked.Findings do
    begin
      mItem.FileName := mChecked.FullPath;
      if mItem.FileName = '' then
      begin
        mItem.FileName := mChecked.Path;
      end;
      mItem.Line := mFinding.Range.StartPos.Line + 1;
      mItem.RuleId := mFinding.RuleId;
      Result[mCount] := mItem;
      Inc(mCount);
    end;
  end;
end;

/// <summary>Map-Datei aus --map; nil ohne Angabe, Fehler als Meldung auf stderr und AFailed.</summary>
function LoadMap(const AOptions: TCommandLineOptions; out AFailed: Boolean): TMapFile;
begin
  Result := nil;
  AFailed := False;
  if AOptions.SbomMap = '' then
  begin
    Exit;
  end;
  try
    Result := TMapFile.CreateFromFile(AOptions.SbomMap);
  except
    on E: Exception do
    begin
      TLinterOutput.Error(cTexts[TLinterLeakGapsText.MapUnreadable].Fmt([AOptions.SbomMap, E.Message]));
      AFailed := True;
    end;
  end;
end;

/// <summary>Stellen aus dem Bericht in AReportFile gegen die Befunde des Ziels.</summary>
function Analyze(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost; const ATarget: TLinterTarget;
  const AReportText: string; AMap: TMapFile; out AResult: TLeakGapResult): Boolean;
var
  mCheck: TLinterCheck;
  mChecked: TArray<TCheckedFile>;
  mFiles: TArray<string>;
begin
  mCheck := TLinterCheck.Create(AOptions, ATarget.ConfigRoot, AHost);
  try
    Result := mCheck.Collect(mChecked, mFiles);
    if Result then
    begin
      AResult := TLeakGaps.Analyze(TLeakReportReader.Parse(AReportText, AMap,
        ChangeFileExt(ExtractFileName(AOptions.SbomMap), '')), mFiles, TLinterLeakGaps.FindingsOf(mChecked));
    end;
  finally
    mCheck.Free;
  end;
end;

/// <summary>Ausgabeformat aus --format; False mit Meldung bei anderem Wert.</summary>
function ReadFormat(const AOptions: TCommandLineOptions; out AJson: Boolean): Boolean;
begin
  AJson := SameText(AOptions.FormatText, 'json');
  Result := AJson or (AOptions.FormatText = '') or SameText(AOptions.FormatText, 'text');
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterLeakGapsText.Formats].Text);
  end;
end;

/// <summary>Bericht und Ziel; False mit Meldung, wenn eines davon nicht geht.</summary>
function ReadInputs(const AOptions: TCommandLineOptions; out AReportText: string; out ATarget: TLinterTarget):
  Boolean;
begin
  Result := TLinterFiles.ReadText(AOptions.LeakGapsFile, nil, AReportText);
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterLeakGapsText.Unreadable].Fmt([AOptions.LeakGapsFile]));
    Exit;
  end;
  Result := TLinterSettings.Validate(AOptions) and TLinterTarget.ResolveCheck(AOptions, ATarget);
end;

class function TLinterLeakGaps.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer;
var
  mJson: Boolean;
  mFailed: Boolean;
  mTarget: TLinterTarget;
  mReportText: string;
  mMap: TMapFile;
  mResult: TLeakGapResult;
begin
  TLinterOutput.Warnings(AOptions);
  if not ReadFormat(AOptions, mJson) or not ReadInputs(AOptions, mReportText, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  mMap := LoadMap(AOptions, mFailed);
  try
    Result := TFindingsOutput.cExitFailure;
    if mFailed then
    begin
      Exit;
    end;
    try
      if not Analyze(AOptions, AHost, mTarget, mReportText, mMap, mResult) then
      begin
        Exit;
      end;
      if mJson then
      begin
        TLinterOutput.Write(AOptions, TLeakGaps.Json(mResult));
      end
      else
      begin
        TLinterOutput.Write(AOptions, TLeakGaps.Text(mResult));
      end;
      Result := TFindingsOutput.cExitClean;
      if AOptions.FailOnMatch and (mResult.GapCount > 0) then
      begin
        Result := TFindingsOutput.cExitFindings;
      end;
    except
      on E: Exception do
      begin
        TLinterOutput.Error(Format('%s: %s', [E.ClassName, E.Message]));
        Result := TFindingsOutput.cExitFailure;
      end;
    end;
  finally
    mMap.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.LeakGaps', cTexts);

end.
