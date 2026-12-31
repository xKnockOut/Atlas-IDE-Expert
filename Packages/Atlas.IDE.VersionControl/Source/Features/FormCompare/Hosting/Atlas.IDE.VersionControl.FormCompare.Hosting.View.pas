/// <summary>Darstellung des Formularvergleichs ohne VCL: Positionen zusammenfassen, suchen, Zellen, Statuszeile und
/// Einzelheiten.</summary>
/// <remarks>
/// Fenster „Atlas-Formularvergleich“ (#2583) ohne VCL: die Zeilen der Liste und ihre Texte. Den Austausch mit dem
/// Server und die Umwandlung binärer Formulare übernimmt IAtlasFormComparison.
/// - Reine Positions- und Größenänderungen einer Komponente stehen ab zweien in einer Zeile „4 Positionen“, die sich
///   aufklappen lässt; eine einzelne bleibt eine gewöhnliche Zeile.
/// - Die Suche prüft Komponente, Klasse, Eigenschaft und Werte vor dem Zusammenfassen.
/// - Zellen bleiben einzeilig und kurz; die ganzen Werte (etwa SQL.Strings, je Zeile eine) zeigen die Einzelheiten.
/// </remarks>
unit Atlas.IDE.VersionControl.FormCompare.Hosting.View;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.FormCompare.Contract;

type
  /// <summary>Zeilen und Texte des Formularvergleichs.</summary>
  TAtlasFormCompareView = class
  public const
    /// <summary>Längste Zelle der Liste in Zeichen; längere enden mit „…“.</summary>
    cMaxCell = 200;
  public
    /// <summary>Zeilen der Liste: AExpanded nennt die Komponenten mit aufgeklappten Positionen, ASearch grenzt ein
    /// ('' = alle).</summary>
    class function Rows(const AChanges: TAtlasFormChanges; const AExpanded: TArray<string>;
      const ASearch: string): TAtlasFormCompareRows; static;
    /// <summary>AExpanded mit AComponent, wenn sie fehlte, sonst ohne sie.</summary>
    class function Toggled(const AExpanded: TArray<string>; const AComponent: string): TArray<string>; static;
    /// <summary>Komponente, Änderung, vorher und nachher der Zeile ARow, je einzeilig.</summary>
    class function Cells(const ARow: TAtlasFormCompareRow): TArray<string>; static;
    /// <summary>Statuszeile: Zahl der Änderungen (Positionen je Komponente zählen einmal) und der zusammengefassten
    /// Positionszeilen.</summary>
    class function Summary(const AChanges: TAtlasFormChanges): string; static;
    /// <summary>Ganze Werte der Zeile ARow, bei zusammengefassten Positionen jede davon.</summary>
    class function Details(const ARow: TAtlasFormCompareRow): string; static;
    /// <summary>Betrifft eine Änderung ein geerbtes Objekt (inherited)?</summary>
    class function HasInherited(const AChanges: TAtlasFormChanges): Boolean; static;
    /// <summary>Basis AKind mit AName; False, wenn Branch oder Revision keinen Namen haben.</summary>
    class function BaseOf(AKind: TAtlasVcsBaseKind; const AName: string; out ABase: TAtlasVcsBase): Boolean; static;
    /// <summary>Überschrift: Datei und beide Seiten des Vergleichs.</summary>
    class function Heading(const AFormFile: string; const ABase: TAtlasVcsBase): string; static;
    /// <summary>Grund in Worten, warum es die Fassung AVersion im Stand ABase nicht gibt; '' bei Ok.</summary>
    class function Failure(const AVersion: TAtlasFormVersion; const ABase: TAtlasVcsBase): string; static;
    /// <summary>Fassung AContent als Text für den Textvergleich über AComparison. Bei beschädigten Daten steht statt
    /// des Texts der Grund da.</summary>
    class function VersionText(const AComparison: IAtlasFormComparison; const AContent: TBytes): string; static;
    /// <summary>Schlüssel der Zeile ARow, gleich bei gleicher Art, Komponente und Eigenschaft: So bleibt die Auswahl
    /// über einen neuen Vergleich erhalten.</summary>
    class function Key(const ARow: TAtlasFormCompareRow): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  Atlas.Text.McpStatistics,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.FormCompare.Hosting.Texts;

type
  /// <summary>Positionen je Komponente (Name in Großbuchstaben); besitzt die Listen.</summary>
  TPositionGroups = TObjectDictionary<string, TList<TAtlasFormChange>>;

const
  /// <summary>Ab so vielen Positionen einer Komponente fasst die Liste sie zusammen.</summary>
  cMinGroup = 2;
  cIndent = '    ';
  /// <summary>So viele Zellenlängen eines Werts liest OneLine; Leerraum fällt dabei weg.</summary>
  cReadCells = 4;
  /// <summary>Hinter der Zahl der Positionen: zugeklappt, aufgeklappt.</summary>
  cMarks: array[Boolean] of string = (' ▸', ' ▾');
  cEllipsis = '…';
  cArrow = ' → ';
  cDot = ' · ';
  cNone = '–';
  cTypeSeparator = ': ';
  cWhitespace: array[0..3] of Char = (' ', #9, #13, #10);

function UiText(AId: TAtlasFormCompareTextId): string;
begin
  Result := TAtlasFormCompareTexts.Text(AId);
end;

/// <summary>Größe ABytes mit dem Dezimalzeichen der Oberflächensprache.</summary>
function SizeOf(ABytes: Int64): string;
const
  cDecimal: array[TAtlasLanguage] of Char = (',', '.');
begin
  Result := TMcpStatisticsFormat.SizeText(ABytes, cDecimal[TAtlasStrings.Language]);
end;

/// <summary>AText in einer Zeile ohne doppelten Leerraum, höchstens cMaxCell Zeichen.</summary>
function OneLine(const AText: string): string;
begin
  // Vor dem Zerlegen kürzen: Werte wie SQL.Strings können sehr lang sein, die Zelle braucht nur den Anfang.
  Result := string.Join(' ', Copy(AText, 1, cReadCells * TAtlasFormCompareView.cMaxCell).Split(cWhitespace,
    TStringSplitOptions.ExcludeEmpty));
  if Result.Length > TAtlasFormCompareView.cMaxCell then
  begin
    Result := Copy(Result, 1, TAtlasFormCompareView.cMaxCell - 1) + cEllipsis;
  end;
end;

/// <summary>Name mit Klasse: btnOk: TButton.</summary>
function TypedName(const AChange: TAtlasFormChange): string;
begin
  Result := AChange.Component;
  if AChange.TypeName <> '' then
  begin
    Result := Result + cTypeSeparator + AChange.TypeName;
  end;
end;

/// <summary>Was sich geändert hat: Art der Komponentenänderung oder Name der Eigenschaft.</summary>
function ChangeName(const AChange: TAtlasFormChange): string;
begin
  Result := AChange.PropertyName;
  case AChange.Kind of
    TAtlasFormChangeKind.Added:
      Result := UiText(TAtlasFormCompareTextId.KindAdded);
    TAtlasFormChangeKind.Removed:
      Result := UiText(TAtlasFormCompareTextId.KindRemoved);
    TAtlasFormChangeKind.Renamed:
      Result := UiText(TAtlasFormCompareTextId.KindRenamed);
    TAtlasFormChangeKind.Moved:
      Result := UiText(TAtlasFormCompareTextId.KindMoved);
    TAtlasFormChangeKind.TypeChanged:
      Result := UiText(TAtlasFormCompareTextId.KindTypeChanged);
    TAtlasFormChangeKind.PropertyAdded, TAtlasFormChangeKind.PropertyRemoved, TAtlasFormChangeKind.PropertyChanged:
      ; // Eigenschaften nennen ihren Namen
  end;
end;

/// <summary>Werte vorher und nachher, ungekürzt; bei Binärdaten nur ihre Größe.</summary>
procedure ValuesOf(const AChange: TAtlasFormChange; out AOld, ANew: string);
begin
  AOld := AChange.OldValue;
  ANew := AChange.NewValue;
  if not AChange.IsData then
  begin
    Exit;
  end;
  AOld := '';
  ANew := '';
  if AChange.Kind = TAtlasFormChangeKind.PropertyAdded then
  begin
    ANew := TAtlasFormCompareTexts.Fmt(TAtlasFormCompareTextId.DataOnly, [SizeOf(AChange.NewSize)]);
  end
  else if AChange.Kind = TAtlasFormChangeKind.PropertyRemoved then
  begin
    AOld := TAtlasFormCompareTexts.Fmt(TAtlasFormCompareTextId.DataOnly, [SizeOf(AChange.OldSize)]);
  end
  else
  begin
    AOld := TAtlasFormCompareTexts.Fmt(TAtlasFormCompareTextId.DataChanged,
      [SizeOf(AChange.OldSize), SizeOf(AChange.NewSize)]);
  end;
end;

/// <summary>Kommt ASearch in Komponente, Klasse, Eigenschaft oder Werten vor (ohne Groß- und Kleinschreibung)?
/// </summary>
function Matches(const AChange: TAtlasFormChange; const ASearch: string): Boolean;
var
  mText: string;
begin
  mText := string.Join(#10, [AChange.Component, AChange.TypeName, ChangeName(AChange), AChange.OldValue,
    AChange.NewValue]);
  Result := mText.ToLower.Contains(ASearch.ToLower);
end;

/// <summary>Die Änderungen, in denen ASearch vorkommt; ohne Suche alle.</summary>
function MatchesOf(const AChanges: TAtlasFormChanges; const ASearch: string): TAtlasFormChanges;
var
  mChange: TAtlasFormChange;
  mFound: TList<TAtlasFormChange>;
begin
  if ASearch = '' then
  begin
    Exit(AChanges);
  end;
  mFound := TList<TAtlasFormChange>.Create;
  try
    for mChange in AChanges do
    begin
      if Matches(mChange, ASearch) then
      begin
        mFound.Add(mChange);
      end;
    end;
    Result := mFound.ToArray;
  finally
    mFound.Free;
  end;
end;

/// <summary>Enthält AItems den Namen AName (ohne Groß- und Kleinschreibung)?</summary>
function ContainsName(const AItems: TArray<string>; const AName: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AItems do
  begin
    Result := Result or SameText(mItem, AName);
  end;
end;

/// <summary>Die Positionen in AChanges je Komponente, in ihrer Reihenfolge. Der Aufrufer gibt sie frei.</summary>
function PositionGroups(const AChanges: TAtlasFormChanges): TPositionGroups;
var
  mChange: TAtlasFormChange;
  mGroup: TList<TAtlasFormChange>;
  mName: string;
begin
  Result := TPositionGroups.Create([doOwnsValues]);
  for mChange in AChanges do
  begin
    if mChange.IsPosition then
    begin
      mName := UpperCase(mChange.Component);
      if not Result.TryGetValue(mName, mGroup) then
      begin
        mGroup := TList<TAtlasFormChange>.Create;
        Result.Add(mName, mGroup);
      end;
      mGroup.Add(mChange);
    end;
  end;
end;

/// <summary>AValue oder ein Strich, wenn es den Wert nicht gab.</summary>
function OrNone(const AValue: string): string;
begin
  Result := AValue;
  if Result = '' then
  begin
    Result := cNone;
  end;
end;

/// <summary>Zeile der Art AKind zu AChange.</summary>
function RowOf(AKind: TAtlasFormRowKind; const AChange: TAtlasFormChange): TAtlasFormCompareRow;
begin
  Result := Default(TAtlasFormCompareRow);
  Result.Kind := AKind;
  Result.Change := AChange;
end;

/// <summary>Zeilen für die Positionen APositions einer Komponente: zusammengefasst oder die eine.</summary>
function PositionRows(const APositions: TAtlasFormChanges; AExpanded: Boolean): TAtlasFormCompareRows;
var
  mIndex: Integer;
begin
  if Length(APositions) < cMinGroup then
  begin
    Result := [RowOf(TAtlasFormRowKind.Change, APositions[0])];
    Exit;
  end;
  Result := [RowOf(TAtlasFormRowKind.Group, APositions[0])];
  Result[0].Count := Length(APositions);
  Result[0].Positions := APositions;
  Result[0].Expanded := AExpanded;
  if not AExpanded then
  begin
    Exit;
  end;
  SetLength(Result, Length(APositions) + 1);
  for mIndex := 0 to High(APositions) do
  begin
    Result[mIndex + 1] := RowOf(TAtlasFormRowKind.Position, APositions[mIndex]);
  end;
end;

/// <summary>Basis in Worten: HEAD/BASE, Branch oder Revision mit Namen.</summary>
function BaseText(const ABase: TAtlasVcsBase): string;
begin
  Result := UiText(TAtlasFormCompareTextId.HeadingWorkingCopy);
  if ABase.Kind = TAtlasVcsBaseKind.Branch then
  begin
    Result := TAtlasFormCompareTexts.Fmt(TAtlasFormCompareTextId.HeadingBranch, [ABase.Name]);
  end
  else if ABase.Kind = TAtlasVcsBaseKind.Revision then
  begin
    Result := TAtlasFormCompareTexts.Fmt(TAtlasFormCompareTextId.HeadingRevision, [ABase.Name]);
  end;
end;

{ TAtlasFormCompareView }

class function TAtlasFormCompareView.Rows(const AChanges: TAtlasFormChanges; const AExpanded: TArray<string>;
  const ASearch: string): TAtlasFormCompareRows;
var
  mChange: TAtlasFormChange;
  mFound: TAtlasFormChanges;
  mGroups: TPositionGroups;
  mGroup: TList<TAtlasFormChange>;
  mRows: TList<TAtlasFormCompareRow>;
begin
  mFound := MatchesOf(AChanges, ASearch.Trim);
  mGroups := nil;
  mRows := TList<TAtlasFormCompareRow>.Create;
  try
    mGroups := PositionGroups(mFound);
    for mChange in mFound do
    begin
      if not mChange.IsPosition then
      begin
        mRows.Add(RowOf(TAtlasFormRowKind.Change, mChange));
      end
      else if mGroups.TryGetValue(UpperCase(mChange.Component), mGroup) then
      begin
        mRows.AddRange(PositionRows(mGroup.ToArray, ContainsName(AExpanded, mChange.Component)));
        // Die übrigen Positionen der Komponente stehen schon in dieser Zeile.
        mGroups.Remove(UpperCase(mChange.Component));
      end;
    end;
    Result := mRows.ToArray;
  finally
    mGroups.Free;
    mRows.Free;
  end;
end;

class function TAtlasFormCompareView.Toggled(const AExpanded: TArray<string>;
  const AComponent: string): TArray<string>;
var
  mItem: string;
begin
  Result := nil;
  for mItem in AExpanded do
  begin
    if not SameText(mItem, AComponent) then
    begin
      Result := Result + [mItem];
    end;
  end;
  if Length(Result) = Length(AExpanded) then
  begin
    Result := Result + [AComponent];
  end;
end;

class function TAtlasFormCompareView.Cells(const ARow: TAtlasFormCompareRow): TArray<string>;
var
  mOld: string;
  mNew: string;
  mName: string;
begin
  if ARow.Kind = TAtlasFormRowKind.Group then
  begin
    Result := TArray<string>.Create(ARow.Change.Component,
      TAtlasFormCompareTexts.Fmt(TAtlasFormCompareTextId.Positions, [ARow.Count]) + cMarks[ARow.Expanded], cEllipsis,
      cEllipsis);
    Exit;
  end;
  ValuesOf(ARow.Change, mOld, mNew);
  mName := ARow.Change.Component;
  if ARow.Change.Kind in [TAtlasFormChangeKind.Added, TAtlasFormChangeKind.Removed] then
  begin
    mName := TypedName(ARow.Change);
  end
  else if ARow.Kind = TAtlasFormRowKind.Position then
  begin
    mName := cIndent + mName;
  end;
  Result := TArray<string>.Create(mName, ChangeName(ARow.Change), OneLine(mOld), OneLine(mNew));
end;

class function TAtlasFormCompareView.Summary(const AChanges: TAtlasFormChanges): string;
var
  mRow: TAtlasFormCompareRow;
  mRows: TAtlasFormCompareRows;
  mJoined: Integer;
begin
  mRows := Rows(AChanges, nil, '');
  if mRows = nil then
  begin
    Exit(UiText(TAtlasFormCompareTextId.NoChanges));
  end;
  Result := UiText(TAtlasFormCompareTextId.OneChange);
  if Length(mRows) > 1 then
  begin
    Result := TAtlasFormCompareTexts.Fmt(TAtlasFormCompareTextId.ManyChanges, [Length(mRows)]);
  end;
  mJoined := 0;
  for mRow in mRows do
  begin
    Inc(mJoined, mRow.Count);
  end;
  if mJoined > 0 then
  begin
    Result := Result + cDot + TAtlasFormCompareTexts.Fmt(TAtlasFormCompareTextId.PositionsJoined, [mJoined]);
  end;
end;

class function TAtlasFormCompareView.Details(const ARow: TAtlasFormCompareRow): string;
var
  mLines: TArray<string>;
  mPosition: TAtlasFormChange;
  mOld: string;
  mNew: string;
begin
  if ARow.Kind = TAtlasFormRowKind.Group then
  begin
    mLines := TArray<string>.Create(TypedName(ARow.Change) + cDot +
      TAtlasFormCompareTexts.Fmt(TAtlasFormCompareTextId.Positions, [ARow.Count]));
    for mPosition in ARow.Positions do
    begin
      mLines := mLines + [mPosition.PropertyName + cTypeSeparator + OrNone(mPosition.OldValue) + cArrow +
        OrNone(mPosition.NewValue)];
    end;
    Exit(string.Join(sLineBreak, mLines));
  end;
  mLines := TArray<string>.Create(TypedName(ARow.Change) + cDot + ChangeName(ARow.Change));
  ValuesOf(ARow.Change, mOld, mNew);
  if mOld <> '' then
  begin
    mLines := mLines + [UiText(TAtlasFormCompareTextId.Before), mOld];
  end;
  if mNew <> '' then
  begin
    mLines := mLines + [UiText(TAtlasFormCompareTextId.After), mNew];
  end;
  Result := string.Join(sLineBreak, mLines);
end;

class function TAtlasFormCompareView.HasInherited(const AChanges: TAtlasFormChanges): Boolean;
var
  mChange: TAtlasFormChange;
begin
  Result := False;
  for mChange in AChanges do
  begin
    Result := Result or mChange.IsInherited;
  end;
end;

class function TAtlasFormCompareView.BaseOf(AKind: TAtlasVcsBaseKind; const AName: string;
  out ABase: TAtlasVcsBase): Boolean;
begin
  ABase := TAtlasVcsBase.Make(AKind, AName.Trim);
  Result := (ABase.Name <> '') or not (AKind in [TAtlasVcsBaseKind.Branch, TAtlasVcsBaseKind.Revision]);
end;

class function TAtlasFormCompareView.Heading(const AFormFile: string; const ABase: TAtlasVcsBase): string;
begin
  Result := TAtlasFormCompareTexts.Fmt(TAtlasFormCompareTextId.Heading, [TPath.GetFileName(AFormFile),
    BaseText(ABase)]);
end;

class function TAtlasFormCompareView.Failure(const AVersion: TAtlasFormVersion; const ABase: TAtlasVcsBase): string;
const
  cGaps: array[TAtlasFormVersionGap] of TAtlasFormCompareTextId = (TAtlasFormCompareTextId.VersionUnread,
    TAtlasFormCompareTextId.BaseUnknown, TAtlasFormCompareTextId.NoVersion);
begin
  Result := '';
  case AVersion.Outcome of
    TAtlasVcsOutcome.NoWorkingCopy, TAtlasVcsOutcome.Disabled, TAtlasVcsOutcome.ToolMissing:
      Result := UiText(TAtlasFormCompareTextId.NoVcs);
    TAtlasVcsOutcome.TimedOut:
      Result := UiText(TAtlasFormCompareTextId.TimedOut);
    TAtlasVcsOutcome.LoginNeeded:
      Result := UiText(TAtlasFormCompareTextId.LoginNeeded);
    TAtlasVcsOutcome.Failed, TAtlasVcsOutcome.Cancelled, TAtlasVcsOutcome.MainThread:
      Result := TAtlasFormCompareTexts.Fmt(cGaps[AVersion.Gap], [BaseText(ABase)]);
    TAtlasVcsOutcome.Ok:
      ; // kein Grund
  end;
end;

class function TAtlasFormCompareView.VersionText(const AComparison: IAtlasFormComparison;
  const AContent: TBytes): string;
var
  mReason: string;
begin
  // Der Textvergleich ist der Ausweg für unlesbare Fassungen: Die andere Seite bleibt zu sehen.
  if not AComparison.TryText(AContent, Result, mReason) then
  begin
    Result := TAtlasFormCompareTexts.Fmt(TAtlasFormCompareTextId.VersionBroken, [SizeOf(Length(AContent)), mReason]);
  end;
end;

class function TAtlasFormCompareView.Key(const ARow: TAtlasFormCompareRow): string;
begin
  Result := string.Join('|', [IntToStr(Ord(ARow.Kind)), IntToStr(Ord(ARow.Change.Kind)),
    ARow.Change.Component, ARow.Change.PropertyName]).ToLower;
end;

end.
