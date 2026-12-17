/// <summary>Leck-Rückspiel (#3840): Create-Stellen, die im Leckbericht eines Testlaufs ein Leck hinterlassen haben,
/// ohne dass eine Prüfregel meldet.</summary>
/// <remarks>
/// Leck-Rückspiel (#3840): Welche Create-Stellen im Quelltext haben im Leckbericht eines Testlaufs ein Leck
/// hinterlassen, ohne dass eine Prüfregel dort meldet? Jeder Stapel des Berichts (TLeakReportReader) wird auf seine
/// Stelle im Quelltext des Projekts zurückgeführt: der oberste Rahmen, dessen aufgelöste Datei zum Projekt gehört
/// und dessen Routine zur Unit dieser Datei passt (Routinen ohne eigene Zeileninfo, etwa Generika der RTL, tragen
/// sonst die Zeile einer fremden Unit). Stapel ohne solche Stelle werden gezählt und im Ergebnis ausgewiesen.
///
/// Eine Stelle gilt als gedeckt, wenn ein Befund derselben Datei höchstens cLineWindow Zeilen von ihr entfernt
/// liegt (die Zeilennummer der Map ist die der aufrufenden Anweisung, ein Befund steht oft am Ausdruck davor oder
/// dahinter). Befunde liefert der Aufrufer (--check bzw. get_diagnostics); die Unit liest weder Dateien noch
/// startet sie die Prüfung.
///
/// JSON (Format 1, Zeilen ab 1):
///   {"format": 1, "stacks": 12, "gapCount": 1, "unmatchedStacks": 4, "unmatchedBytes": 220,
///    "omittedStacks": 0, "omittedBytes": 0,
///    "sites": [{"state": "gap", "file": "Atlas.Core.Tracker.Export.pas", "line": 212, "routine": "…",
///               "bytes": 96, "blocks": 2, "grown": false, "rules": []}]}</remarks>
unit Atlas.Common.Leaks.Gaps;

interface

uses
  Atlas.Common.Leaks.Contract;

type
  TLeakGaps = class
  public const
    cFormat = 1;
    cLineWindow = 2;
  public
    /// <summary>Stellen der Stapel in den AProjectFiles (volle Pfade; verglichen wird der Dateiname ohne Groß- und
    /// Kleinschreibung) mit den Regeln aus AFindings, die dort melden.</summary>
    class function Analyze(const AReport: TLeakReport; const AProjectFiles: TArray<string>;
      const AFindings: TArray<TLeakGapFinding>): TLeakGapResult; static;
    /// <summary>Text für Menschen: Zusammenfassung, je Stelle eine Zeile, dann die nicht zuordenbaren Stapel.</summary>
    class function Text(const AResult: TLeakGapResult): string; static;
    /// <summary>Daten wie im Kopf der Unit.</summary>
    class function Json(const AResult: TLeakGapResult): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TLeakGapsText = (Summary, NoRule, CoveredBy, Grown, BlocksBytes, Unmatched, Omitted, Nothing);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLeakGapsText] of TAtlasText = (
    (De: '%d Lecks mit Create-Stelle, davon %d ohne Befund'; En: '%d leaks with a create site, %d without a finding'),
    (De: 'keine Regel meldet hier'; En: 'no rule reports here'),
    (De: 'gedeckt durch %s'; En: 'covered by %s'),
    (De: 'vergrößert'; En: 'grown'),
    (De: '%d Blöcke / %d Byte'; En: '%d blocks / %d bytes'),
    (De: '%d Stapel (%d Byte) ohne Stelle im Quelltext des Projekts'; En: '%d stacks (%d bytes) without a site in the project source'),
    (De: '%d Stapel (%d Byte) nur gezählt, nicht im Bericht'; En: '%d stacks (%d bytes) only counted, not in the report'),
    (De: 'Der Bericht enthält keine Stapel.'; En: 'The report contains no stacks.'));
  cStateNames: array[TLeakGapState] of string = ('gap', 'covered');

/// <summary>Dateiname ohne Pfad, klein; / und \ gelten beide als Trenner.</summary>
function KeyOf(const AFileName: string): string;
var
  mText: string;
begin
  mText := AFileName.Replace('/', '\');
  Result := LowerCase(Copy(mText, LastDelimiter('\', mText) + 1, MaxInt));
end;

function UnitOf(const AFileName: string): string;
begin
  Result := ChangeFileExt(Copy(AFileName, LastDelimiter('\/', AFileName) + 1, MaxInt), '');
end;

/// <summary>Index des obersten Rahmens, der eine Stelle im Projekt ist; -1 ohne.</summary>
function SiteIndex(const AStack: TLeakStack; AFiles: TDictionary<string, string>): Integer;
var
  mFrame: TLeakFrame;
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AStack.Frames) do
  begin
    mFrame := AStack.Frames[mIndex];
    if (mFrame.FileName <> '') and (mFrame.Line > 0) and AFiles.ContainsKey(KeyOf(mFrame.FileName)) and
      StartsText(UnitOf(mFrame.FileName), mFrame.Routine) then
    begin
      Result := mIndex;
      Exit;
    end;
  end;
end;

/// <summary>Regeln der Befunde derselben Datei im Zeilenfenster, ohne Doppelte, nach Namen.</summary>
function RulesAt(const AFileKey: string; ALine: Integer; const AFindings: TArray<TLeakGapFinding>):
  TArray<string>;
var
  mFinding: TLeakGapFinding;
  mRules: TDictionary<string, Boolean>;
begin
  mRules := TDictionary<string, Boolean>.Create;
  try
    for mFinding in AFindings do
    begin
      if (KeyOf(mFinding.FileName) = AFileKey) and (Abs(mFinding.Line - ALine) <= TLeakGaps.cLineWindow) then
      begin
        mRules.AddOrSetValue(mFinding.RuleId, True);
      end;
    end;
    Result := mRules.Keys.ToArray;
    TArray.Sort<string>(Result);
  finally
    mRules.Free;
  end;
end;

function CompareEntries(const ALeft, ARight: TLeakGapEntry): Integer;
begin
  Result := Ord(ALeft.State) - Ord(ARight.State);
  if Result = 0 then
  begin
    Result := CompareValue(ARight.Bytes, ALeft.Bytes);
  end;
  if Result = 0 then
  begin
    Result := CompareText(ALeft.FileName, ARight.FileName);
  end;
  if Result = 0 then
  begin
    Result := CompareValue(ALeft.Line, ARight.Line);
  end;
end;

procedure SortEntries(var AEntries: TArray<TLeakGapEntry>);
begin
  TArray.Sort<TLeakGapEntry>(AEntries, TComparer<TLeakGapEntry>.Construct(CompareEntries));
end;

function FilesOf(const AProjectFiles: TArray<string>): TDictionary<string, string>;
var
  mFile: string;
begin
  Result := TDictionary<string, string>.Create;
  for mFile in AProjectFiles do
  begin
    Result.AddOrSetValue(KeyOf(mFile), mFile);
  end;
end;

/// <summary>Trägt den Stapel an seiner Stelle in AEntries ein; Stellen mit gleicher Datei und Zeile addieren.</summary>
procedure AddSite(const AStack: TLeakStack; const AFrame: TLeakFrame; const AFile: string;
  AEntries: TList<TLeakGapEntry>; AIndexes: TDictionary<string, Integer>);
var
  mKey: string;
  mIndex: Integer;
  mEntry: TLeakGapEntry;
begin
  mKey := KeyOf(AFile) + ':' + IntToStr(AFrame.Line);
  if AIndexes.TryGetValue(mKey, mIndex) then
  begin
    mEntry := AEntries[mIndex];
    Inc(mEntry.Bytes, AStack.Bytes);
    Inc(mEntry.Blocks, AStack.Blocks);
    mEntry.Grown := mEntry.Grown and AStack.Grown;
    AEntries[mIndex] := mEntry;
    Exit;
  end;
  mEntry := Default(TLeakGapEntry);
  mEntry.FileName := AFile;
  mEntry.Line := AFrame.Line;
  mEntry.Routine := AFrame.Routine;
  mEntry.Bytes := AStack.Bytes;
  mEntry.Blocks := AStack.Blocks;
  mEntry.Grown := AStack.Grown;
  AIndexes.Add(mKey, AEntries.Count);
  AEntries.Add(mEntry);
end;

{ TLeakGaps }

class function TLeakGaps.Analyze(const AReport: TLeakReport; const AProjectFiles: TArray<string>;
  const AFindings: TArray<TLeakGapFinding>): TLeakGapResult;
var
  mFiles: TDictionary<string, string>;
  mIndexes: TDictionary<string, Integer>;
  mEntries: TList<TLeakGapEntry>;
  mStack: TLeakStack;
  mEntry: TLeakGapEntry;
  mSite: Integer;
  mPath: string;
  mIndex: Integer;
begin
  Result := Default(TLeakGapResult);
  Result.Stacks := Length(AReport.Stacks);
  Result.OmittedStacks := AReport.OmittedStacks;
  Result.OmittedBytes := AReport.OmittedBytes;
  mFiles := FilesOf(AProjectFiles);
  mIndexes := TDictionary<string, Integer>.Create;
  mEntries := TList<TLeakGapEntry>.Create;
  try
    for mStack in AReport.Stacks do
    begin
      mSite := SiteIndex(mStack, mFiles);
      if mSite < 0 then
      begin
        Inc(Result.UnmatchedStacks);
        Inc(Result.UnmatchedBytes, mStack.Bytes);
        Continue;
      end;
      mFiles.TryGetValue(KeyOf(mStack.Frames[mSite].FileName), mPath);
      AddSite(mStack, mStack.Frames[mSite], mPath, mEntries, mIndexes);
    end;
    for mIndex := 0 to mEntries.Count - 1 do
    begin
      mEntry := mEntries[mIndex];
      mEntry.Rules := RulesAt(KeyOf(mEntry.FileName), mEntry.Line, AFindings);
      if Length(mEntry.Rules) > 0 then
      begin
        mEntry.State := TLeakGapState.Covered;
      end
      else
      begin
        Inc(Result.GapCount);
      end;
      mEntries[mIndex] := mEntry;
    end;
    Result.Entries := mEntries.ToArray;
    SortEntries(Result.Entries);
  finally
    mEntries.Free;
    mIndexes.Free;
    mFiles.Free;
  end;
end;

function EntryText(const AEntry: TLeakGapEntry): string;
var
  mNote: string;
begin
  if AEntry.State = TLeakGapState.Gap then
  begin
    mNote := cTexts[TLeakGapsText.NoRule].Text;
  end
  else
  begin
    mNote := cTexts[TLeakGapsText.CoveredBy].Fmt([string.Join(', ', AEntry.Rules)]);
  end;
  Result := Format('  %s:%d   %s   %s', [ExtractFileName(AEntry.FileName), AEntry.Line,
    cTexts[TLeakGapsText.BlocksBytes].Fmt([AEntry.Blocks, AEntry.Bytes]), mNote]);
  if AEntry.Grown then
  begin
    Result := Result + ' (' + cTexts[TLeakGapsText.Grown].Text + ')';
  end;
  Result := Result + sLineBreak;
end;

class function TLeakGaps.Text(const AResult: TLeakGapResult): string;
var
  mEntry: TLeakGapEntry;
begin
  if AResult.Stacks = 0 then
  begin
    Exit(cTexts[TLeakGapsText.Nothing].Text + sLineBreak);
  end;
  Result := cTexts[TLeakGapsText.Summary].Fmt([Length(AResult.Entries), AResult.GapCount]) + sLineBreak +
    sLineBreak;
  for mEntry in AResult.Entries do
  begin
    Result := Result + EntryText(mEntry);
  end;
  if AResult.UnmatchedStacks > 0 then
  begin
    Result := Result + sLineBreak + cTexts[TLeakGapsText.Unmatched].Fmt([AResult.UnmatchedStacks,
      AResult.UnmatchedBytes]) + sLineBreak;
  end;
  if AResult.OmittedStacks > 0 then
  begin
    Result := Result + cTexts[TLeakGapsText.Omitted].Fmt([AResult.OmittedStacks, AResult.OmittedBytes]) +
      sLineBreak;
  end;
end;

function SiteJson(const AEntry: TLeakGapEntry): TJSONObject;
var
  mRules: TJSONArray;
  mRule: string;
begin
  Result := TJSONObject.Create;
  Result.AddPair('state', cStateNames[AEntry.State]);
  Result.AddPair('file', AEntry.FileName);
  Result.AddPair('line', TJSONNumber.Create(AEntry.Line));
  Result.AddPair('routine', AEntry.Routine);
  Result.AddPair('bytes', TJSONNumber.Create(AEntry.Bytes));
  Result.AddPair('blocks', TJSONNumber.Create(AEntry.Blocks));
  Result.AddPair('grown', TJSONBool.Create(AEntry.Grown));
  mRules := TJSONArray.Create;
  for mRule in AEntry.Rules do
  begin
    mRules.Add(mRule);
  end;
  Result.AddPair('rules', mRules);
end;

class function TLeakGaps.Json(const AResult: TLeakGapResult): string;
var
  mRoot: TJSONObject;
  mSites: TJSONArray;
  mEntry: TLeakGapEntry;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(cFormat));
    mRoot.AddPair('stacks', TJSONNumber.Create(AResult.Stacks));
    mRoot.AddPair('gapCount', TJSONNumber.Create(AResult.GapCount));
    mRoot.AddPair('unmatchedStacks', TJSONNumber.Create(AResult.UnmatchedStacks));
    mRoot.AddPair('unmatchedBytes', TJSONNumber.Create(AResult.UnmatchedBytes));
    mRoot.AddPair('omittedStacks', TJSONNumber.Create(AResult.OmittedStacks));
    mRoot.AddPair('omittedBytes', TJSONNumber.Create(AResult.OmittedBytes));
    mSites := TJSONArray.Create;
    mRoot.AddPair('sites', mSites);
    for mEntry in AResult.Entries do
    begin
      mSites.AddElement(SiteJson(mEntry));
    end;
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Leaks.Gaps', cTexts);

end.
