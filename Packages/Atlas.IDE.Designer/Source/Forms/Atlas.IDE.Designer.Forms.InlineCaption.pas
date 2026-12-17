/// <summary>Beschriftung direkt im Designer bearbeiten, reine Rechnung ohne IDE.</summary>
/// <remarks>
/// Beschriftung direkt im Designer bearbeiten (#748), reine Rechnung ohne IDE:
/// - PropertyFor: welche Eigenschaft eine Klasse bearbeitet (Caption, Text,
///   EditLabel.Caption, Titel der Spalte bei DB-Grids); eigene Zuordnung aus
///   designer.inlineCaption.properties („TMyEdit=Text, TMyGrid=-“).
/// - Order und Next: Tab-Reihenfolge der Komponenten mit Text nach TabOrder;
///   Labels stehen über FocusControl vor ihrem Feld, sonst nach ihrer Lage.
/// - ColumnAt: Spalte eines Grids unter einem Punkt.
/// - CanBreak und Duplicates: mehrzeilige Captions, doppelte Tastenkürzel.
/// - TAtlasCaptionLayout: Lage des Eingabefelds über dem Text, Spaltenkante,
///   neue Breite nach dem Übernehmen, Klick ohne Ziehen.
/// - TAtlasCaptionHistory: Übernahmen für „Beschriftung rückgängig“.</remarks>
unit Atlas.IDE.Designer.Forms.InlineCaption;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Designer.Forms.Contract.InlineCaption;

type
  TAtlasInlineCaption = class
  public const
    /// <summary>Pfad des Spaltentitels; „*“ steht für den Index der Spalte (ColumnPath).</summary>
    cColumnTitle = 'Columns[*].Title.Caption';
    /// <summary>In der Zuordnung: Klasse ohne Bearbeitung.</summary>
    cNone = '-';
  public
    /// <summary>Eigenschaft für eine Komponente mit der Klassenkette AClassChain (eigene Klasse zuerst);
    /// AHasCaption: sie hat eine veröffentlichte Caption. Leer: keine Bearbeitung.</summary>
    class function PropertyFor(const AClassChain: TArray<string>; AHasCaption: Boolean;
      const AMap: string): string; static;
    /// <summary>Spaltentitel AIndex aus cColumnTitle.</summary>
    class function ColumnPath(AIndex: Integer): string; static;
    /// <summary>Text und TextHint tauschen (Strg+H); andere Pfade bleiben.</summary>
    class function Toggled(const APath: string): string; static;
    /// <summary>Namen in Tab-Reihenfolge.</summary>
    class function Order(const AStops: TArray<TAtlasCaptionStop>): TArray<string>; static;
    /// <summary>Nächster (ABack: vorheriger) Name nach ACurrent in AOrder, am Ende wieder vorn; leer, wenn es
    /// keinen anderen gibt.</summary>
    class function Next(const AOrder: TArray<string>; const ACurrent: string; ABack: Boolean): string; static;
    /// <summary>Spalte unter AX (Client des Grids); AStart: Breite des Indikators, ALine: Breite der Linien.
    /// -1 außerhalb.</summary>
    class function ColumnAt(AX: Integer; const AWidths: TArray<Integer>; AStart, ALine: Integer): Integer; static;
    /// <summary>Darf Umschalt+Enter einen Zeilenumbruch einfügen?</summary>
    class function CanBreak(AWordWrap: Boolean; const AText: string): Boolean; static;
    /// <summary>Indizes der anderen Texte mit demselben Tastenkürzel wie ATexts[AIndex].</summary>
    class function Duplicates(const ATexts: TArray<string>; AIndex: Integer): TArray<Integer>; static;
    /// <summary>Breite des Eingabefelds: mindestens die der Komponente, sonst Text und Rand.</summary>
    class function EditorWidth(AComponentWidth, ATextWidth, APadding: Integer): Integer; static;
  end;

  /// <summary>Lage des Eingabefelds und der Komponente nach dem Übernehmen.</summary>
  TAtlasCaptionLayout = class
  public
    /// <summary>Bearbeitet APath einen Spaltentitel (Columns[…])?</summary>
    class function IsColumn(const APath: string): Boolean; static;
    /// <summary>Linke Kante der Spalte AIndex; AStart: Breite des Indikators, ALine: Breite der Linien.</summary>
    class function ColumnLeft(const AWidths: TArray<Integer>; AStart, ALine, AIndex: Integer): Integer; static;
    /// <summary>Eingabefeld über dem Text in ABounds (Bildschirm): ABand ist die Höhe einer Textzeile, AIndent der
    /// Einzug im Rahmen der GroupBox.</summary>
    class function EditorBand(const ABounds: TRect; AHolder: TAtlasCaptionHolder; ABand, AIndent: Integer): TRect;
      static;
    /// <summary>Lage mit der neuen Breite AWidth; nur rechts verankert wächst sie nach links.</summary>
    class function Fitted(const ABounds: TRect; AWidth: Integer; ARightAnchored: Boolean): TRect; static;
    /// <summary>Liegt AUp höchstens ADragX/ADragY von ADown entfernt (Klick ohne Ziehen)?</summary>
    class function WithinDrag(const ADown, AUp: TPoint; ADragX, ADragY: Integer): Boolean; static;
  end;

  /// <summary>IAtlasCaptionLayout über die Klassenmethoden von TAtlasCaptionLayout (für das Hosting).</summary>
  TAtlasCaptionLayoutService = class(TInterfacedObject, IAtlasCaptionLayout)
  public
    /// <inheritdoc/>
    function IsColumn(const APath: string): Boolean;
    /// <inheritdoc/>
    function ColumnLeft(const AWidths: TArray<Integer>; AStart, ALine, AIndex: Integer): Integer;
    /// <inheritdoc/>
    function EditorBand(const ABounds: TRect; AHolder: TAtlasCaptionHolder; ABand, AIndent: Integer): TRect;
    /// <inheritdoc/>
    function Fitted(const ABounds: TRect; AWidth: Integer; ARightAnchored: Boolean): TRect;
    /// <inheritdoc/>
    function WithinDrag(const ADown, AUp: TPoint; ADragX, ADragY: Integer): Boolean;
  end;

  /// <summary>IAtlasInlineCaption über die Klassenmethoden von TAtlasInlineCaption (für das Hosting).</summary>
  TAtlasInlineCaptionService = class(TInterfacedObject, IAtlasInlineCaption)
  public
    /// <inheritdoc/>
    function PropertyFor(const AClassChain: TArray<string>; AHasCaption: Boolean;
      const AMap: string): string;
    /// <inheritdoc/>
    function ColumnPath(AIndex: Integer): string;
    /// <inheritdoc/>
    function Toggled(const APath: string): string;
    /// <inheritdoc/>
    function Order(const AStops: TArray<TAtlasCaptionStop>): TArray<string>;
    /// <inheritdoc/>
    function Next(const AOrder: TArray<string>; const ACurrent: string; ABack: Boolean): string;
    /// <inheritdoc/>
    function ColumnAt(AX: Integer; const AWidths: TArray<Integer>; AStart, ALine: Integer): Integer;
    /// <inheritdoc/>
    function CanBreak(AWordWrap: Boolean; const AText: string): Boolean;
    /// <inheritdoc/>
    function Duplicates(const ATexts: TArray<string>; AIndex: Integer): TArray<Integer>;
    /// <inheritdoc/>
    function EditorWidth(AComponentWidth, ATextWidth, APadding: Integer): Integer;
  end;

implementation

uses
  System.Math,
  Atlas.IDE.Designer.Forms.FormTexts;

{ TAtlasInlineCaption }

const
  cBuiltIn: array [0 .. 6] of string = ('TCustomMemo=-', 'TMenuItem=-', 'TCustomLabeledEdit=EditLabel.Caption',
    'TCustomEdit=Text', 'TCustomComboBox=Text', 'TCustomDBGrid=' + TAtlasInlineCaption.cColumnTitle,
    'TCustomStaticText=Caption');

function Lookup(const AEntries: TArray<string>; const AClassName: string; out APath: string): Boolean;
var
  mEntry: string;
  mPos: Integer;
begin
  Result := False;
  for mEntry in AEntries do
  begin
    mPos := Pos('=', mEntry);
    if (mPos > 1) and SameText(Trim(Copy(mEntry, 1, mPos - 1)), AClassName) then
    begin
      APath := Trim(Copy(mEntry, mPos + 1, MaxInt));
      Exit(True);
    end;
  end;
end;

function Entries(const AMap: string): TArray<string>;
begin
  Result := AMap.Split([',', ';']);
end;

{ TAtlasInlineCaption }

class function TAtlasInlineCaption.PropertyFor(const AClassChain: TArray<string>; AHasCaption: Boolean;
  const AMap: string): string;
var
  mClass: string;
  mUser, mBuiltIn: TArray<string>;
  mIndex: Integer;
begin
  mUser := Entries(AMap);
  mBuiltIn := nil;
  for mIndex := Low(cBuiltIn) to High(cBuiltIn) do
  begin
    mBuiltIn := mBuiltIn + [cBuiltIn[mIndex]];
  end;
  for mClass in AClassChain do
  begin
    if Lookup(mUser, mClass, Result) or Lookup(mBuiltIn, mClass, Result) then
    begin
      if Result = cNone then
      begin
        Result := '';
      end;
      Exit;
    end;
  end;
  Result := '';
  if AHasCaption then
  begin
    Result := 'Caption';
  end;
end;

class function TAtlasInlineCaption.ColumnPath(AIndex: Integer): string;
begin
  Result := StringReplace(cColumnTitle, '*', IntToStr(AIndex), []);
end;

class function TAtlasInlineCaption.Toggled(const APath: string): string;
begin
  Result := APath;
  if SameText(APath, 'Text') then
  begin
    Result := 'TextHint';
  end
  else if SameText(APath, 'TextHint') then
  begin
    Result := 'Text';
  end;
end;

/// <summary>Kommt der Tab-Pfad A vor B? Ein Container (kürzerer Pfad) vor seinem Inhalt.</summary>
function PathBefore(const A, B: TArray<Integer>): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to Min(High(A), High(B)) do
  begin
    if A[mIndex] <> B[mIndex] then
    begin
      Exit(A[mIndex] < B[mIndex]);
    end;
  end;
  Result := Length(A) < Length(B);
end;

function PlaceBefore(const A, B: TAtlasCaptionStop): Boolean;
begin
  Result := (A.Top < B.Top) or ((A.Top = B.Top) and (A.Left < B.Left));
end;

/// <summary>Stabil sortiert: Steuerelemente mit Fenster nach Tab-Pfad, die anderen nach Lage.</summary>
function Sorted(const AStops: TArray<TAtlasCaptionStop>; AWindowed: Boolean): TArray<TAtlasCaptionStop>;
var
  mStop: TAtlasCaptionStop;
  mIndex: Integer;
begin
  Result := nil;
  for mStop in AStops do
  begin
    if (Length(mStop.TabPath) > 0) <> AWindowed then
    begin
      Continue;
    end;
    mIndex := Length(Result);
    while (mIndex > 0) and ((AWindowed and PathBefore(mStop.TabPath, Result[mIndex - 1].TabPath)) or
      (not AWindowed and PlaceBefore(mStop, Result[mIndex - 1]))) do
    begin
      Dec(mIndex);
    end;
    Insert(mStop, Result, mIndex);
  end;
end;

function IndexOfName(const AStops: TArray<TAtlasCaptionStop>; const AName: string): Integer;
begin
  for Result := 0 to High(AStops) do
  begin
    if SameText(AStops[Result].Name, AName) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

/// <summary>Index nach AIndex und allem, was in AList[AIndex] liegt (auch tiefer).</summary>
function AfterContent(const AList: TArray<TAtlasCaptionStop>; AIndex: Integer): Integer;
var
  mInside: TArray<string>;
  mName: string;
  mFound: Boolean;
begin
  mInside := [AList[AIndex].Name];
  Result := AIndex + 1;
  mFound := True;
  while mFound and (Result <= High(AList)) do
  begin
    mFound := False;
    for mName in mInside do
    begin
      mFound := mFound or SameText(AList[Result].Parent, mName);
    end;
    if mFound then
    begin
      mInside := mInside + [AList[Result].Name];
      Inc(Result);
    end;
  end;
end;

/// <summary>Platz für ein Label ohne FocusControl: vor dem ersten Geschwister mit Fenster, das nach ihm kommt,
/// sonst nach dem letzten Geschwister und dessen Inhalt, sonst nach dem Parent, sonst am Ende.</summary>
function SlotOf(const AList: TArray<TAtlasCaptionStop>; const ALabel: TAtlasCaptionStop): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AList) do
  begin
    if SameText(AList[mIndex].Parent, ALabel.Parent) then
    begin
      if (Length(AList[mIndex].TabPath) > 0) and PlaceBefore(ALabel, AList[mIndex]) then
      begin
        Exit(mIndex);
      end;
      Result := AfterContent(AList, mIndex);
    end;
  end;
  if Result < 0 then
  begin
    Result := IndexOfName(AList, ALabel.Parent) + 1;
  end;
  if Result <= 0 then
  begin
    Result := Length(AList);
  end;
end;

class function TAtlasInlineCaption.Order(const AStops: TArray<TAtlasCaptionStop>): TArray<string>;
var
  mList: TArray<TAtlasCaptionStop>;
  mLabel: TAtlasCaptionStop;
  mSlot: Integer;
begin
  mList := Sorted(AStops, True);
  for mLabel in Sorted(AStops, False) do
  begin
    mSlot := -1;
    if mLabel.FocusControl <> '' then
    begin
      mSlot := IndexOfName(mList, mLabel.FocusControl);
    end;
    if mSlot < 0 then
    begin
      mSlot := SlotOf(mList, mLabel);
    end;
    Insert(mLabel, mList, mSlot);
  end;
  Result := nil;
  for mLabel in mList do
  begin
    Result := Result + [mLabel.Name];
  end;
end;

class function TAtlasInlineCaption.Next(const AOrder: TArray<string>; const ACurrent: string;
  ABack: Boolean): string;
var
  mIndex, mStep: Integer;
begin
  Result := '';
  mIndex := High(AOrder);
  while (mIndex >= 0) and not SameText(AOrder[mIndex], ACurrent) do
  begin
    Dec(mIndex);
  end;
  if (mIndex < 0) or (Length(AOrder) < 2) then
  begin
    Exit;
  end;
  mStep := 1;
  if ABack then
  begin
    mStep := -1;
  end;
  Result := AOrder[(mIndex + mStep + Length(AOrder)) mod Length(AOrder)];
end;

class function TAtlasInlineCaption.ColumnAt(AX: Integer; const AWidths: TArray<Integer>; AStart,
  ALine: Integer): Integer;
var
  mLeft: Integer;
begin
  mLeft := AStart;
  for Result := 0 to High(AWidths) do
  begin
    if (AX >= mLeft) and (AX < mLeft + AWidths[Result] + ALine) then
    begin
      Exit;
    end;
    mLeft := mLeft + AWidths[Result] + ALine;
  end;
  Result := -1;
end;

class function TAtlasInlineCaption.CanBreak(AWordWrap: Boolean; const AText: string): Boolean;
begin
  Result := AWordWrap or (Pos(#10, AText) > 0) or (Pos(#13, AText) > 0);
end;

class function TAtlasInlineCaption.Duplicates(const ATexts: TArray<string>; AIndex: Integer): TArray<Integer>;
var
  mKey: Char;
  mIndex: Integer;
begin
  Result := nil;
  if (AIndex < 0) or (AIndex > High(ATexts)) then
  begin
    Exit;
  end;
  mKey := TAtlasFormTexts.AcceleratorOf(ATexts[AIndex]);
  if mKey = #0 then
  begin
    Exit;
  end;
  for mIndex := 0 to High(ATexts) do
  begin
    if (mIndex <> AIndex) and (TAtlasFormTexts.AcceleratorOf(ATexts[mIndex]) = mKey) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

class function TAtlasInlineCaption.EditorWidth(AComponentWidth, ATextWidth, APadding: Integer): Integer;
begin
  Result := AComponentWidth;
  if ATextWidth + APadding > Result then
  begin
    Result := ATextWidth + APadding;
  end;
end;

{ TAtlasCaptionLayout }

class function TAtlasCaptionLayout.IsColumn(const APath: string): Boolean;
begin
  Result := Pos('Columns[', APath) = 1;
end;

class function TAtlasCaptionLayout.ColumnLeft(const AWidths: TArray<Integer>; AStart, ALine, AIndex: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := AStart;
  for mIndex := 0 to Min(AIndex, Length(AWidths)) - 1 do
  begin
    Result := Result + AWidths[mIndex] + ALine;
  end;
end;

class function TAtlasCaptionLayout.EditorBand(const ABounds: TRect; AHolder: TAtlasCaptionHolder;
  ABand, AIndent: Integer): TRect;
begin
  Result := ABounds;
  case AHolder of
    TAtlasCaptionHolder.GroupBox:
      Result := Rect(ABounds.Left + AIndent, ABounds.Top, ABounds.Right - AIndent, ABounds.Top + ABand);
    TAtlasCaptionHolder.TabSheet:
      Result := Rect(ABounds.Left, ABounds.Top - ABand, ABounds.Right, ABounds.Top);
    TAtlasCaptionHolder.Other:
      if ABounds.Height > ABand then
      begin
        Result.Top := ABounds.Top + (ABounds.Height - ABand) div 2;
        Result.Bottom := Result.Top + ABand;
      end;
    TAtlasCaptionHolder.TextControl:
      // Das Eingabefeld deckt das ganze Steuerelement.
      Result := ABounds;
  end;
end;

class function TAtlasCaptionLayout.Fitted(const ABounds: TRect; AWidth: Integer; ARightAnchored: Boolean): TRect;
begin
  Result := ABounds;
  if ARightAnchored then
  begin
    Result.Left := ABounds.Right - AWidth;
  end
  else
  begin
    Result.Right := ABounds.Left + AWidth;
  end;
end;

class function TAtlasCaptionLayout.WithinDrag(const ADown, AUp: TPoint; ADragX, ADragY: Integer): Boolean;
begin
  Result := (Abs(AUp.X - ADown.X) <= ADragX) and (Abs(AUp.Y - ADown.Y) <= ADragY);
end;

{ TAtlasCaptionLayoutService }

function TAtlasCaptionLayoutService.IsColumn(const APath: string): Boolean;
begin
  Result := TAtlasCaptionLayout.IsColumn(APath);
end;

function TAtlasCaptionLayoutService.ColumnLeft(const AWidths: TArray<Integer>; AStart, ALine, AIndex: Integer): Integer;
begin
  Result := TAtlasCaptionLayout.ColumnLeft(AWidths, AStart, ALine, AIndex);
end;

function TAtlasCaptionLayoutService.EditorBand(const ABounds: TRect; AHolder: TAtlasCaptionHolder; ABand,
    AIndent: Integer): TRect;
begin
  Result := TAtlasCaptionLayout.EditorBand(ABounds, AHolder, ABand, AIndent);
end;

function TAtlasCaptionLayoutService.Fitted(const ABounds: TRect; AWidth: Integer; ARightAnchored: Boolean): TRect;
begin
  Result := TAtlasCaptionLayout.Fitted(ABounds, AWidth, ARightAnchored);
end;

function TAtlasCaptionLayoutService.WithinDrag(const ADown, AUp: TPoint; ADragX, ADragY: Integer): Boolean;
begin
  Result := TAtlasCaptionLayout.WithinDrag(ADown, AUp, ADragX, ADragY);
end;

{ TAtlasInlineCaptionService }

function TAtlasInlineCaptionService.PropertyFor(const AClassChain: TArray<string>; AHasCaption: Boolean;
    const AMap: string): string;
begin
  Result := TAtlasInlineCaption.PropertyFor(AClassChain, AHasCaption, AMap);
end;

function TAtlasInlineCaptionService.ColumnPath(AIndex: Integer): string;
begin
  Result := TAtlasInlineCaption.ColumnPath(AIndex);
end;

function TAtlasInlineCaptionService.Toggled(const APath: string): string;
begin
  Result := TAtlasInlineCaption.Toggled(APath);
end;

function TAtlasInlineCaptionService.Order(const AStops: TArray<TAtlasCaptionStop>): TArray<string>;
begin
  Result := TAtlasInlineCaption.Order(AStops);
end;

function TAtlasInlineCaptionService.Next(const AOrder: TArray<string>; const ACurrent: string; ABack: Boolean): string;
begin
  Result := TAtlasInlineCaption.Next(AOrder, ACurrent, ABack);
end;

function TAtlasInlineCaptionService.ColumnAt(AX: Integer; const AWidths: TArray<Integer>; AStart,
    ALine: Integer): Integer;
begin
  Result := TAtlasInlineCaption.ColumnAt(AX, AWidths, AStart, ALine);
end;

function TAtlasInlineCaptionService.CanBreak(AWordWrap: Boolean; const AText: string): Boolean;
begin
  Result := TAtlasInlineCaption.CanBreak(AWordWrap, AText);
end;

function TAtlasInlineCaptionService.Duplicates(const ATexts: TArray<string>; AIndex: Integer): TArray<Integer>;
begin
  Result := TAtlasInlineCaption.Duplicates(ATexts, AIndex);
end;

function TAtlasInlineCaptionService.EditorWidth(AComponentWidth, ATextWidth, APadding: Integer): Integer;
begin
  Result := TAtlasInlineCaption.EditorWidth(AComponentWidth, ATextWidth, APadding);
end;

end.
