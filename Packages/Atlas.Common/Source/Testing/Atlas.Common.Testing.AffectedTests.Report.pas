/// <summary>Gibt die betroffenen Tests aus: als Bericht für Menschen, als JSON für atlas/affectedTests und
/// get_affected_tests, als Argument --run für die Test-exe und als Liste für FpcTests.txt.</summary>
/// <remarks>
/// Ausgabe der betroffenen Tests (#1353): Bericht für Menschen, JSON für atlas/affectedTests und
/// get_affected_tests (auch zurückgelesen im Plugin), das Argument --run:… für die Test-exe und die Liste für
/// Tools/Linux/FpcTests.txt (fpclist, #4053).</remarks>
unit Atlas.Common.Testing.AffectedTests.Report;

interface

uses
  System.JSON,
  Atlas.Common.Testing.AffectedTests.Types;

type
  /// <summary>Listen des FPC-Testlaufs für das Format fpclist (#4053): Tools/Linux/FpcTests.txt und
  /// Tools/Linux/FpcTestsOffen.txt.</summary>
  TAffectedFpcLists = record
    /// <summary>Einträge aus FpcTests.txt; nil = ohne Liste (dann zählt jede Testunit).</summary>
    Listed: TArray<string>;
    /// <summary>Testunits aus FpcTestsOffen.txt (laufen unter FPC noch nicht).</summary>
    Open: TArray<string>;
    /// <summary>Grund je Eintrag von Open (zweite Spalte).</summary>
    OpenReasons: TArray<string>;
    /// <summary>Aus dem Text beider Listen; Leerzeilen und Kommentare (#) zählen nicht, Spalten trennt ein Tab.
    /// </summary>
    class function Parse(const AListed, AOpen: string): TAffectedFpcLists; static;
    /// <summary>Beide Listen unter dem Repository ARoot, soweit vorhanden.</summary>
    class function Load(const ARoot: string): TAffectedFpcLists; static;
  end;

  TAffectedReport = class
  public
    /// <summary>text (oder leer), json, dunitx, fpclist; False sonst.</summary>
    class function TryParseFormat(const AText: string; out AFormat: TAffectedFormat): Boolean; static;
    /// <summary>Ergebnis als Text im gewählten Format: json über ToJson, dunitx über DUnitXArgument ('' wenn das
    /// Argument zu lang wird), fpclist über FpcList ohne Listen, sonst ToText.</summary>
    class function Render(const AResult: TAffectedResult; AFormat: TAffectedFormat): string; static;
    /// <summary>Bericht für Menschen.</summary>
    class function ToText(const AResult: TAffectedResult): string; static;
    /// <summary>Antwort von atlas/affectedTests und get_affected_tests mit format json; der Aufrufer übernimmt das
    /// Objekt.</summary>
    class function ToJson(const AResult: TAffectedResult): TJSONObject; static;
    /// <summary>Argument --run:… für die Test-exe; '' bei allen Tests, ohne Tests oder wenn es zu lang wird
    /// (dann False).</summary>
    class function DUnitXArgument(const AResult: TAffectedResult; out AArgument: string): Boolean; static;
    /// <summary>Format fpclist: je betroffene Testunit eine Zeile wie in FpcTests.txt, nach Name sortiert;
    /// Testunits aus ALists.Open und solche außerhalb von ALists.Listed als Kommentar am Ende.</summary>
    class function FpcList(const AResult: TAffectedResult; const ALists: TAffectedFpcLists): string; static;
    /// <summary>Gelesenes Ergebnis von atlas/affectedTests (Plugin, Tests).</summary>
    class function FromJson(const AValue: TJSONValue): TAffectedResult; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Semantics.Impact,
  Atlas.Text.DUnitX.CommandLine,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TAffectedReportText = (AllTestsNeeded, NoAffectedTestsComparedWith, AffectedTestsComparedWithDepth, Changed,
    LimitsReachedCheckWithGreater, WithoutInfluenceOnTestsFiles, NoTestUnitUses, TestUnitsUse, AllLevels,
    UpToDepth, FpcOpen, FpcDelphiOnly);

const
  cTexts: array[TAffectedReportText] of TAtlasText = (
    (De: 'Alle Tests nötig: %s.'; En: 'All tests needed: %s.'),
    (De: 'Keine betroffenen Tests gegenüber %s (Tiefe %d).'; En: 'No affected tests compared with %s (depth %d).'),
    (De: '%d betroffene Tests gegenüber %s (Tiefe %d), davon %d ganze Fixtures:';
     En: '%d affected tests compared with %s (depth %d), %d of them whole fixtures:'),
    (De: 'Geändert (%d):'; En: 'Changed (%d):'),
    (De: 'Grenzen erreicht: %s; mit größerer Tiefe oder allen Tests prüfen.';
     En: 'Limits reached: %s; check with greater depth or all tests.'),
    (De: 'Ohne Einfluss auf Tests: %d Dateien.'; En: 'Without influence on tests: %d files.'),
    (De: 'Keine Testunit bindet %s ein (%s).'; En: 'No test unit uses %s (%s).'),
    (De: '%d Testunits binden %s ein (%s):'; En: '%d test units use %s (%s):'),
    (De: 'über alle Ebenen'; En: 'over all levels'),
    (De: 'bis Tiefe %d'; En: 'up to depth %d'),
    (De: 'Bindet ein, läuft unter FPC nicht (Tools/Linux/FpcTestsOffen.txt):';
     En: 'Uses it, does not run under FPC (Tools/Linux/FpcTestsOffen.txt):'),
    (De: 'Nur unter Delphi (nicht in Tools/Linux/FpcTests.txt):';
     En: 'Only under Delphi (not in Tools/Linux/FpcTests.txt):'));

  cFpcListFile = 'FpcTests.txt';
  cFpcOpenFile = 'FpcTestsOffen.txt';

{$SCOPEDENUMS OFF}

{ TAffectedFpcLists }

/// <summary>Zeilen mit Inhalt ohne Kommentare, ohne Leerraum am Rand.</summary>
function EntryLines(const AText: string): TArray<string>;
var
  mLine, mText: string;
begin
  Result := nil;
  for mLine in AText.Split([#10]) do
  begin
    mText := mLine.Replace(#$FEFF, '').Trim;
    if (mText <> '') and not mText.StartsWith('#') then
    begin
      Result := Result + [mText];
    end;
  end;
end;

class function TAffectedFpcLists.Parse(const AListed, AOpen: string): TAffectedFpcLists;
var
  mLine: string;
  mParts: TArray<string>;
begin
  Result := Default(TAffectedFpcLists);
  for mLine in EntryLines(AListed) do
  begin
    Result.Listed := Result.Listed + [mLine.Split([#9])[0].Trim];
  end;
  for mLine in EntryLines(AOpen) do
  begin
    mParts := mLine.Split([#9]) + [''];
    Result.Open := Result.Open + [mParts[0].Trim];
    Result.OpenReasons := Result.OpenReasons + [mParts[1].Trim];
  end;
end;

function ListText(const ARoot, AName: string): string;
var
  mFileName: string;
begin
  mFileName := TPath.Combine(TPath.Combine(TPath.Combine(ARoot, 'Tools'), 'Linux'), AName);
  Result := '';
  if TFile.Exists(mFileName) then
  begin
    Result := TFile.ReadAllText(mFileName, TEncoding.UTF8);
  end;
end;

class function TAffectedFpcLists.Load(const ARoot: string): TAffectedFpcLists;
begin
  Result := Parse(ListText(ARoot, cFpcListFile), ListText(ARoot, cFpcOpenFile));
end;

{ TAffectedReport }

class function TAffectedReport.TryParseFormat(const AText: string; out AFormat: TAffectedFormat): Boolean;
begin
  Result := True;
  if (AText = '') or SameText(AText, 'text') then
  begin
    AFormat := TAffectedFormat.Text;
  end
  else if SameText(AText, 'json') then
  begin
    AFormat := TAffectedFormat.Json;
  end
  else if SameText(AText, 'dunitx') then
  begin
    AFormat := TAffectedFormat.DUnitX;
  end
  else if SameText(AText, 'fpclist') then
  begin
    AFormat := TAffectedFormat.FpcList;
  end
  else
  begin
    AFormat := TAffectedFormat.Text;
    Result := False;
  end;
end;

class function TAffectedReport.Render(const AResult: TAffectedResult; AFormat: TAffectedFormat): string;
var
  mJson: TJSONObject;
begin
  case AFormat of
    TAffectedFormat.Json:
      begin
        mJson := ToJson(AResult);
        try
          Result := mJson.ToJSON([]);
        finally
          mJson.Free;
        end;
      end;
    TAffectedFormat.DUnitX:
      if not DUnitXArgument(AResult, Result) then
      begin
        Result := '';
      end;
    TAffectedFormat.FpcList:
      Result := FpcList(AResult, Default(TAffectedFpcLists));
  else
    Result := ToText(AResult);
  end;
end;

class function TAffectedReport.DUnitXArgument(const AResult: TAffectedResult; out AArgument: string): Boolean;
var
  mRun: string;
begin
  AArgument := '';
  Result := True;
  if AResult.All or (Length(AResult.Tests) = 0) then
  begin
    Exit;
  end;
  mRun := string.Join(',', AResult.RunNames);
  if Length(mRun) > TDUnitXCommandLine.cMaxRunLength then
  begin
    Exit(False);
  end;
  AArgument := '--run:' + mRun;
end;

/// <summary>Je Test der Name und darunter seine Gründe.</summary>
function EntryLinesOf(const AResult: TAffectedResult): TArray<string>;
var
  mTest: TAffectedTest;
  mReason: TAffectedReason;
begin
  Result := nil;
  for mTest in AResult.Tests do
  begin
    Result := Result + ['  ' + mTest.Name];
    for mReason in mTest.Reasons do
    begin
      Result := Result + ['    ← ' + mReason.Text];
    end;
  end;
end;

/// <summary>Kopf und Testunits zu gesuchten Units (#4053); Tiefe 0 = alle Ebenen.</summary>
function UnitTestLines(const AResult: TAffectedResult): TArray<string>;
var
  mUnits, mDepth: string;
begin
  mUnits := string.Join(', ', AResult.Units);
  if AResult.Depth > 0 then
  begin
    mDepth := cTexts[TAffectedReportText.UpToDepth].Fmt([AResult.Depth]);
  end
  else
  begin
    mDepth := cTexts[TAffectedReportText.AllLevels].Text;
  end;
  if Length(AResult.Tests) = 0 then
  begin
    Exit(TArray<string>.Create(cTexts[TAffectedReportText.NoTestUnitUses].Fmt([mUnits, mDepth])));
  end;
  Result := TArray<string>.Create(cTexts[TAffectedReportText.TestUnitsUse].Fmt([Length(AResult.Tests), mUnits,
    mDepth])) + EntryLinesOf(AResult);
end;

/// <summary>Kopf und Tests mit Gründen.</summary>
function TestLines(const AResult: TAffectedResult): TArray<string>;
var
  mTest: TAffectedTest;
  mFixtures: Integer;
begin
  if AResult.All then
  begin
    Exit(TArray<string>.Create(cTexts[TAffectedReportText.AllTestsNeeded].Fmt([AResult.AllReason])));
  end;
  if AResult.Units <> nil then
  begin
    Exit(UnitTestLines(AResult));
  end;
  if Length(AResult.Tests) = 0 then
  begin
    Exit(TArray<string>.Create(cTexts[TAffectedReportText.NoAffectedTestsComparedWith].Fmt([AResult.Base,
      AResult.Depth])));
  end;
  mFixtures := 0;
  for mTest in AResult.Tests do
  begin
    if mTest.Method = '' then
    begin
      Inc(mFixtures);
    end;
  end;
  Result := TArray<string>.Create(cTexts[TAffectedReportText.AffectedTestsComparedWithDepth].Fmt([Length(AResult.Tests),
    AResult.Base, AResult.Depth, mFixtures])) + EntryLinesOf(AResult);
end;

function ChangeLines(const AResult: TAffectedResult): TArray<string>;
var
  mChange: TAffectedChange;
begin
  Result := nil;
  if Length(AResult.Changes) = 0 then
  begin
    Exit;
  end;
  Result := TArray<string>.Create('', cTexts[TAffectedReportText.Changed].Fmt([Length(AResult.Changes)]));
  for mChange in AResult.Changes do
  begin
    Result := Result + [Format('  %s (%s, %s)', [mChange.Text, mChange.Place, ExtractFileName(mChange.Source)])];
  end;
end;

function LimitNames(ALimits: TImpactLimits): TArray<string>;
var
  mLimit: TImpactLimit;
begin
  Result := nil;
  for mLimit := Low(TImpactLimit) to High(TImpactLimit) do
  begin
    if mLimit in ALimits then
    begin
      Result := Result + [TImpactAnalysis.LimitName(mLimit)];
    end;
  end;
end;

class function TAffectedReport.ToText(const AResult: TAffectedResult): string;
var
  mLines, mLimitNames: TArray<string>;
begin
  mLines := TestLines(AResult) + ChangeLines(AResult);
  if Length(AResult.Skipped) > 0 then
  begin
    mLines := mLines + ['', cTexts[TAffectedReportText.WithoutInfluenceOnTestsFiles].Fmt([Length(AResult.Skipped)])];
  end;
  mLimitNames := LimitNames(AResult.Limits);
  if mLimitNames <> nil then
  begin
    mLines := mLines + ['', cTexts[TAffectedReportText.LimitsReachedCheckWithGreater].Fmt([string.Join(', ',
      mLimitNames)])];
  end;
  if not AResult.All and (Length(AResult.Tests) > 0) then
  begin
    mLines := mLines + ['', 'run_tests tests: ' + string.Join(', ', AResult.RunNames)];
  end;
  Result := string.Join(sLineBreak, mLines) + sLineBreak;
end;

/// <summary>Testunits der Tests ohne Doppelte, nach Name sortiert.</summary>
function UnitNamesOf(const AResult: TAffectedResult): TArray<string>;
var
  mNames: TStringList;
  mTest: TAffectedTest;
  mIndex: Integer;
begin
  Result := nil;
  mNames := TStringList.Create;
  try
    mNames.CaseSensitive := False;
    mNames.Sorted := True;
    mNames.Duplicates := dupIgnore;
    for mTest in AResult.Tests do
    begin
      mNames.Add(mTest.UnitName);
    end;
    // Schleife statt ToStringArray: unter FPC liefert es TStringDynArray.
    for mIndex := 0 to mNames.Count - 1 do
    begin
      Result := Result + [mNames[mIndex]];
    end;
  finally
    mNames.Free;
  end;
end;

class function TAffectedReport.FpcList(const AResult: TAffectedResult; const ALists: TAffectedFpcLists): string;
var
  mLines, mOpen, mDelphiOnly: TArray<string>;
  mName: string;
  mIndex: Integer;
begin
  mLines := TArray<string>.Create('# ' + TestLines(AResult)[0]);
  mOpen := nil;
  mDelphiOnly := nil;
  for mName in UnitNamesOf(AResult) do
  begin
    mIndex := IndexText(mName, ALists.Open);
    if mIndex >= 0 then
    begin
      mOpen := mOpen + ['# ' + mName + #9 + ALists.OpenReasons[mIndex]];
    end
    else if (ALists.Listed <> nil) and (IndexText(mName, ALists.Listed) < 0) then
    begin
      mDelphiOnly := mDelphiOnly + ['# ' + mName];
    end
    else
    begin
      mLines := mLines + [mName];
    end;
  end;
  if mOpen <> nil then
  begin
    mLines := mLines + ['# ' + cTexts[TAffectedReportText.FpcOpen].Text] + mOpen;
  end;
  if mDelphiOnly <> nil then
  begin
    mLines := mLines + ['# ' + cTexts[TAffectedReportText.FpcDelphiOnly].Text] + mDelphiOnly;
  end;
  Result := string.Join(sLineBreak, mLines) + sLineBreak;
end;

function ReasonJson(const AReason: TAffectedReason): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('change', AReason.Change);
  Result.AddPair('path', TJsonBuild.Strings(AReason.Path));
  Result.AddPair('inferred', TJSONBool.Create(AReason.Inferred));
end;

function TestJson(const ATest: TAffectedTest): TJSONObject;
var
  mReasons: TJSONArray;
  mReason: TAffectedReason;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', ATest.Name);
  Result.AddPair('unit', ATest.UnitName);
  Result.AddPair('fixture', ATest.Fixture);
  Result.AddPair('method', ATest.Method);
  Result.AddPair('run', TJsonBuild.Strings(ATest.RunNames));
  Result.AddPair('uri', TDocumentUris.FromPath(ATest.FileName));
  Result.AddPair('line', TJSONNumber.Create(ATest.Line));
  mReasons := TJSONArray.Create;
  Result.AddPair('reasons', mReasons);
  for mReason in ATest.Reasons do
  begin
    mReasons.AddElement(ReasonJson(mReason));
  end;
end;

function ChangeJson(const AChange: TAffectedChange): TJSONObject;
const
  cKinds: array[TAffectedChangeKind] of string = ('symbol', 'unit');
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', cKinds[AChange.Kind]);
  Result.AddPair('name', AChange.Text);
  Result.AddPair('place', AChange.Place);
  Result.AddPair('uri', TDocumentUris.FromPath(AChange.Source));
end;

/// <summary>Adressen (uri) der Dateien AFiles, in derselben Reihenfolge.</summary>
function UrisOf(const AFiles: TArray<string>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    Result[mIndex] := TDocumentUris.FromPath(AFiles[mIndex]);
  end;
end;

function SkippedJson(const ASkipped: TArray<TAffectedSkipped>): TJSONArray;
var
  mSkip: TAffectedSkipped;
  mEntry: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mSkip in ASkipped do
  begin
    mEntry := TJSONObject.Create;
    Result.AddElement(mEntry);
    mEntry.AddPair('uri', TDocumentUris.FromPath(mSkip.FileName));
    mEntry.AddPair('reason', mSkip.Reason);
    mEntry.AddPair('outside', TJSONBool.Create(mSkip.Outside));
  end;
end;

class function TAffectedReport.ToJson(const AResult: TAffectedResult): TJSONObject;
var
  mTests, mChanges: TJSONArray;
  mTest: TAffectedTest;
  mChange: TAffectedChange;
begin
  Result := TJSONObject.Create;
  Result.AddPair('base', AResult.Base);
  if AResult.Units <> nil then
  begin
    Result.AddPair('units', TJsonBuild.Strings(AResult.Units));
  end;
  Result.AddPair('depth', TJSONNumber.Create(AResult.Depth));
  Result.AddPair('all', TJSONBool.Create(AResult.All));
  Result.AddPair('reason', AResult.AllReason);
  if AResult.All then
  begin
    Result.AddPair('run', TJSONArray.Create);
  end
  else
  begin
    Result.AddPair('run', TJsonBuild.Strings(AResult.RunNames));
  end;
  mTests := TJSONArray.Create;
  Result.AddPair('tests', mTests);
  for mTest in AResult.Tests do
  begin
    mTests.AddElement(TestJson(mTest));
  end;
  mChanges := TJSONArray.Create;
  Result.AddPair('changes', mChanges);
  for mChange in AResult.Changes do
  begin
    mChanges.AddElement(ChangeJson(mChange));
  end;
  Result.AddPair('files', TJsonBuild.Strings(UrisOf(AResult.Files)));
  Result.AddPair('skipped', SkippedJson(AResult.Skipped));
  Result.AddPair('limits', TImpactAnalysis.LimitsToJson(AResult.Limits));
end;

function ReasonOf(AEntry: TJSONObject): TAffectedReason;
begin
  Result := Default(TAffectedReason);
  AEntry.TryGetValue<string>('change', Result.Change);
  AEntry.TryGetValue<Boolean>('inferred', Result.Inferred);
  Result.Path := TJsonRead.Strings(AEntry, 'path');
end;

function TestOf(AEntry: TJSONObject): TAffectedTest;
var
  mUri: string;
  mReasons: TJSONArray;
  mItem: TJSONValue;
begin
  Result := Default(TAffectedTest);
  AEntry.TryGetValue<string>('name', Result.Name);
  AEntry.TryGetValue<string>('unit', Result.UnitName);
  AEntry.TryGetValue<string>('fixture', Result.Fixture);
  AEntry.TryGetValue<string>('method', Result.Method);
  AEntry.TryGetValue<Integer>('line', Result.Line);
  if AEntry.TryGetValue<string>('uri', mUri) then
  begin
    Result.FileName := TDocumentUris.ToPath(mUri);
  end;
  Result.RunNames := TJsonRead.Strings(AEntry, 'run');
  if not AEntry.TryGetValue<TJSONArray>('reasons', mReasons) then
  begin
    Exit;
  end;
  for mItem in mReasons do
  begin
    if mItem is TJSONObject then
    begin
      Result.Reasons := Result.Reasons + [ReasonOf(TJSONObject(mItem))];
    end;
  end;
end;

function LimitsOf(ALimits: TJSONObject): TImpactLimits;
var
  mLimit: TImpactLimit;
  mFlag: Boolean;
begin
  Result := [];
  for mLimit := Low(TImpactLimit) to High(TImpactLimit) do
  begin
    if ALimits.TryGetValue<Boolean>(TImpactAnalysis.LimitName(mLimit), mFlag) and mFlag then
    begin
      Include(Result, mLimit);
    end;
  end;
end;

class function TAffectedReport.FromJson(const AValue: TJSONValue): TAffectedResult;
var
  mRoot, mLimits: TJSONObject;
  mArray: TJSONArray;
  mItem: TJSONValue;
begin
  Result := Default(TAffectedResult);
  if not (AValue is TJSONObject) then
  begin
    Exit;
  end;
  mRoot := TJSONObject(AValue);
  mRoot.TryGetValue<string>('base', Result.Base);
  Result.Units := TJsonRead.Strings(mRoot, 'units');
  mRoot.TryGetValue<Integer>('depth', Result.Depth);
  mRoot.TryGetValue<Boolean>('all', Result.All);
  mRoot.TryGetValue<string>('reason', Result.AllReason);
  if mRoot.TryGetValue<TJSONArray>('tests', mArray) then
  begin
    for mItem in mArray do
    begin
      if mItem is TJSONObject then
      begin
        Result.Tests := Result.Tests + [TestOf(TJSONObject(mItem))];
      end;
    end;
  end;
  if mRoot.TryGetValue<TJSONObject>('limits', mLimits) then
  begin
    Result.Limits := LimitsOf(mLimits);
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Testing.AffectedTests.Report', cTexts);

end.
