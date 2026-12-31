/// <summary>Atlas-Layout der Willkommensseite: Bereiche je Spalte, ihre Reihenfolge und Breite.</summary>
/// <remarks>
/// Atlas-Layout der Willkommensseite (#753, frei anordnen #767), ohne VCL und
/// Open Tools API: welche Bereiche in welcher Spalte, in welcher Reihenfolge
/// und wie breit stehen.
/// TAtlasWelcomeLayout.Atlas ist die Standardanordnung (links
/// Weiterarbeiten, Projekte, Projektverlauf, Testergebnisse; rechts
/// Zustandskachel, Nicht gesichert, Neu in Atlas, Atlas entdecken, Projekt
/// einrichten, Meine Issues, Sprint, Versionen, Hilfe). Arrange verteilt die
/// eingeschalteten Bereiche auf eine gewünschte Spaltenzahl: Bereiche, die das
/// Layout nicht kennt, kommen ans Ende ihrer Vorgabespalte; bei weniger Spalten
/// rücken die rechten Spalten unter die linken (schmales Fenster „Atlas-Start“).
/// Für eigene Layouts (#767) gibt es je Platz Breite (eine oder zwei Spalten)
/// und Sichtbarkeit sowie Bearbeitungen als reine Funktionen: Verschieben an
/// eine Stelle (Ziehen), um einen Schritt (Strg+Pfeiltasten), Breite,
/// Spaltenzahl und neue Bereiche ans Ende der Spalte mit dem meisten Platz.
/// TAtlasWelcomeFlow (Atlas.IDE.Welcome.Page.Hosting.Flow) rechnet daraus die Lage der Bereiche auf der Fläche
/// (zweispaltige Bereiche über zwei Spalten) und das Ziel beim Ziehen.</remarks>
unit Atlas.IDE.Welcome.Page.Layout;

interface

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract;

type
  TAtlasWelcomeMove = Atlas.IDE.Welcome.Page.Contract.TAtlasWelcomeMove;
  TAtlasWelcomeSlot = Atlas.IDE.Welcome.Page.Contract.TAtlasWelcomeSlot;
  TAtlasWelcomeCell = Atlas.IDE.Welcome.Page.Contract.TAtlasWelcomeCell;
  TAtlasWelcomeCells = Atlas.IDE.Welcome.Page.Contract.TAtlasWelcomeCells;
  TAtlasWelcomeWeight = Atlas.IDE.Welcome.Page.Contract.TAtlasWelcomeWeight;
  TAtlasWelcomeLayout = Atlas.IDE.Welcome.Page.Contract.TAtlasWelcomeLayout;

  /// <summary>Logik zu TAtlasWelcomeLayout (der Record steht im Vertrag).</summary>
  TAtlasWelcomeLayoutHelper = record helper for TAtlasWelcomeLayout
    /// <summary>Standardanordnung (#753, mit den Bereichen #762–#766).</summary>
    class function Atlas: TAtlasWelcomeLayout; static;
    /// <summary>Platz von AId; False, wenn das Layout den Bereich nicht kennt.</summary>
    function SlotOf(const AId: string; out ASlot: TAtlasWelcomeSlot): Boolean;
    /// <summary>Stelle des Platzes für AId (Groß/klein egal); -1 ohne.</summary>
    function IndexOf(const AId: string): Integer;
    /// <summary>Dasselbe Layout mit AId ganz oben in der ersten Spalte (Karte „Neu in Atlas“ nach einem
    /// Update, #756); die übrigen Plätze behalten Spalte und Reihenfolge.</summary>
    function MovedToTop(const AId: string): TAtlasWelcomeLayout;
    /// <summary>Kennungen je Spalte (AColumns Spalten, mindestens eine) für die sichtbaren ASections.</summary>
    function Arrange(const ASections: TArray<TAtlasWelcomeSection>; AColumns: Integer): TArray<TArray<string>>;
    /// <summary>Wie Arrange, mit der Breite je Bereich (höchstens bis zur letzten Spalte).</summary>
    function Cells(const ASections: TArray<TAtlasWelcomeSection>; AColumns: Integer): TAtlasWelcomeCells;
    /// <summary>AId in Spalte AColumn vor ABeforeId; ABeforeId = '' (oder unbekannt) ans Ende der Spalte.
    /// Ein unbekannter Bereich bekommt einen neuen Platz (sichtbar, eine Spalte breit).</summary>
    function MovedTo(const AId: string; AColumn: Integer; const ABeforeId: string): TAtlasWelcomeLayout;
    /// <summary>Strg+Pfeiltaste: AId in der Anordnung von ASections (sichtbare Bereiche) um einen Schritt
    /// verschieben. False am Rand oder für einen Bereich, der nicht zu sehen ist.</summary>
    function MovedBy(const AId: string; ADirection: TAtlasWelcomeMove; const ASections: TArray<TAtlasWelcomeSection>;
      out ALayout: TAtlasWelcomeLayout): Boolean;
    /// <summary>Breite von AId (1 oder 2, begrenzt); ein unbekannter Bereich bekommt einen Platz.</summary>
    function WithWidth(const AId: string; AWidth: Integer): TAtlasWelcomeLayout;
    /// <summary>Breite von AId; 1 für unbekannte Bereiche.</summary>
    function WidthOf(const AId: string): Integer;
    /// <summary>Sichtbarkeit von AId setzen.</summary>
    function WithVisible(const AId: string; AVisible: Boolean): TAtlasWelcomeLayout;
    /// <summary>Spaltenzahl (1–3). Plätze rechts davon behalten ihre Spalte und stehen in der Anzeige (Cells) am
    /// Ende der letzten; beim Zurückschalten wieder an ihrem Platz.</summary>
    function WithColumns(AColumns: Integer): TAtlasWelcomeLayout;
    /// <summary>Bereiche aus AIds, die das Layout noch nicht kennt, ans Ende der Spalte mit dem meisten Platz
    /// (kleinste Summe von AWeight über die sichtbaren Plätze; nil = jeder Platz zählt 1, Gleichstand: linke
    /// Spalte). AAdded nennt die neuen Kennungen.</summary>
    function Adopted(const AIds: TArray<string>; const AWeight: TAtlasWelcomeWeight;
      out AAdded: TArray<string>): TAtlasWelcomeLayout;
    /// <summary>Spalte mit dem meisten Platz (siehe Adopted).</summary>
    function RoomiestColumn(const AWeight: TAtlasWelcomeWeight): Integer;
    /// <summary>Layout als JSON mit Name, Spaltenzahl und Plätzen.</summary>
    function ToJson: string;
    /// <summary>False bei ungültigem Text; ALayout ist dann Atlas.</summary>
    class function FromJson(const AText: string; out ALayout: TAtlasWelcomeLayout): Boolean; static;
    /// <summary>Gleicher Name, gleiche Spaltenzahl und gleiche Plätze in derselben Reihenfolge?</summary>
    class function Same(const ALeft, ARight: TAtlasWelcomeLayout): Boolean; static;
  end;


implementation

uses
  System.Math,
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Welcome.Page.Sections;

function Clamp(AValue, AMin, AMax: Integer): Integer;
begin
  Result := AValue;
  if Result < AMin then
  begin
    Result := AMin;
  end;
  if Result > AMax then
  begin
    Result := AMax;
  end;
end;

function SectionIndex(const ASections: TArray<TAtlasWelcomeSection>; const AId: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ASections) do
  begin
    if SameText(ASections[mIndex].Id, AId) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Spalten AWide auf ATarget Spalten falten: überzählige rücken unter die letzte.</summary>
function FoldedCells(const AWide: TAtlasWelcomeCells; ATarget: Integer): TAtlasWelcomeCells;
var
  mColumn: Integer;
  mCell: TAtlasWelcomeCell;
begin
  Result := nil;
  SetLength(Result, ATarget);
  for mColumn := 0 to High(AWide) do
  begin
    for mCell in AWide[mColumn] do
    begin
      if mColumn < ATarget then
      begin
        Result[mColumn] := Result[mColumn] + [TAtlasWelcomeCell.Create(mCell.Id, Clamp(mCell.Span, 1,
          ATarget - mColumn))];
      end
      else
      begin
        Result[ATarget - 1] := Result[ATarget - 1] + [TAtlasWelcomeCell.Create(mCell.Id, 1)];
      end;
    end;
  end;
end;

function FindCell(const AGrid: TAtlasWelcomeCells; const AId: string; out AColumn, ARow: Integer): Boolean;
var
  mColumn, mRow: Integer;
begin
  AColumn := -1;
  ARow := -1;
  for mColumn := 0 to High(AGrid) do
  begin
    for mRow := 0 to High(AGrid[mColumn]) do
    begin
      if SameText(AGrid[mColumn][mRow].Id, AId) then
      begin
        AColumn := mColumn;
        ARow := mRow;
      end;
    end;
  end;
  Result := AColumn >= 0;
end;

/// <summary>Kennung in Spalte AColumn, Zeile ARow; '' außerhalb.</summary>
function CellIdAt(const AGrid: TAtlasWelcomeCells; AColumn, ARow: Integer): string;
begin
  Result := '';
  if (AColumn >= 0) and (AColumn <= High(AGrid)) and (ARow >= 0) and (ARow <= High(AGrid[AColumn])) then
  begin
    Result := AGrid[AColumn][ARow].Id;
  end;
end;

/// <summary>Ziel eines Schritts von (AColumn, ARow); False am Rand.</summary>
function StepTarget(const AGrid: TAtlasWelcomeCells; AColumn, ARow: Integer; ADirection: TAtlasWelcomeMove;
  out ATarget: Integer; out ABefore: string): Boolean;
begin
  case ADirection of
    TAtlasWelcomeMove.Up:
      begin
        Result := ARow > 0;
        ATarget := AColumn;
        ABefore := CellIdAt(AGrid, AColumn, ARow - 1);
      end;
    TAtlasWelcomeMove.Down:
      begin
        Result := ARow < High(AGrid[AColumn]);
        ATarget := AColumn;
        ABefore := CellIdAt(AGrid, AColumn, ARow + 2);
      end;
    TAtlasWelcomeMove.Left:
      begin
        Result := AColumn > 0;
        ATarget := AColumn - 1;
        ABefore := CellIdAt(AGrid, ATarget, ARow);
      end;
  else
    begin
      Result := AColumn < High(AGrid);
      ATarget := AColumn + 1;
      ABefore := CellIdAt(AGrid, ATarget, ARow);
    end;
  end;
end;

function IntegerField(AItem: TJSONObject; const AName: string; ADefault, AMin, AMax: Integer): Integer;
var
  mField: TJSONValue;
begin
  Result := ADefault;
  mField := AItem.GetValue(AName);
  if mField is TJSONNumber then
  begin
    Result := Clamp(TJSONNumber(mField).AsInt, AMin, AMax);
  end;
end;

/// <summary>Plätze aus „slots“ in ALayout; doppelte Kennung: der erste Platz gilt. False bei ungültigem
/// Eintrag.</summary>
function SlotsFromJson(AList: TJSONArray; var ALayout: TAtlasWelcomeLayout): Boolean;
var
  mIndex: Integer;
  mItem: TJSONObject;
  mField: TJSONValue;
  mId: string;
begin
  ALayout.Slots := nil;
  for mIndex := 0 to AList.Count - 1 do
  begin
    if not (AList.Items[mIndex] is TJSONObject) then
    begin
      Exit(False);
    end;
    mItem := TJSONObject(AList.Items[mIndex]);
    mField := mItem.GetValue('id');
    if not (mField is TJSONString) or (Trim(mField.Value) = '') then
    begin
      Exit(False);
    end;
    mId := Trim(mField.Value);
    if ALayout.IndexOf(mId) < 0 then
    begin
      ALayout.Slots := ALayout.Slots + [TAtlasWelcomeSlot.Create(mId,
        IntegerField(mItem, 'column', 0, 0, TAtlasWelcomeLayout.cMaxColumns - 1),
        IntegerField(mItem, 'width', 1, TAtlasWelcomeLayout.cMinWidth, TAtlasWelcomeLayout.cMaxWidth),
        TJsonRead.FlagOr(mItem, 'visible', True))];
    end;
  end;
  Result := True;
end;

{ TAtlasWelcomeLayoutHelper }

class function TAtlasWelcomeLayoutHelper.Atlas: TAtlasWelcomeLayout;
begin
  Result.Name := TAtlasWelcomeLayout.cDefaultName;
  Result.Columns := 2;
  // Testergebnisse (#763) nach dem Projektverlauf, Nicht gesichert (#762) unter der Kachel,
  // Meine Issues (#765), Sprint (#1277), Versionen und Hilfe (#766) am Ende der rechten Spalte.
  Result.Slots := [
    TAtlasWelcomeSlot.Create(TAtlasWelcomeIds.cContinue, 0),
    TAtlasWelcomeSlot.Create(TAtlasWelcomeIds.cProjects, 0),
    TAtlasWelcomeSlot.Create(TAtlasWelcomeIds.cHistory, 0),
    TAtlasWelcomeSlot.Create(TAtlasWelcomeIds.cTests, 0),
    TAtlasWelcomeSlot.Create(TAtlasWelcomeIds.cState, 1),
    TAtlasWelcomeSlot.Create(TAtlasWelcomeIds.cUnsaved, 1),
    TAtlasWelcomeSlot.Create(TAtlasWelcomeIds.cNews, 1),
    TAtlasWelcomeSlot.Create(TAtlasWelcomeIds.cDiscover, 1),
    TAtlasWelcomeSlot.Create(TAtlasWelcomeIds.cSetup, 1),
    TAtlasWelcomeSlot.Create(TAtlasWelcomeIds.cIssues, 1),
    TAtlasWelcomeSlot.Create(TAtlasWelcomeIds.cSprint, 1),
    TAtlasWelcomeSlot.Create(TAtlasWelcomeIds.cVersions, 1),
    TAtlasWelcomeSlot.Create(TAtlasWelcomeIds.cHelp, 1)];
end;

function TAtlasWelcomeLayoutHelper.SlotOf(const AId: string; out ASlot: TAtlasWelcomeSlot): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AId);
  Result := mIndex >= 0;
  if Result then
  begin
    ASlot := Slots[mIndex];
  end
  else
  begin
    ASlot := TAtlasWelcomeSlot.Create(AId, 0);
  end;
end;

function TAtlasWelcomeLayoutHelper.IndexOf(const AId: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(Slots) do
  begin
    if SameText(Slots[mIndex].Id, AId) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasWelcomeLayoutHelper.MovedToTop(const AId: string): TAtlasWelcomeLayout;
var
  mSlot, mMoved: TAtlasWelcomeSlot;
begin
  SlotOf(AId, mMoved);
  mMoved.Column := 0;
  Result.Name := Name;
  Result.Columns := Columns;
  Result.Slots := [mMoved];
  for mSlot in Slots do
  begin
    if not SameText(mSlot.Id, AId) then
    begin
      Result.Slots := Result.Slots + [mSlot];
    end;
  end;
end;

function TAtlasWelcomeLayoutHelper.Arrange(const ASections: TArray<TAtlasWelcomeSection>;
  AColumns: Integer): TArray<TArray<string>>;
var
  mGrid: TAtlasWelcomeCells;
  mColumn: Integer;
  mCell: TAtlasWelcomeCell;
begin
  Result := nil;
  mGrid := Cells(ASections, AColumns);
  SetLength(Result, Length(mGrid));
  for mColumn := 0 to High(mGrid) do
  begin
    for mCell in mGrid[mColumn] do
    begin
      Result[mColumn] := Result[mColumn] + [mCell.Id];
    end;
  end;
end;

function TAtlasWelcomeLayoutHelper.Cells(const ASections: TArray<TAtlasWelcomeSection>;
  AColumns: Integer): TAtlasWelcomeCells;
var
  mWide: TAtlasWelcomeCells;
  mWidth, mColumn, mIndex: Integer;
  mSlot: TAtlasWelcomeSlot;
  mSection: TAtlasWelcomeSection;
begin
  // Zuerst in der Breite des Layouts verteilen (mindestens zwei Spalten für die Vorgabespalten) …
  mWidth := Clamp(Columns, 2, TAtlasWelcomeLayout.cMaxColumns);
  SetLength(mWide, mWidth);
  for mSlot in Slots do
  begin
    mIndex := SectionIndex(ASections, mSlot.Id);
    if mIndex >= 0 then
    begin
      mColumn := Clamp(mSlot.Column, 0, mWidth - 1);
      mWide[mColumn] := mWide[mColumn] + [TAtlasWelcomeCell.Create(ASections[mIndex].Id, Clamp(mSlot.Width,
        TAtlasWelcomeLayout.cMinWidth, TAtlasWelcomeLayout.cMaxWidth))];
    end;
  end;
  for mSection in ASections do
  begin
    if IndexOf(mSection.Id) < 0 then
    begin
      mColumn := Clamp(Ord(mSection.Column), 0, mWidth - 1);
      mWide[mColumn] := mWide[mColumn] + [TAtlasWelcomeCell.Create(mSection.Id, 1)];
    end;
  end;
  // … dann auf die gewünschte Zahl falten.
  Result := FoldedCells(mWide, Clamp(AColumns, TAtlasWelcomeLayout.cMinColumns, TAtlasWelcomeLayout.cMaxColumns));
end;

function TAtlasWelcomeLayoutHelper.MovedTo(const AId: string; AColumn: Integer;
  const ABeforeId: string): TAtlasWelcomeLayout;
var
  mMoved: TAtlasWelcomeSlot;
  mIndex, mBefore: Integer;
begin
  SlotOf(AId, mMoved);
  mMoved.Column := Clamp(AColumn, 0, TAtlasWelcomeLayout.cMaxColumns - 1);
  Result.Name := Name;
  Result.Columns := Columns;
  Result.Slots := nil;
  for mIndex := 0 to High(Slots) do
  begin
    if not SameText(Slots[mIndex].Id, AId) then
    begin
      Result.Slots := Result.Slots + [Slots[mIndex]];
    end;
  end;
  mBefore := -1;
  if (ABeforeId <> '') and not SameText(ABeforeId, AId) then
  begin
    mBefore := Result.IndexOf(ABeforeId);
  end;
  if mBefore < 0 then
  begin
    // Innerhalb einer Spalte gilt die Reihenfolge der Liste: hinten angehängt = letzter der Spalte.
    Result.Slots := Result.Slots + [mMoved];
  end
  else
  begin
    Insert(mMoved, Result.Slots, mBefore);
  end;
end;

function TAtlasWelcomeLayoutHelper.MovedBy(const AId: string; ADirection: TAtlasWelcomeMove;
  const ASections: TArray<TAtlasWelcomeSection>; out ALayout: TAtlasWelcomeLayout): Boolean;
var
  mGrid: TAtlasWelcomeCells;
  mColumn, mRow, mTarget: Integer;
  mBefore: string;
begin
  ALayout := Self;
  mGrid := Cells(ASections, Columns);
  Result := FindCell(mGrid, AId, mColumn, mRow) and StepTarget(mGrid, mColumn, mRow, ADirection, mTarget, mBefore);
  if Result then
  begin
    ALayout := MovedTo(AId, mTarget, mBefore);
  end;
end;

function TAtlasWelcomeLayoutHelper.WithWidth(const AId: string; AWidth: Integer): TAtlasWelcomeLayout;
var
  mIndex: Integer;
begin
  Result := Self;
  Result.Slots := Copy(Slots);
  mIndex := Result.IndexOf(AId);
  if mIndex < 0 then
  begin
    Result.Slots := Result.Slots + [TAtlasWelcomeSlot.Create(AId, 0)];
    mIndex := High(Result.Slots);
  end;
  Result.Slots[mIndex].Width := Clamp(AWidth, TAtlasWelcomeLayout.cMinWidth, TAtlasWelcomeLayout.cMaxWidth);
end;

function TAtlasWelcomeLayoutHelper.WidthOf(const AId: string): Integer;
var
  mSlot: TAtlasWelcomeSlot;
begin
  Result := 1;
  if SlotOf(AId, mSlot) then
  begin
    Result := Clamp(mSlot.Width, TAtlasWelcomeLayout.cMinWidth, TAtlasWelcomeLayout.cMaxWidth);
  end;
end;

function TAtlasWelcomeLayoutHelper.WithVisible(const AId: string; AVisible: Boolean): TAtlasWelcomeLayout;
var
  mIndex: Integer;
begin
  Result := Self;
  Result.Slots := Copy(Slots);
  mIndex := Result.IndexOf(AId);
  if mIndex < 0 then
  begin
    Result.Slots := Result.Slots + [TAtlasWelcomeSlot.Create(AId, 0)];
    mIndex := High(Result.Slots);
  end;
  Result.Slots[mIndex].Visible := AVisible;
end;

function TAtlasWelcomeLayoutHelper.WithColumns(AColumns: Integer): TAtlasWelcomeLayout;
begin
  // Die Plätze behalten ihre Spalte: Cells faltet die rechten unter die letzte, und beim Zurückschalten
  // stehen sie wieder an ihrem Platz.
  Result := Self;
  Result.Slots := Copy(Slots);
  Result.Columns := Clamp(AColumns, TAtlasWelcomeLayout.cMinColumns, TAtlasWelcomeLayout.cMaxColumns);
end;

function TAtlasWelcomeLayoutHelper.Adopted(const AIds: TArray<string>; const AWeight: TAtlasWelcomeWeight;
  out AAdded: TArray<string>): TAtlasWelcomeLayout;
var
  mId: string;
begin
  AAdded := nil;
  Result := Self;
  Result.Slots := Copy(Slots);
  for mId in AIds do
  begin
    if (mId = '') or (Result.IndexOf(mId) >= 0) then
    begin
      Continue;
    end;
    // Jeder neue Bereich zählt für den nächsten mit: mehrere neue verteilen sich.
    Result.Slots := Result.Slots + [TAtlasWelcomeSlot.Create(mId, Result.RoomiestColumn(AWeight))];
    AAdded := AAdded + [mId];
  end;
end;

function TAtlasWelcomeLayoutHelper.RoomiestColumn(const AWeight: TAtlasWelcomeWeight): Integer;
var
  mLoad: TArray<Int64>;
  mCount, mColumn, mIndex, mWeight: Integer;
  mSlot: TAtlasWelcomeSlot;
begin
  mCount := Clamp(Columns, TAtlasWelcomeLayout.cMinColumns, TAtlasWelcomeLayout.cMaxColumns);
  SetLength(mLoad, mCount);
  for mSlot in Slots do
  begin
    if not mSlot.Visible then
    begin
      Continue;
    end;
    mWeight := 1;
    if Assigned(AWeight) then
    begin
      mWeight := AWeight(mSlot.Id);
    end;
    mColumn := Clamp(mSlot.Column, 0, mCount - 1);
    for mIndex := mColumn to Clamp(mColumn + mSlot.Width - 1, 0, mCount - 1) do
    begin
      Inc(mLoad[mIndex], mWeight);
    end;
  end;
  Result := 0;
  for mColumn := 1 to mCount - 1 do
  begin
    if mLoad[mColumn] < mLoad[Result] then
    begin
      Result := mColumn;
    end;
  end;
end;

function TAtlasWelcomeLayoutHelper.ToJson: string;
var
  mRoot, mItem: TJSONObject;
  mList: TJSONArray;
  mSlot: TAtlasWelcomeSlot;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('name', Name);
    mRoot.AddPair('columns', TJSONNumber.Create(Columns));
    mList := TJSONArray.Create;
    mRoot.AddPair('slots', mList);
    for mSlot in Slots do
    begin
      mItem := TJSONObject.Create;
      mItem.AddPair('id', mSlot.Id);
      mItem.AddPair('column', TJSONNumber.Create(mSlot.Column));
      mItem.AddPair('width',
        TJSONNumber.Create(Clamp(mSlot.Width, TAtlasWelcomeLayout.cMinWidth, TAtlasWelcomeLayout.cMaxWidth)));
      mItem.AddPair('visible', TJSONBool.Create(mSlot.Visible));
      mList.AddElement(mItem);
    end;
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasWelcomeLayoutHelper.FromJson(const AText: string; out ALayout: TAtlasWelcomeLayout): Boolean;
var
  mValue, mField: TJSONValue;
  mRoot: TJSONObject;
begin
  ALayout := Atlas;
  Result := False;
  mValue := TJSONObject.ParseJSONValue(AText);
  try
    if mValue is TJSONObject then
    begin
      mRoot := TJSONObject(mValue);
      mField := mRoot.GetValue('slots');
      Result := (mField is TJSONArray) and SlotsFromJson(TJSONArray(mField), ALayout);
      mField := mRoot.GetValue('name');
      if Result and (mField is TJSONString) then
      begin
        ALayout.Name := mField.Value;
      end;
      ALayout.Columns := IntegerField(mRoot, 'columns', ALayout.Columns, TAtlasWelcomeLayout.cMinColumns,
        TAtlasWelcomeLayout.cMaxColumns);
    end;
  finally
    mValue.Free;
  end;
  if not Result then
  begin
    ALayout := Atlas;
  end;
end;

class function TAtlasWelcomeLayoutHelper.Same(const ALeft, ARight: TAtlasWelcomeLayout): Boolean;
var
  mIndex: Integer;
begin
  Result := (ALeft.Name = ARight.Name) and (ALeft.Columns = ARight.Columns) and
    (Length(ALeft.Slots) = Length(ARight.Slots));
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 0 to High(ALeft.Slots) do
  begin
    if not SameText(ALeft.Slots[mIndex].Id, ARight.Slots[mIndex].Id) or
      (ALeft.Slots[mIndex].Column <> ARight.Slots[mIndex].Column) or
      (ALeft.Slots[mIndex].Width <> ARight.Slots[mIndex].Width) or
      (ALeft.Slots[mIndex].Visible <> ARight.Slots[mIndex].Visible) then
    begin
      Exit(False);
    end;
  end;
end;

end.
