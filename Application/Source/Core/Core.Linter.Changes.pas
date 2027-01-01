/// <summary>Änderungen laut Versionsverwaltung für den Linter-Modus (--changed, --diff, --changed-lines).</summary>
/// <remarks>
/// Host-Rolle Core: Änderungen laut Versionsverwaltung für den Linter-Modus. Mit --changed bzw. --diff nur die
/// geänderten Dateien laut Git (#157) bzw. SVN (#276), mit --changed-lines nur Treffer in geänderten Zeilen.</remarks>
unit Core.Linter.Changes;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Formatting.Contract,
  Atlas.Common.History.ChangedFiles,
  Core.CommandLine,
  Core.VersionControlChanges,
  Core.Linter.Host,
  Atlas.Common.Documents.Contract;

type
  TLinterChanges = class
  public
    /// <summary>Versionsverwaltung über AConfigRoot nach vcs.provider (#571) mit eigenen Programmpfaden und
    /// Zeitlimit wie im Plugin (#1285).</summary>
    class function Detect(const AConfigRoot: string; const ASettings: TServerSettings; const AHost: TCoreLinterHost):
      TVcsChanges; static;
    /// <summary>Teilmenge von AFiles nach den Änderungen; AGit bleibt für --changed-lines geladen.</summary>
    class function Select(const AOptions: TCommandLineOptions; const AFiles: TArray<string>;
      AGit: TVcsChanges; const AEncodings: IFileEncodings): TArray<string>; static;
    /// <summary>Nur Treffer in geänderten Zeilen von AFileName.</summary>
    class function InChangedLines(const AFindings: TArray<TRuleFinding>; AGit: TVcsChanges;
      const AFileName: string): TArray<TRuleFinding>; static;
    /// <summary>Nur Treffer, die in einer der geänderten Zeilen ALines beginnen.</summary>
    class function InLines(const AFindings: TArray<TRuleFinding>; const ALines: TChangedLines): TArray<TRuleFinding>;
      static;
    /// <summary>Geänderte Zeilen von AFileName als Bereiche des Formatierers; False ohne geänderte Zeile.</summary>
    class function Spans(AGit: TVcsChanges; const AFileName: string; out ASpans: TArray<TFormatLineSpan>): Boolean;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Documents.FileEncoding,
  Core.Linter.Output,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TLinterChangesText = (Changed);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterChangesText] of TAtlasText = (
    (De: '%s: %d von %d Dateien geändert gegenüber %s'; En: '%s: %d of %d files changed compared with %s'));

{ TLinterChanges }

class function TLinterChanges.Detect(const AConfigRoot: string; const ASettings: TServerSettings;
  const AHost: TCoreLinterHost): TVcsChanges;
var
  mAccess: TCoreVcsAccess;
begin
  // Über eine Variable halten: Detect gibt einen Probelauf frei, bevor es den nächsten startet.
  mAccess := AHost.Vcs();
  Result := TVcsChanges.Detect(mAccess, AConfigRoot, ASettings.VcsProvider, ASettings.VcsGitPath,
    ASettings.VcsSvnPath, ASettings.VcsTimeoutSeconds);
end;

/// <summary>Include-Namen, die AFileName über $I einbindet, damit eine geänderte Include-Datei ihre Unit
/// auswählt.</summary>
function IncludeNamesOf(const AFileName: string; const AEncodings: IFileEncodings): TArray<string>;
var
  mFormat: TFileFormat;
begin
  try
    Result := TChangedFiles.IncludeNames(TFileEncoding.LoadFromFile(AFileName, AEncodings, mFormat));
  except
    on EFileStreamError do
      Result := nil;
  end;
end;

class function TLinterChanges.Select(const AOptions: TCommandLineOptions; const AFiles: TArray<string>;
  AGit: TVcsChanges; const AEncodings: IFileEncodings): TArray<string>;
var
  mEncodings: IFileEncodings;
begin
  mEncodings := AEncodings;
  AGit.Load(AOptions.ChangedRef, AOptions.ChangedMergeBase,
    AOptions.ChangedMergeBase and (AOptions.ChangedRef = TCommandLineOptions.cDefaultChangedBase),
    AOptions.IncludeUncommitted, AOptions.ChangedLines);
  Result := TChangedFiles.Select(AGit.Files, AFiles,
    function(const AFileName: string): TArray<string>
    begin
      Result := IncludeNamesOf(AFileName, mEncodings);
    end);
  TLinterOutput.Error(cTexts[TLinterChangesText.Changed].Fmt([AGit.Name, Length(Result), Length(AFiles),
    AOptions.ChangedRef]));
end;

class function TLinterChanges.InChangedLines(const AFindings: TArray<TRuleFinding>; AGit: TVcsChanges;
  const AFileName: string): TArray<TRuleFinding>;
var
  mLines: TChangedLines;
begin
  // Ohne Eintrag hat die Datei keine geänderte Zeile und mLines keinen Bereich.
  TChangedFiles.LinesOf(AGit.Lines, AGit.RepoRoot, AFileName, mLines);
  Result := InLines(AFindings, mLines);
end;

class function TLinterChanges.InLines(const AFindings: TArray<TRuleFinding>; const ALines: TChangedLines):
  TArray<TRuleFinding>;
var
  mFinding: TRuleFinding;
begin
  Result := nil;
  for mFinding in AFindings do
  begin
    if ALines.Contains(mFinding.Range.StartPos.Line) then
    begin
      Result := Result + [mFinding];
    end;
  end;
end;

class function TLinterChanges.Spans(AGit: TVcsChanges; const AFileName: string;
  out ASpans: TArray<TFormatLineSpan>): Boolean;
var
  mLines: TChangedLines;
  mSpan: TLineSpan;
begin
  ASpans := nil;
  Result := TChangedFiles.LinesOf(AGit.Lines, AGit.RepoRoot, AFileName, mLines);
  if not Result then
  begin
    Exit;
  end;
  for mSpan in mLines.Spans do
  begin
    ASpans := ASpans + [TFormatLineSpan.Create(mSpan.First, mSpan.Last)];
  end;
  Result := Length(ASpans) > 0;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.Changes', cTexts);

end.
