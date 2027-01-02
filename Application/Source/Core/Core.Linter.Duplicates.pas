/// <summary>--check-duplicates: Routinen mit wortgleichem Rumpf in verschiedenen Units.</summary>
/// <remarks>
/// Host-Rolle Core: --check-duplicates, die Kopien-Prüfung im Build. Routinen mit wortgleichem Rumpf in
/// verschiedenen Units (TDuplicateBodies) über alle Dateien des Ziels wie bei --check (Ausschlüsse aus atlas.json,
/// --units). Mindestlänge und weitere Ausschlüsse aus den Optionen der Regel duplicate-routine-body (minLines,
/// exclude). Bekannte Gruppen stehen in der Baseline (--baseline, sonst atlas-duplicates.json neben atlas.json);
/// --update-baseline schreibt sie neu.
///
/// Exit-Code 1, wenn eine Gruppe neu ist, eine bekannte Gruppe eine weitere Kopie bekommen hat oder die Baseline
/// Einträge enthält, die es nicht mehr gibt (dann ließe sie eine entfernte Kopie unbemerkt wiederkommen). Die
/// Baseline kann so nur schrumpfen; dass sie zwischen zwei Ständen nicht wächst, prüft Tools/Check-Baselines.ps1.
/// 0 ohne Abweichung und nach --update-baseline, 3 bei Aufruf- und Lesefehlern.
///
/// --check-duplicates=structure (#3922) meldet zusätzlich strukturgleiche Rümpfe (TDuplicateBodies.FindStructure:
/// umbenannte lokale Namen und Parameter, andere Literale) ab der Option minTokens (Vorgabe 60), mit der Zuordnung der
/// Namen je Fassung. Ihre Gruppen stehen in derselben Baseline; der wortgleiche Lauf vergleicht nur seinen Teil und
/// übernimmt die strukturgleichen Einträge beim Neuschreiben unverändert.</remarks>
unit Core.Linter.Duplicates;

interface

uses
  Atlas.Common.Metrics.DuplicateBaseline,
  Core.CommandLine,
  Core.Linter.Host;

type
  TLinterDuplicates = class
  public const
    /// <summary>Name der Baseline neben atlas.json.</summary>
    cBaselineName = 'atlas-duplicates.json';
  public
    /// <summary>--check-duplicates, siehe Kopf der Unit.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer; static;
    /// <summary>Bericht als Text: neue Kopien, tote Einträge, Zusammenfassung. AShapes: Zahl der strukturgleichen
    /// unter den AGroups Gruppen; -1 im wortgleichen Lauf.</summary>
    class function RenderText(const AComparison: TDuplicateComparison; AGroups: Integer;
      AShapes: Integer = -1): string; static;
    /// <summary>Bericht als JSON; AShapes wie bei RenderText, "shapes" nur im strukturgleichen Lauf.</summary>
    class function RenderJson(const AComparison: TDuplicateComparison; AGroups: Integer;
      AShapes: Integer = -1): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Exclusions,
  Atlas.Common.Metrics.DuplicateBodies,
  Atlas.Common.Metrics.DuplicateShapes,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Findings.Filter,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Findings.Output,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Diagnostics.ServerActivity,
  Atlas.Text.Json,
  Core.Linter.Baseline,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.Files,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Documents.Contract;

type
{$SCOPEDENUMS ON}
  TLinterDuplicatesText = (NewGroup, FurtherCopy, NewMark, Stale, Summary, Advice, StaleAdvice, Written,
    BaselineUnreadable, MinLinesDiffer, BadFormat, NewShape, FurtherShape, Names, ShapeSummary, MinTokensDiffer);
{$SCOPEDENUMS OFF}

const
  cRuleId = 'duplicate-routine-body';
  cTexts: array[TLinterDuplicatesText] of TAtlasText = (
    (De: 'Neue Kopie: %d Zeilen, %d Fassungen'; En: 'New copy: %d lines, %d versions'),
    (De: 'Weitere Kopie einer bekannten Gruppe: %d Zeilen, %d Fassungen';
    En: 'Further copy of a known group: %d lines, %d versions'),
    (De: ' (neu)'; En: ' (new)'),
    (De: 'Nicht mehr vorhanden, aber in der Baseline: %s'; En: 'No longer present, but in the baseline: %s'),
    (De: '%d Gruppen wortgleicher Rümpfe, %d bekannt; %d mit neuen Kopien, %d tote Einträge der Baseline';
    En: '%d groups of identical bodies, %d known; %d with new copies, %d dead baseline entries'),
    (De: 'Neue Kopien zusammenlegen (gemeinsame Routine), nicht in die Baseline aufnehmen.';
    En: 'Merge new copies into a shared routine instead of adding them to the baseline.'),
    (De: 'Baseline nach dem Entfernen von Kopien neu schreiben: AtlasServer --check <Ziel> ' +
    '--check-duplicates%s --update-baseline';
    En: 'Rewrite the baseline after removing copies: AtlasServer --check <target> ' +
    '--check-duplicates%s --update-baseline'),
    (De: 'Baseline geschrieben: %s (%d Gruppen, %d Fassungen, %d Dateien)';
    En: 'Baseline written: %s (%d groups, %d versions, %d files)'),
    (De: 'Baseline "%s" nicht lesbar: %s'; En: 'Baseline "%s" not readable: %s'),
    (De: 'Mindestlänge der Baseline (%d) passt nicht zu minLines (%d); mit --update-baseline neu schreiben';
    En: 'Minimum length of the baseline (%d) does not match minLines (%d); rewrite it with --update-baseline'),
    (De: '--check-duplicates gibt es mit --format text oder json';
    En: '--check-duplicates exists with --format text or json'),
    (De: 'Neue strukturgleiche Kopie: %d Zeilen, %d Token, %d Fassungen';
    En: 'New structurally identical copy: %d lines, %d tokens, %d versions'),
    (De: 'Weitere strukturgleiche Kopie einer bekannten Gruppe: %d Zeilen, %d Token, %d Fassungen';
    En: 'Further structurally identical copy of a known group: %d lines, %d tokens, %d versions'),
    (De: '    Namen: %s'; En: '    Names: %s'),
    (De: '%d Gruppen kopierter Rümpfe, davon %d strukturgleich, %d bekannt; %d mit neuen Kopien, %d tote Einträge ' +
    'der Baseline';
    En: '%d groups of copied bodies, %d of them structurally identical, %d known; %d with new copies, %d dead ' +
    'baseline entries'),
    (De: 'Mindestgröße der Baseline (%d Token) passt nicht zu minTokens (%d); mit --check-duplicates=structure ' +
    '--update-baseline neu schreiben';
    En: 'Minimum size of the baseline (%d tokens) does not match minTokens (%d); rewrite it with ' +
    '--check-duplicates=structure --update-baseline'));

/// <summary>Optionen der Regel aus atlas.json als JSON-Text; '' ohne.</summary>
function RuleOptionsOf(const ASettings: TServerSettings): string;
var
  mRule: TRuleSetting;
begin
  Result := '';
  for mRule in ASettings.Rules do
  begin
    if SameText(mRule.Id, cRuleId) then
    begin
      Result := mRule.Options;
    end;
  end;
end;

/// <summary>Text der Datei AFileName; False mit Meldung auf stderr, wenn sie nicht lesbar ist.</summary>
function TryReadText(const AFileName: string; const AEncodings: IFileEncodings; out AText: string): Boolean;
var
  mFormat: TFileFormat;
begin
  AText := '';
  try
    AText := TFileEncoding.LoadFromFile(AFileName, AEncodings, mFormat);
    Result := True;
  except
    on E: Exception do
    begin
      TLinterOutput.Error(Format('%s: %s', [AFileName, E.Message]));
      Result := False;
    end;
  end;
end;

/// <summary>Rümpfe aller Quelltexte von AFiles, die weder atlas.json noch AExclude ausschließt; AReadFailed, wenn
/// einer davon nicht lesbar war.</summary>
function UnitsOf(const AFiles: TArray<string>; const ARoot, AConfigRoot: string; const ASettings: TServerSettings;
  const AFilter: TFindingFilter; const AExclude: TArray<string>; AShapes: Boolean;
  const AEncodings: IFileEncodings; out AReadFailed: Boolean): TArray<TDuplicateBodyUnit>;
var
  mIndex: Integer;
  mRelative, mRulePath, mText: string;
begin
  Result := nil;
  AReadFailed := False;
  for mIndex := 0 to High(AFiles) do
  begin
    TServerActivity.Shared.SetProgress(mIndex, Length(AFiles));
    mRelative := StringReplace(ExtractRelativePath(IncludeTrailingPathDelimiter(ARoot), AFiles[mIndex]), '\', '/',
      [rfReplaceAll]);
    mRulePath := StringReplace(TLinterFiles.RulePathOf(AConfigRoot, AFiles[mIndex], mRelative), '\', '/',
      [rfReplaceAll]);
    if TExclusions.Contains(ASettings.Exclude, mRulePath) or TExclusions.Contains(AExclude, mRulePath) or
      not AFilter.AcceptsFile(mRelative) then
    begin
      Continue;
    end;
    if not TryReadText(AFiles[mIndex], AEncodings, mText) then
    begin
      AReadFailed := True;
      Continue;
    end;
    Result := Result + [TDuplicateBodyUnit.Create(mRelative, TDuplicateBodies.ForText(mText, AShapes))];
  end;
  TServerActivity.Shared.SetProgress(Length(AFiles), Length(AFiles));
end;

function BaselinePathOf(const AOptions: TCommandLineOptions; const AConfigRoot: string): string;
begin
  Result := AOptions.BaselineFile;
  if Result = '' then
  begin
    Result := TPath.Combine(AConfigRoot, TLinterDuplicates.cBaselineName);
  end;
end;

/// <summary>Strukturgleiche Einträge da, aber mit anderer Mindestgröße als AMinTokens?</summary>
function MinTokensDiffer(const ABaseline: TDuplicateBaseline; AMinTokens: Integer): Boolean;
begin
  Result := (Length(ABaseline.Part(True).Groups) > 0) and (ABaseline.MinTokens <> AMinTokens);
  if Result then
  begin
    TLinterOutput.Error(cTexts[TLinterDuplicatesText.MinTokensDiffer].Fmt([ABaseline.MinTokens, AMinTokens]));
  end;
end;

/// <summary>Baseline aus APath, leer ohne Datei; False mit Meldung, wenn sie nicht lesbar ist.</summary>
function LoadBaseline(const APath: string; AMinLines: Integer; out ABaseline: TDuplicateBaseline): Boolean;
var
  mFormat: TFileFormat;
begin
  ABaseline := TDuplicateBaseline.FromGroups(nil, AMinLines);
  if not TFile.Exists(APath) then
  begin
    Exit(True);
  end;
  try
    ABaseline := TDuplicateBaseline.Parse(TFileEncoding.LoadFromFile(APath, nil, mFormat));
  except
    on E: Exception do
    begin
      TLinterOutput.Error(cTexts[TLinterDuplicatesText.BaselineUnreadable].Fmt([APath, E.Message]));
      Exit(False);
    end;
  end;
  Result := ABaseline.MinLines = AMinLines;
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterDuplicatesText.MinLinesDiffer].Fmt([ABaseline.MinLines, AMinLines]));
  end;
end;

function IsNew(const ACopies: TDuplicateNewCopies; const AKey: string): Boolean;
var
  mKey: string;
begin
  for mKey in ACopies.NewMembers do
  begin
    if SameText(mKey, AKey) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function StaleCount(const AComparison: TDuplicateComparison): Integer;
var
  mGroup: TDuplicateBaselineGroup;
begin
  Result := 0;
  for mGroup in AComparison.Stale do
  begin
    Inc(Result, Length(mGroup.Members));
  end;
end;

{ TLinterDuplicates }

/// <summary>Kopfzeile einer Gruppe mit neuen Kopien.</summary>
function HeadOf(const ACopies: TDuplicateNewCopies): string;
var
  mHead: TLinterDuplicatesText;
begin
  if TDuplicateBodies.IsStructure(ACopies.Group.Hash) then
  begin
    mHead := TLinterDuplicatesText.FurtherShape;
    if ACopies.NewGroup then
    begin
      mHead := TLinterDuplicatesText.NewShape;
    end;
    Exit(cTexts[mHead].Fmt([ACopies.Group.BodyLines, ACopies.Group.Tokens, Length(ACopies.Group.Members)]));
  end;
  mHead := TLinterDuplicatesText.FurtherCopy;
  if ACopies.NewGroup then
  begin
    mHead := TLinterDuplicatesText.NewGroup;
  end;
  Result := cTexts[mHead].Fmt([ACopies.Group.BodyLines, Length(ACopies.Group.Members)]);
end;

/// <summary>Eine Gruppe mit neuen Kopien: Kopf, je Fassung eine Zeile, bei strukturgleichen die Zuordnung der Namen
/// zur ersten Fassung.</summary>
procedure AppendCopies(ABuilder: TStringBuilder; const ACopies: TDuplicateNewCopies);
var
  mMember: TDuplicateBodyMember;
  mMark, mRenamings: string;
begin
  ABuilder.Append(HeadOf(ACopies)).Append(#10);
  for mMember in ACopies.Group.Members do
  begin
    mMark := '';
    if IsNew(ACopies, mMember.Key) then
    begin
      mMark := cTexts[TLinterDuplicatesText.NewMark].Text;
    end;
    ABuilder.AppendFormat('  %s:%d %s%s', [mMember.Path, mMember.Line, mMember.Routine, mMark]).Append(#10);
    mRenamings := TDuplicateShapes.Renamings(ACopies.Group.Members[0].Names, mMember.Names);
    if mRenamings <> '' then
    begin
      ABuilder.Append(cTexts[TLinterDuplicatesText.Names].Fmt([mRenamings])).Append(#10);
    end;
  end;
end;

/// <summary>Zusammenfassung; im strukturgleichen Lauf (AShapes >= 0) mit deren Zahl.</summary>
function SummaryOf(const AComparison: TDuplicateComparison; AGroups, AShapes: Integer): string;
begin
  if AShapes >= 0 then
  begin
    Exit(cTexts[TLinterDuplicatesText.ShapeSummary].Fmt([AGroups, AShapes, AComparison.KnownGroups,
      Length(AComparison.NewCopies), StaleCount(AComparison)]));
  end;
  Result := cTexts[TLinterDuplicatesText.Summary].Fmt([AGroups, AComparison.KnownGroups,
    Length(AComparison.NewCopies), StaleCount(AComparison)]);
end;

/// <summary>Rat zu toten Einträgen: im strukturgleichen Lauf (AShapes >= 0) mit dessen Schalter, denn der wortgleiche
/// übernimmt strukturgleiche Einträge unverändert.</summary>
function StaleAdviceOf(AShapes: Integer): string;
var
  mMode: string;
begin
  mMode := '';
  if AShapes >= 0 then
  begin
    mMode := '=structure';
  end;
  Result := cTexts[TLinterDuplicatesText.StaleAdvice].Fmt([mMode]);
end;

class function TLinterDuplicates.RenderText(const AComparison: TDuplicateComparison; AGroups: Integer;
  AShapes: Integer): string;
var
  mBuilder: TStringBuilder;
  mCopies: TDuplicateNewCopies;
  mStale: TDuplicateBaselineGroup;
  mKey: string;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mCopies in AComparison.NewCopies do
    begin
      AppendCopies(mBuilder, mCopies);
    end;
    for mStale in AComparison.Stale do
    begin
      for mKey in mStale.Members do
      begin
        mBuilder.Append(cTexts[TLinterDuplicatesText.Stale].Fmt([mKey])).Append(#10);
      end;
    end;
    mBuilder.Append(SummaryOf(AComparison, AGroups, AShapes)).Append(#10);
    if Length(AComparison.NewCopies) > 0 then
    begin
      mBuilder.Append(cTexts[TLinterDuplicatesText.Advice].Text).Append(#10);
    end;
    if Length(AComparison.Stale) > 0 then
    begin
      mBuilder.Append(StaleAdviceOf(AShapes)).Append(#10);
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

function CopiesJson(const ACopies: TDuplicateNewCopies): string;
var
  mMembers: TArray<string>;
  mMember: TDuplicateBodyMember;
  mStructure: Boolean;
  mNames, mShape: string;
begin
  mMembers := nil;
  mStructure := TDuplicateBodies.IsStructure(ACopies.Group.Hash);
  for mMember in ACopies.Group.Members do
  begin
    mNames := '';
    if mStructure then
    begin
      mNames := ', "names": ' + TJsonText.List(mMember.Names);
    end;
    mMembers := mMembers + [Format('{"path": %s, "routine": %s, "line": %d, "new": %s%s}',
      [TJsonText.Quote(mMember.Path), TJsonText.Quote(mMember.Routine), mMember.Line,
      LowerCase(BoolToStr(IsNew(ACopies, mMember.Key), True)), mNames])];
  end;
  mShape := '';
  if mStructure then
  begin
    mShape := Format(', "structure": true, "tokens": %d', [ACopies.Group.Tokens]);
  end;
  Result := Format('{"hash": %s, "lines": %d%s, "newGroup": %s, "members": [%s]}',
    [TJsonText.Quote(ACopies.Group.Hash), ACopies.Group.BodyLines, mShape, LowerCase(BoolToStr(ACopies.NewGroup,
    True)), string.Join(', ', mMembers)]);
end;

class function TLinterDuplicates.RenderJson(const AComparison: TDuplicateComparison; AGroups: Integer;
  AShapes: Integer): string;
var
  mCopies: TArray<string>;
  mStale: TArray<string>;
  mIndex: Integer;
  mShapes: string;
begin
  mCopies := nil;
  for mIndex := 0 to High(AComparison.NewCopies) do
  begin
    mCopies := mCopies + [CopiesJson(AComparison.NewCopies[mIndex])];
  end;
  mStale := nil;
  for mIndex := 0 to High(AComparison.Stale) do
  begin
    mStale := mStale + [Format('{"hash": %s, "members": %s}', [TJsonText.Quote(AComparison.Stale[mIndex].Hash),
      TJsonText.List(AComparison.Stale[mIndex].Members)])];
  end;
  mShapes := '';
  if AShapes >= 0 then
  begin
    mShapes := Format(', "shapes": %d', [AShapes]);
  end;
  Result := Format('{"groups": %d%s, "known": %d, "newCopies": [%s], "stale": [%s]}'#10, [AGroups, mShapes,
    AComparison.KnownGroups, string.Join(', ', mCopies), string.Join(', ', mStale)]);
end;

type
  /// <summary>Gefundene Gruppen eines Laufs mit den Einstellungen, gegen die sie geprüft werden.</summary>
  TDuplicatesFound = record
    Groups: TArray<TDuplicateBodyGroup>;
    /// <summary>Zahl der strukturgleichen Gruppen; -1 im wortgleichen Lauf.</summary>
    Shapes: Integer;
    Units: Integer;
    MinLines: Integer;
    MinTokens: Integer;
    BaselinePath: string;
    /// <summary>Eine Datei war nicht lesbar: Die Gruppen sind unvollständig, die Baseline bleibt stehen.</summary>
    ReadFailed: Boolean;
    function Structure: Boolean;
  end;

function TDuplicatesFound.Structure: Boolean;
begin
  Result := Shapes >= 0;
end;

/// <summary>Gruppen über die Dateien des Ziels, mit --check-duplicates=structure auch die strukturgleichen.</summary>
function FindAll(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget;
  const AHost: TCoreLinterHost): TDuplicatesFound;
var
  mSettings: TServerSettings;
  mRuleOptions, mRoot: string;
  mFiles: TArray<string>;
  mSources: TPascalSourceFunc;
  mUnits: TArray<TDuplicateBodyUnit>;
  mShapes: TArray<TDuplicateBodyGroup>;
begin
  mSettings := TLinterSettings.Load(ATarget.ConfigRoot);
  AHost.Encodings.SetFolder(ATarget.ConfigRoot, mSettings.DefaultEncoding);
  mRuleOptions := RuleOptionsOf(mSettings);
  Result := Default(TDuplicatesFound);
  Result.MinLines := TRuleOptions.Int(mRuleOptions, 'minLines', TDuplicateBodies.cMinBodyLines);
  Result.MinTokens := TRuleOptions.Int(mRuleOptions, 'minTokens', TDuplicateShapes.cMinTokens);
  Result.BaselinePath := BaselinePathOf(AOptions, ATarget.ConfigRoot);
  mFiles := TLinterFiles.Collect(AOptions.CheckTarget, mSettings, AHost.InstalledVersions, AHost.Encodings, mRoot,
    mSources);
  mUnits := UnitsOf(mFiles, mRoot, TLinterSettings.ConfigFolderOf(ATarget.ConfigRoot), mSettings,
    TLinterSettings.FilterOf(AOptions), TRuleOptions.Strings(mRuleOptions, 'exclude', nil),
    AOptions.DuplicatesStructure, AHost.Encodings, Result.ReadFailed);
  Result.Units := Length(mUnits);
  Result.Groups := TDuplicateBodies.Find(mUnits, Result.MinLines);
  Result.Shapes := -1;
  if AOptions.DuplicatesStructure then
  begin
    mShapes := TDuplicateBodies.FindStructure(mUnits, Result.MinTokens, Result.MinLines);
    Result.Shapes := Length(mShapes);
    Result.Groups := Result.Groups + mShapes;
  end;
end;

/// <summary>--update-baseline: Der wortgleiche Lauf übernimmt die strukturgleichen Einträge der alten Baseline.
/// </summary>
function WriteBaseline(const AFound: TDuplicatesFound): Integer;
var
  mBaseline: TDuplicateBaseline;
  mFormat: TFileFormat;
begin
  mBaseline := TDuplicateBaseline.FromGroups(AFound.Groups, AFound.MinLines);
  if AFound.Structure then
  begin
    mBaseline.MinTokens := AFound.MinTokens;
  end
  else if TFile.Exists(AFound.BaselinePath) then
  begin
    try
      mBaseline.KeepStructure(TDuplicateBaseline.Parse(TFileEncoding.LoadFromFile(AFound.BaselinePath, nil, mFormat)));
    except
      // Eine unlesbare Baseline wird wie bisher überschrieben; strukturgleiche Einträge gibt es dann keine.
      on EDuplicateBaseline do
      begin
        mBaseline.MinTokens := 0;
      end;
    end;
  end;
  TLinterOutput.SaveUtf8(AFound.BaselinePath, mBaseline.ToJson);
  TLinterOutput.Error(cTexts[TLinterDuplicatesText.Written].Fmt([AFound.BaselinePath, Length(mBaseline.Groups),
    mBaseline.MemberCount, AFound.Units]));
  Result := TFindingsOutput.cExitClean;
end;

/// <summary>Prüfung bzw. --update-baseline über die Dateien des Ziels.</summary>
function Execute(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget; const AHost: TCoreLinterHost):
  Integer;
var
  mFound: TDuplicatesFound;
  mBaseline: TDuplicateBaseline;
  mComparison: TDuplicateComparison;
begin
  mFound := FindAll(AOptions, ATarget, AHost);
  if AOptions.UpdateBaseline and mFound.ReadFailed then
  begin
    TLinterBaseline.ReportKept(mFound.BaselinePath);
    Exit(TFindingsOutput.cExitFailure);
  end;
  if AOptions.UpdateBaseline then
  begin
    Exit(WriteBaseline(mFound));
  end;
  if not LoadBaseline(mFound.BaselinePath, mFound.MinLines, mBaseline) or
    (mFound.Structure and MinTokensDiffer(mBaseline, mFound.MinTokens)) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  if not mFound.Structure then
  begin
    mBaseline := mBaseline.Part(False);
  end;
  mComparison := mBaseline.Compare(mFound.Groups);
  if AOptions.CheckFormat = TFindingsFormat.Json then
  begin
    TLinterOutput.Write(AOptions, TLinterDuplicates.RenderJson(mComparison, Length(mFound.Groups), mFound.Shapes));
  end
  else
  begin
    TLinterOutput.Write(AOptions, TLinterDuplicates.RenderText(mComparison, Length(mFound.Groups), mFound.Shapes));
  end;
  Result := TFindingsOutput.cExitClean;
  if mFound.ReadFailed then
  begin
    Result := TFindingsOutput.cExitFailure;
  end
  else if not mComparison.Clean then
  begin
    Result := TFindingsOutput.cExitFindings;
  end;
end;

class function TLinterDuplicates.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer;
var
  mTarget: TLinterTarget;
begin
  TLinterOutput.Warnings(AOptions);
  if not (AOptions.CheckFormat in [TFindingsFormat.Text, TFindingsFormat.Json]) then
  begin
    TLinterOutput.Error(cTexts[TLinterDuplicatesText.BadFormat].Text);
    Exit(TFindingsOutput.cExitFailure);
  end;
  if not TLinterTarget.Resolve(AOptions.CheckTarget, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    Result := Execute(AOptions, mTarget, AHost);
  except
    on E: Exception do
    begin
      TLinterOutput.Error(Format('%s: %s', [E.ClassName, E.Message]));
      Result := TFindingsOutput.cExitFailure;
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.Duplicates', cTexts);

end.
