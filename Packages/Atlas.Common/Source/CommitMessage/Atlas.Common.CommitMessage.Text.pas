/// <summary>Vorschlag einer Commit-Nachricht aus den geänderten Symbolen (#2587).</summary>
/// <remarks>
/// Text des Vorschlags einer Commit-Nachricht (#2587), ohne KI und für Git und SVN gleich:
///
///   Titel des aktuellen Issues samt Kennung (leer, wenn der Aufrufer keinen kennt)
///   (Leerzeile)
///   - Kasse.Drucken: neu TBelegDrucker.Erneut, geändert TBelegDrucker.Drucke
///   - Einstellungen: neu kasse.druck.kopien
///   - Tests: neu Kasse.Tests.Drucken (4 Tests)
///   - Changelog: 412-belege.md
///
/// Je Unit die Symbole aus TCommitSymbols nach neu, geändert und entfernt; Felder, Konstanten, Variablen,
/// Properties und Enum-Werte nur gezählt. Mehr als cMaxNames Namen eines Zustands werden nur gezählt. Eine Unit,
/// die sich nur außerhalb jedes Symbols geändert hat (uses, initialization, Include-Datei), steht mit „geändert“ da,
/// eine gelöschte mit ihren Typen und Routinen als „entfernt“;
/// reine Kommentar- und Leerzeilenänderungen ergeben keine Zeile. Neue Einstellungen sind neue Werte von "x-key" in
/// geänderten Schemas (*.schema.json), neue Tests neue DUnitX-Testmethoden je Testunit, Changelog-Fragmente die
/// Markdown-Dateien unter changelog.d. Die Wörter folgen der Sprache (TAtlasLocale); Zeilen sind durch LF getrennt.
/// </remarks>
unit Atlas.Common.CommitMessage.Text;

interface

uses
  Atlas.Common.CommitMessage.Symbols;

type
  /// <summary>Baut den Text der Commit-Nachricht.</summary>
  TCommitMessage = class
  public const
    /// <summary>Mehr Namen je Unit und Zustand werden nur gezählt.</summary>
    cMaxNames = 8;
  public
    /// <summary>Nachricht mit dem Titel ATitle (leer = erste Zeile leer) zu den geänderten Dateien AFiles.</summary>
    class function Build(const ATitle: string; const AFiles: TArray<TCommitFile>): string; static;
    /// <summary>Zählt die Datei AFileName für die Nachricht (Pascal, Formular, Include, Schema, Changelog-Fragment)?
    /// Andere Dateien braucht der Aufrufer nicht zu lesen.</summary>
    class function Concerns(const AFileName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Localization.Texts,
  Atlas.Text.DUnitX,
  Atlas.Text.Lines;

type
{$SCOPEDENUMS ON}
  TCommitMessageText = (Added, Changed, Removed, Form, Symbols, Members, Member, Settings, Tests, TestCount,
    TestOne, Changelog);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCommitMessageText] of TAtlasText = (
    (De: 'neu'; En: 'new'),
    (De: 'geändert'; En: 'changed'),
    (De: 'entfernt'; En: 'removed'),
    (De: 'Formular'; En: 'form'),
    (De: '%d Symbole'; En: '%d symbols'),
    (De: '%d Felder/Konstanten'; En: '%d fields/constants'),
    (De: '1 Feld/Konstante'; En: '1 field/constant'),
    (De: 'Einstellungen'; En: 'Settings'),
    (De: 'Tests'; En: 'Tests'),
    (De: '%s (%d Tests)'; En: '%s (%d tests)'),
    (De: '%s (1 Test)'; En: '%s (1 test)'),
    (De: 'Changelog'; En: 'Changelog'));
  cStateTexts: array[TCommitSymbolState] of TCommitMessageText = (TCommitMessageText.Added,
    TCommitMessageText.Changed, TCommitMessageText.Removed);
  /// <summary>Zustand einer Datei, zu der kein Symbol genannt wird: geändert, gelöscht.</summary>
  cWholeStates: array[Boolean] of TCommitSymbolState = (TCommitSymbolState.Changed, TCommitSymbolState.Removed);
  cKeyField = '"x-key"';
  cSchemaSuffix = '.schema.json';
  cChangelogFolder = '/changelog.d/';
  cPascalExtensions: array[0..5] of string = ('.pas', '.dpr', '.dpk', '.dfm', '.fmx', '.inc');

/// <summary>Namen und gezählte Mitglieder der Symbole von AUnit im Zustand AState; '' ohne.</summary>
function GroupText(const AUnit: TCommitUnit; AState: TCommitSymbolState): string;
var
  mSymbol: TCommitSymbol;
  mNames, mItems: TArray<string>;
  mMembers: Integer;
begin
  mNames := nil;
  mMembers := 0;
  for mSymbol in AUnit.Symbols do
  begin
    if mSymbol.State <> AState then
    begin
      Continue;
    end;
    if mSymbol.Member then
    begin
      Inc(mMembers);
    end
    else
    begin
      mNames := mNames + [mSymbol.Name];
    end;
  end;
  mItems := mNames;
  if Length(mNames) > TCommitMessage.cMaxNames then
  begin
    mItems := [cTexts[TCommitMessageText.Symbols].Fmt([Length(mNames)])];
  end;
  if mMembers = 1 then
  begin
    mItems := mItems + [cTexts[TCommitMessageText.Member].Text];
  end
  else if mMembers > 1 then
  begin
    mItems := mItems + [cTexts[TCommitMessageText.Members].Fmt([mMembers])];
  end;
  Result := string.Join(', ', mItems);
end;

/// <summary>Zeile einer Unit; '' ohne zählende Änderung.</summary>
function UnitLine(const AUnit: TCommitUnit): string;
var
  mState: TCommitSymbolState;
  mParts: TArray<string>;
  mGroup, mName: string;
begin
  mParts := nil;
  for mState := Low(TCommitSymbolState) to High(TCommitSymbolState) do
  begin
    mGroup := GroupText(AUnit, mState);
    if mGroup <> '' then
    begin
      mParts := mParts + [cTexts[cStateTexts[mState]].Text + ' ' + mGroup];
    end;
  end;
  if (mParts = nil) and AUnit.WholeUnit then
  begin
    mParts := [cTexts[cStateTexts[cWholeStates[AUnit.Removed]]].Text];
  end;
  if mParts = nil then
  begin
    Exit('');
  end;
  mName := AUnit.UnitName;
  if AUnit.Form then
  begin
    mName := mName + ' (' + cTexts[TCommitMessageText.Form].Text + ')';
  end;
  Result := '- ' + mName + ': ' + string.Join(', ', mParts);
end;

/// <summary>Zeilen der Units unter AFiles, nach Name der Unit.</summary>
function UnitLines(const AFiles: TArray<TCommitFile>): TArray<string>;
var
  mFile: TCommitFile;
  mUnit: TCommitUnit;
  mUnits: TArray<TCommitUnit>;
  mLine: string;
begin
  mUnits := nil;
  for mFile in AFiles do
  begin
    if TCommitSymbols.TryOf(mFile, mUnit) then
    begin
      mUnits := mUnits + [mUnit];
    end;
  end;
  TArray.Sort<TCommitUnit>(mUnits, TComparer<TCommitUnit>.Construct(
    function(const A, B: TCommitUnit): Integer
    begin
      Result := CompareText(A.UnitName, B.UnitName);
    end));
  Result := nil;
  for mUnit in mUnits do
  begin
    mLine := UnitLine(mUnit);
    if mLine <> '' then
    begin
      Result := Result + [mLine];
    end;
  end;
end;

/// <summary>Werte von "x-key" in einem Schema, in Reihenfolge.</summary>
function SettingKeys(const AText: string): TArray<string>;
var
  mAt, mStart, mEnd: Integer;
begin
  Result := nil;
  mAt := Pos(cKeyField, AText);
  while mAt > 0 do
  begin
    mStart := PosEx('"', AText, mAt + Length(cKeyField));
    mEnd := PosEx('"', AText, mStart + 1);
    if (mStart = 0) or (mEnd = 0) then
    begin
      Break;
    end;
    Result := Result + [Copy(AText, mStart + 1, mEnd - mStart - 1)];
    mAt := PosEx(cKeyField, AText, mEnd + 1);
  end;
end;

/// <summary>Neue Schlüssel der geänderten Schemas unter AFiles.</summary>
function NewSettings(const AFiles: TArray<TCommitFile>): TArray<string>;
var
  mFile: TCommitFile;
  mKey: string;
  mOld: TArray<string>;
begin
  Result := nil;
  for mFile in AFiles do
  begin
    if not EndsText(cSchemaSuffix, mFile.FileName) then
    begin
      Continue;
    end;
    mOld := SettingKeys(mFile.OldText);
    for mKey in SettingKeys(mFile.NewText) do
    begin
      if (IndexStr(mKey, mOld) < 0) and (IndexStr(mKey, Result) < 0) then
      begin
        Result := Result + [mKey];
      end;
    end;
  end;
end;

/// <summary>Fixture.Methode aller Tests von AText, klein geschrieben.</summary>
function TestKeys(const AText: string; out AUnitName: string): TArray<string>;
var
  mUnit: TDUnitXUnit;
  mFixture: TDUnitXFixture;
  mTest: TDUnitXTest;
begin
  mUnit := TDUnitXSource.Scan(TTextLines.SplitLines(AText));
  AUnitName := mUnit.UnitName;
  Result := nil;
  for mFixture in mUnit.Fixtures do
  begin
    for mTest in mFixture.Tests do
    begin
      Result := Result + [LowerCase(mFixture.Name + '.' + mTest.Method)];
    end;
  end;
end;

/// <summary>"Unit (n Tests)" für die neuen Tests von AFile; '' ohne.</summary>
function NewTestsOf(const AFile: TCommitFile): string;
var
  mOld: TArray<string>;
  mKey, mUnitName, mOldName: string;
  mCount: Integer;
begin
  mOld := TestKeys(AFile.OldText, mOldName);
  mCount := 0;
  for mKey in TestKeys(AFile.NewText, mUnitName) do
  begin
    if IndexStr(mKey, mOld) < 0 then
    begin
      Inc(mCount);
    end;
  end;
  if mUnitName = '' then
  begin
    mUnitName := ChangeFileExt(AFile.BaseName, '');
  end;
  case mCount of
    0:
      Result := '';
    1:
      Result := cTexts[TCommitMessageText.TestOne].Fmt([mUnitName]);
  else
    Result := cTexts[TCommitMessageText.TestCount].Fmt([mUnitName, mCount]);
  end;
end;

/// <summary>Testunits unter AFiles mit der Zahl ihrer neuen Tests.</summary>
function NewTests(const AFiles: TArray<TCommitFile>): TArray<string>;
var
  mFile: TCommitFile;
  mText: string;
begin
  Result := nil;
  for mFile in AFiles do
  begin
    if EndsText('.pas', mFile.FileName) then
    begin
      mText := NewTestsOf(mFile);
      if mText <> '' then
      begin
        Result := Result + [mText];
      end;
    end;
  end;
end;

/// <summary>Markdown-Datei unter changelog.d?</summary>
function IsChangelog(const AFileName: string): Boolean;
begin
  Result := ContainsText(StringReplace(AFileName, '\', '/', [rfReplaceAll]), cChangelogFolder) and
    EndsText('.md', AFileName);
end;

/// <summary>Dateinamen der Changelog-Fragmente unter AFiles.</summary>
function Changelogs(const AFiles: TArray<TCommitFile>): TArray<string>;
var
  mFile: TCommitFile;
begin
  Result := nil;
  for mFile in AFiles do
  begin
    if IsChangelog(mFile.FileName) and not mFile.IsRemoved then
    begin
      Result := Result + [mFile.BaseName];
    end;
  end;
end;

/// <summary>"- Überschrift: Einträge"; nil ohne Einträge.</summary>
function ListLine(AHeading: TCommitMessageText; const APrefix: string; const AItems: TArray<string>):
  TArray<string>;
begin
  Result := nil;
  if AItems <> nil then
  begin
    Result := ['- ' + cTexts[AHeading].Text + ': ' + APrefix + string.Join(', ', AItems)];
  end;
end;

{ TCommitMessage }

class function TCommitMessage.Build(const ATitle: string; const AFiles: TArray<TCommitFile>): string;
var
  mLines: TArray<string>;
  mNew: string;
begin
  mNew := cTexts[TCommitMessageText.Added].Text + ' ';
  mLines := UnitLines(AFiles) + ListLine(TCommitMessageText.Settings, mNew, NewSettings(AFiles)) +
    ListLine(TCommitMessageText.Tests, mNew, NewTests(AFiles)) +
    ListLine(TCommitMessageText.Changelog, '', Changelogs(AFiles));
  Result := ATitle;
  if mLines <> nil then
  begin
    Result := ATitle + #10#10 + string.Join(#10, mLines);
  end;
end;

class function TCommitMessage.Concerns(const AFileName: string): Boolean;
begin
  Result := (IndexText(ExtractFileExt(AFileName), cPascalExtensions) >= 0) or EndsText(cSchemaSuffix, AFileName) or
    IsChangelog(AFileName);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.CommitMessage.Text', cTexts);

end.
