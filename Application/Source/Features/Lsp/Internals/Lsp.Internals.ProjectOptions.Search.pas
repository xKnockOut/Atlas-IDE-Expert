/// <summary>Suche über alle Projektoptionen (#792) in Tabelle und Katalog.</summary>
/// <remarks>
/// Gesucht wird in der Tabelle der Optionen (Atlas.Common.Projects.Options, eine Zeile je Option, eine Zelle je
/// Konfiguration und Plattform) und im Katalog (OptionCatalog): Ein Treffer ist eine Option des Katalogs, auch wenn
/// das Projekt sie nicht setzt (dann ohne Werte; es gilt die Vorgabe des Compilers), oder eine Zeile der Tabelle, die
/// der Katalog nicht kennt (nur über Namen und Wert auffindbar).
///   - Compilerschalter: „$R“, „-$Q“, „{$R+}“ und die langen Namen („$RANGECHECKS“) finden genau die Option mit diesem
///     Schalter, „{$WARN SYMBOL_DEPRECATED OFF}“ die Warnung.
///   - Sonst zerfällt die Eingabe an Leerzeichen in Wörter; jedes muss treffen: im Anzeigenamen (deutsch und englisch),
///     im Namen der Eigenschaft („DCC_RangeChecking“), im Namen der Seite oder in einem Wert. Ein Treffer am Anfang
///     eines Namens oder eines Worts zählt mehr als einer mittendrin, Anzeigename mehr als Eigenschaft, Seite und Wert.
///   - Ohne Eingabe die Optionen des Katalogs, die das Projekt setzt, in der Reihenfolge des Katalogs.
/// Gleiche Punkte ordnet die Reihenfolge der Kandidaten (Katalog zuerst, dann die Zeilen der Tabelle); die Sortierung
/// ist deshalb stabil.</remarks>
unit Lsp.Internals.ProjectOptions.Search;

interface

uses
  System.SysUtils,
  Atlas.Common.Projects.Options,
  Lsp.Internals.ProjectOptions.Catalog;

type
  {$SCOPEDENUMS ON}
  /// <summary>Womit die Option gefunden wurde.</summary>
  TProjectOptionMatch = (Listed, Name, Switch, Value);
  {$SCOPEDENUMS OFF}

  TProjectOptionHit = record
    /// <summary>Name der Eigenschaft in der .dproj.</summary>
    Name: string;
    /// <summary>Der Katalog kennt die Option (Info ist gesetzt).</summary>
    Known: Boolean;
    Info: TProjectOptionInfo;
    /// <summary>Eine Zelle je Spalte der Tabelle; ohne Wert Present = False.</summary>
    Cells: TArray<TProjectOptionCell>;
    /// <summary>Die Werte weichen zwischen den Spalten ab.</summary>
    Differs: Boolean;
    Match: TProjectOptionMatch;
    Score: Integer;
    /// <summary>Mindestens eine Spalte setzt die Option.</summary>
    function IsSet: Boolean;
  end;

  TProjectOptionHits = TArray<TProjectOptionHit>;

  TProjectOptionSearch = class
  public const
    /// <summary>Punkte eines Wortes je nach Fundstelle; Anzeigename voran.</summary>
    cExact = 100;
    cPrefix = 80;
    cWordStart = 60;
    cContains = 40;
    cValue = 20;
  public
    /// <summary>Ist AQuery ein Compilerschalter ("$R", "-$Q", "{$R+}")? ASwitch: die Buchstaben ohne "$" in
    /// Großschreibung; bei Warnungen mit Kennung ("{$WARN SYMBOL_DEPRECATED OFF}" ergibt "WARN SYMBOL_DEPRECATED").
    /// </summary>
    class function SwitchOf(const AQuery: string; out ASwitch: string): Boolean; static;
    /// <summary>Die Treffer für AQuery, beste zuerst. ABds: Hauptversion der Delphi-Version (0 = unbekannt: alle
    /// Einträge des Katalogs). Optionen, die das Projekt setzt, erscheinen unabhängig von der Version.</summary>
    class function Find(const ATable: TProjectOptionsTable; const AQuery: string; ABds: Integer): TProjectOptionHits;
      static;
  end;

implementation

uses
  System.Character,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Localization.Texts;

type
  /// <summary>Eine Option, die in Frage kommt: aus dem Katalog, der Tabelle oder beidem.</summary>
  TCandidate = record
    Hit: TProjectOptionHit;
    Order: Integer;
  end;

  TCandidates = TArray<TCandidate>;

const
  /// <summary>Abzug für den Namen der Eigenschaft und für die Seite gegenüber dem Anzeigenamen.</summary>
  cNamePenalty = 10;
  cPagePenalty = 30;
  /// <summary>Schalter für Warnungen; die Kennung dahinter gehört dazu.</summary>
  cWarnSwitch = 'WARN';

/// <summary>Kleinschreibung nach Unicode, unabhängig von der Gebietsschemaeinstellung des Prozesses (Umlaute).
/// </summary>
function Fold(const AText: string): string;
var
  mIndex: Integer;
begin
  Result := AText;
  for mIndex := 1 to Length(Result) do
  begin
    Result[mIndex] := Result[mIndex].ToLower;
  end;
end;

function IsWordStart(const AText: string; APosition: Integer): Boolean;
begin
  Result := (APosition <= 1) or not AText[APosition - 1].IsLetterOrDigit or
    (AText[APosition - 1].IsLower and AText[APosition].IsUpper);
end;

/// <summary>Punkte, mit denen AToken (klein) in AField vorkommt; 0 = nicht.</summary>
function FieldScore(const AField, AToken: string): Integer;
var
  mLower: string;
  mPos: Integer;
begin
  Result := 0;
  mLower := Fold(AField);
  if (AToken = '') or (mLower = '') then
  begin
    Exit;
  end;
  if mLower = AToken then
  begin
    Exit(TProjectOptionSearch.cExact);
  end;
  mPos := Pos(AToken, mLower);
  while mPos > 0 do
  begin
    if mPos = 1 then
    begin
      Exit(TProjectOptionSearch.cPrefix);
    end;
    if IsWordStart(AField, mPos) then
    begin
      Result := TProjectOptionSearch.cWordStart;
    end
    else if Result = 0 then
    begin
      Result := TProjectOptionSearch.cContains;
    end;
    mPos := PosEx(AToken, mLower, mPos + 1);
  end;
end;

function Penalized(AScore, APenalty: Integer): Integer;
begin
  Result := 0;
  if AScore > 0 then
  begin
    Result := AScore - APenalty;
  end;
end;

function BestOf(const AScores: array of Integer): Integer;
var
  mScore: Integer;
begin
  Result := 0;
  for mScore in AScores do
  begin
    if mScore > Result then
    begin
      Result := mScore;
    end;
  end;
end;

function HasValue(const AHit: TProjectOptionHit; const AToken: string): Boolean;
var
  mCell: TProjectOptionCell;
begin
  Result := False;
  for mCell in AHit.Cells do
  begin
    if mCell.Present and (Pos(AToken, Fold(mCell.Value)) > 0) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Punkte eines Wortes für die Option; 0 = trifft nicht. AByValue = nur der Wert hat getroffen.</summary>
function TokenScore(const AHit: TProjectOptionHit; const AToken: string; out AByValue: Boolean): Integer;
var
  mNames: Integer;
begin
  mNames := Penalized(FieldScore(AHit.Name, AToken), cNamePenalty);
  if AHit.Known then
  begin
    mNames := BestOf([mNames, FieldScore(AHit.Info.Display.De, AToken), FieldScore(AHit.Info.Display.En, AToken),
      Penalized(FieldScore(TProjectOptionCatalog.PageLeaf(AHit.Info.Page, TTextLanguage.German), AToken),
        cPagePenalty),
      Penalized(FieldScore(TProjectOptionCatalog.PageLeaf(AHit.Info.Page, TTextLanguage.English), AToken),
        cPagePenalty)]);
  end;
  AByValue := (mNames = 0) and HasValue(AHit, AToken);
  Result := mNames;
  if AByValue then
  begin
    Result := TProjectOptionSearch.cValue;
  end;
end;

function Words(const AQuery: string): TArray<string>;
var
  mWord: string;
begin
  Result := nil;
  for mWord in Fold(Trim(AQuery)).Split([' ']) do
  begin
    if mWord <> '' then
    begin
      Result := Result + [mWord];
    end;
  end;
end;

/// <summary>Alle Wörter müssen treffen; die Punkte werden addiert.</summary>
function QueryScore(var AHit: TProjectOptionHit; const AWords: TArray<string>): Boolean;
var
  mWord: string;
  mScore: Integer;
  mByValue, mAllByValue: Boolean;
begin
  AHit.Score := 0;
  mAllByValue := True;
  for mWord in AWords do
  begin
    mScore := TokenScore(AHit, mWord, mByValue);
    if mScore = 0 then
    begin
      Exit(False);
    end;
    Inc(AHit.Score, mScore);
    mAllByValue := mAllByValue and mByValue;
  end;
  AHit.Match := TProjectOptionMatch.Name;
  if mAllByValue then
  begin
    AHit.Match := TProjectOptionMatch.Value;
  end;
  Result := True;
end;

function SwitchScore(var AHit: TProjectOptionHit; const ASwitch: string): Boolean;
begin
  Result := AHit.Known and (AHit.Info.Switch <> '') and
    (SameText(AHit.Info.Switch, ASwitch) or SameText(AHit.Info.LongSwitch, ASwitch));
  if Result then
  begin
    AHit.Match := TProjectOptionMatch.Switch;
    AHit.Score := TProjectOptionSearch.cExact;
  end;
end;

function CandidateOf(const ATable: TProjectOptionsTable; ARow: Integer; const AInfo: TProjectOptionInfo;
  AKnown: Boolean): TProjectOptionHit;
begin
  Result := Default(TProjectOptionHit);
  Result.Known := AKnown;
  Result.Info := AInfo;
  Result.Match := TProjectOptionMatch.Listed;
  if ARow >= 0 then
  begin
    Result.Name := ATable.Rows[ARow].Name;
    Result.Cells := Copy(ATable.Rows[ARow].Cells);
    Result.Differs := ATable.Rows[ARow].Differs;
  end
  else
  begin
    Result.Name := AInfo.Name;
    SetLength(Result.Cells, Length(ATable.Columns));
  end;
end;

procedure Append(var ACandidates: TCandidates; const AHit: TProjectOptionHit);
begin
  SetLength(ACandidates, Length(ACandidates) + 1);
  ACandidates[High(ACandidates)].Hit := AHit;
  ACandidates[High(ACandidates)].Order := High(ACandidates);
end;

function RowIndexes(const ATable: TProjectOptionsTable): TDictionary<string, Integer>;
var
  mIndex: Integer;
begin
  Result := TDictionary<string, Integer>.Create;
  for mIndex := 0 to High(ATable.Rows) do
  begin
    Result.AddOrSetValue(UpperCase(ATable.Rows[mIndex].Name), mIndex);
  end;
end;

/// <summary>Die Optionen des Katalogs (mit den Werten der Tabelle), dann die Zeilen, die der Katalog nicht kennt.
/// </summary>
function Candidates(const ATable: TProjectOptionsTable; ABds: Integer): TCandidates;
var
  mRows: TDictionary<string, Integer>;
  mInfo: TProjectOptionInfo;
  mRow: Integer;
  mUsed: TArray<Boolean>;
begin
  Result := nil;
  mRows := RowIndexes(ATable);
  try
    SetLength(mUsed, Length(ATable.Rows));
    for mInfo in TProjectOptionCatalog.Entries do
    begin
      if not mRows.TryGetValue(UpperCase(mInfo.Name), mRow) then
      begin
        mRow := -1;
      end
      else
      begin
        mUsed[mRow] := True;
      end;
      if (mRow >= 0) or mInfo.AppliesTo(ABds) then
      begin
        Append(Result, CandidateOf(ATable, mRow, mInfo, True));
      end;
    end;
    for mRow := 0 to High(ATable.Rows) do
    begin
      if not mUsed[mRow] then
      begin
        Append(Result, CandidateOf(ATable, mRow, Default(TProjectOptionInfo), False));
      end;
    end;
  finally
    mRows.Free;
  end;
end;

/// <summary>Gilt der Kandidat für die Eingabe? Setzt Punkte und Art des Treffers.</summary>
function Accepts(var AHit: TProjectOptionHit; const AWords: TArray<string>; AIsSwitch: Boolean;
  const ASwitch: string): Boolean;
begin
  if AIsSwitch then
  begin
    Result := SwitchScore(AHit, ASwitch);
  end
  else if Length(AWords) = 0 then
  begin
    Result := AHit.Known and AHit.IsSet;
  end
  else
  begin
    Result := QueryScore(AHit, AWords);
  end;
end;

function CompareCandidates(const A, B: TCandidate): Integer;
begin
  Result := B.Hit.Score - A.Hit.Score;
  if Result = 0 then
  begin
    Result := A.Order - B.Order;
  end;
end;

{ TProjectOptionHit }

function TProjectOptionHit.IsSet: Boolean;
var
  mCell: TProjectOptionCell;
begin
  Result := False;
  for mCell in Cells do
  begin
    if mCell.Present then
    begin
      Exit(True);
    end;
  end;
end;

{ TProjectOptionSearch }

/// <summary>Kennung einer Warnung am Anfang von AText in Großschreibung („ SYMBOL_DEPRECATED OFF}“); '' ohne.</summary>
function WarningId(const AText: string): string;
var
  mText: string;
  mEnd: Integer;
begin
  mText := TrimLeft(AText);
  mEnd := 1;
  while (mEnd <= Length(mText)) and (mText[mEnd].IsLetterOrDigit or (mText[mEnd] = '_')) do
  begin
    Inc(mEnd);
  end;
  Result := UpperCase(Copy(mText, 1, mEnd - 1));
end;

class function TProjectOptionSearch.SwitchOf(const AQuery: string; out ASwitch: string): Boolean;
var
  mText: string;
  mEnd: Integer;
begin
  ASwitch := '';
  mText := Trim(AQuery);
  if mText.StartsWith('{') then
  begin
    mText := Copy(mText, 2, MaxInt);
  end;
  if mText.StartsWith('-') then
  begin
    mText := Copy(mText, 2, MaxInt);
  end;
  Result := mText.StartsWith('$') and (Length(mText) > 1) and mText[2].IsLetter;
  if not Result then
  begin
    Exit;
  end;
  mEnd := 2;
  while (mEnd <= Length(mText)) and mText[mEnd].IsLetter do
  begin
    Inc(mEnd);
  end;
  ASwitch := UpperCase(Copy(mText, 2, mEnd - 2));
  if ASwitch = cWarnSwitch then
  begin
    ASwitch := TrimRight(ASwitch + ' ' + WarningId(Copy(mText, mEnd, MaxInt)));
  end;
end;

class function TProjectOptionSearch.Find(const ATable: TProjectOptionsTable; const AQuery: string;
  ABds: Integer): TProjectOptionHits;
var
  mWords: TArray<string>;
  mSwitch: string;
  mIsSwitch: Boolean;
  mAll, mKept: TCandidates;
  mIndex: Integer;
begin
  mWords := Words(AQuery);
  mIsSwitch := SwitchOf(AQuery, mSwitch);
  mAll := Candidates(ATable, ABds);
  mKept := nil;
  for mIndex := 0 to High(mAll) do
  begin
    if Accepts(mAll[mIndex].Hit, mWords, mIsSwitch, mSwitch) then
    begin
      mKept := mKept + [mAll[mIndex]];
    end;
  end;
  TArray.Sort<TCandidate>(mKept, TComparer<TCandidate>.Construct(CompareCandidates));
  Result := nil;
  SetLength(Result, Length(mKept));
  for mIndex := 0 to High(mKept) do
  begin
    Result[mIndex] := mKept[mIndex].Hit;
  end;
end;

end.
