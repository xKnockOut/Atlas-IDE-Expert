/// <summary>Ansicht „Nach Ursache“ des Fensters „Atlas-Tests“: je Ursache eine Kopfzeile mit ihren Tests
/// darunter.</summary>
/// <remarks>
/// Ansicht „Nach Ursache“ des Fensters „Atlas-Tests“ (#2402), ohne VCL und Open Tools API, auch unter FPC prüfbar:
/// Je Ursache (TAtlasTestCauses.Group) eine Kopfzeile „38 Tests · EAccessViolation in TSymbolIndex.Lookup (Atlas.
/// Common.Index.pas:413)“, darunter die Tests dieser Ursache als „Fixture.Methode“. Die Zeilen verweisen auf die
/// Knoten des Modells nach Unit (TAtlasTestExplorer.Build) wie sonst auch; nur die Kopfzeilen haben eigene
/// Knotenkennungen (TAtlasTestCauseNode). Filter und Suche gelten für die Tests, eine Ursache ohne sichtbaren Test
/// hat keine Kopfzeile.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.CauseView;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Internals.Causes,
  Atlas.IDE.Tests.Testing.Contract.Explorer,
  Atlas.IDE.Tests.Testing.Internals.Explorer;

type
  /// <summary>Texte der Kopfzeile: One/Many (%d Tests), Header (%s Anzahl, %s Titel, %s Stelle) und Place (%s Datei,
  /// %d Zeile; ohne Datei entfällt die Stelle).</summary>
  TAtlasTestCauseTexts = record
    One: string;
    Many: string;
    Header: string;
    Place: string;
  end;

  TAtlasTestCauseView = class
  public
    /// <summary>Test-Knoten (Indizes in ANodes, in der Reihenfolge des Modells) der Ursache ACause.</summary>
    class function Members(const ANodes: TArray<TAtlasTestNode>; const ACause: TAtlasTestCause): TArray<Integer>;
      static;
    /// <summary>Zeilen der Ansicht: Kopfzeile je Ursache mit mindestens einem Test, der in AVisible (je Knoten von
    /// ANodes) sichtbar ist, und diese Tests darunter.</summary>
    class function Rows(const ANodes: TArray<TAtlasTestNode>; const AVisible: TArray<Boolean>;
      const AUnits: TArray<TAtlasTestUnitInput>; const ACauses: TArray<TAtlasTestCause>;
      const ARowTexts: TAtlasTestRowTexts; const ATexts: TAtlasTestCauseTexts): TArray<TAtlasTestRow>; static;
  end;

implementation

class function TAtlasTestCauseView.Members(const ANodes: TArray<TAtlasTestNode>;
  const ACause: TAtlasTestCause): TArray<Integer>;
var
  mIndex: Integer;
  mName: string;
begin
  Result := nil;
  for mIndex := 0 to High(ANodes) do
  begin
    if ANodes[mIndex].Kind <> TAtlasTestNodeKind.Test then
    begin
      Continue;
    end;
    for mName in ACause.Tests do
    begin
      if SameText(mName, ANodes[mIndex].FullName) then
      begin
        Result := Result + [mIndex];
        Break;
      end;
    end;
  end;
end;

/// <summary>Dateiname von AFileName ohne Ordner, mit \ oder / getrennt.</summary>
function NameOf(const AFileName: string): string;
begin
  Result := Copy(AFileName, LastDelimiter('\/', AFileName) + 1, MaxInt);
end;

/// <summary>Text der Kopfzeile von ACause mit ACount Tests.</summary>
function HeaderText(const ACause: TAtlasTestCause; ACount: Integer; const ATexts: TAtlasTestCauseTexts): string;
var
  mCount, mPlace: string;
begin
  mCount := Format(ATexts.Many, [ACount]);
  if ACount = 1 then
  begin
    mCount := Format(ATexts.One, [ACount]);
  end;
  mPlace := '';
  if ACause.FileName <> '' then
  begin
    mPlace := Format(ATexts.Place, [NameOf(ACause.FileName), ACause.Line + 1]);
  end;
  Result := Format(ATexts.Header, [mCount, ACause.Title, mPlace]);
end;

/// <summary>Knoten ANode mit „Fixture.Methode“ als Name: Die Ansicht zeigt keine Fixtures als Eltern.</summary>
function WithFixtureName(const ANode: TAtlasTestNode; const AUnits: TArray<TAtlasTestUnitInput>): TAtlasTestNode;
begin
  Result := ANode;
  if (ANode.UnitIndex >= 0) and (ANode.UnitIndex <= High(AUnits)) and (ANode.FixtureIndex >= 0) and
    (ANode.FixtureIndex <= High(AUnits[ANode.UnitIndex].Found.Fixtures)) then
  begin
    Result.Caption := AUnits[ANode.UnitIndex].Found.Fixtures[ANode.FixtureIndex].Name + '.' + ANode.Caption;
  end;
end;

class function TAtlasTestCauseView.Rows(const ANodes: TArray<TAtlasTestNode>; const AVisible: TArray<Boolean>;
  const AUnits: TArray<TAtlasTestUnitInput>; const ACauses: TArray<TAtlasTestCause>;
  const ARowTexts: TAtlasTestRowTexts; const ATexts: TAtlasTestCauseTexts): TArray<TAtlasTestRow>;
var
  mCause, mMember, mHeader: Integer;
  mShown: TArray<Integer>;
  mRow: TAtlasTestRow;
begin
  Result := nil;
  for mCause := 0 to High(ACauses) do
  begin
    mShown := nil;
    for mMember in Members(ANodes, ACauses[mCause]) do
    begin
      if (mMember <= High(AVisible)) and AVisible[mMember] then
      begin
        mShown := mShown + [mMember];
      end;
    end;
    if mShown = nil then
    begin
      Continue;
    end;
    mRow := Default(TAtlasTestRow);
    mRow.Node := TAtlasTestCauseNode.ForCause(mCause);
    mRow.Parent := -1;
    mRow.Group := True;
    mRow.State := TAtlasTestNodeState.Failed;
    mRow.Text := HeaderText(ACauses[mCause], Length(mShown), ATexts);
    Result := Result + [mRow];
    mHeader := High(Result);
    for mMember in mShown do
    begin
      mRow := Default(TAtlasTestRow);
      mRow.Node := mMember;
      mRow.Parent := mHeader;
      mRow.Text := TAtlasTestExplorer.RowText(WithFixtureName(ANodes[mMember], AUnits), ARowTexts);
      mRow.State := TAtlasTestExplorer.StateOf(ANodes[mMember]);
      Result := Result + [mRow];
    end;
  end;
end;

end.
