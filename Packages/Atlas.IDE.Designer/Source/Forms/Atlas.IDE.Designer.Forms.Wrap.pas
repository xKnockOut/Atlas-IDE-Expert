/// <summary>Controls in einen Container einpacken und Container auflösen, ohne VCL und Windows.</summary>
/// <remarks>
/// Controls in einen Container einpacken und Container auflösen (#733), ohne
/// VCL und Windows.
/// - Rechteck: umschließendes Rechteck der Auswahl plus Innenrand, oben dazu
///   die Höhe der Beschriftung (GroupBox).
/// - Koordinaten: im Container = im Parent minus Lage des Containers und
///   Abstand seines Clients; beim Auflösen umgekehrt.
/// - TabOrder: Kinder behalten ihre Reihenfolge untereinander; beim Auflösen
///   kommen sie an der Stelle des Containers in die Reihe des Parents.
/// - Anchors des Containers: die Seiten, an denen alle Kinder verankert sind;
///   ohne gemeinsame links und oben.
/// - GridPanel: Zeilen nach Oberkante (± halbe Höhe), Spalten = längste Zeile,
///   Reihenfolge zeilenweise von links nach rechts.
/// - Verweise im Code: Zeilen mit dem Namen als ganzem Wort, ohne die
///   Felddeklaration „Name: TKlasse;“ und ohne Kommentarzeilen.
/// - Namenspräfix je Containerklasse (pnl, gbx, …); unbekannte Klassen: die
///   ersten drei Buchstaben ohne „T“, klein.
/// - TAtlasWrapOrder: freie Namen, Z-Reihenfolge nach Einpacken und Auflösen,
///   TabOrder des Containers, Menü der Klassen und Text der Verweise.</remarks>
unit Atlas.IDE.Designer.Forms.Wrap;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Designer.Forms.Contract.Anchors,
  Atlas.IDE.Designer.Forms.Contract.Wrap;

type
  TAtlasContainerWrap = class
  public
    /// <summary>Umschließendes Rechteck von ABounds; leer ohne.</summary>
    class function Enclosing(const ABounds: TArray<TRect>): TRect; static;
    /// <summary>Lage des neuen Containers im Parent.</summary>
    class function ContainerBounds(const ABounds: TArray<TRect>; APadding, ACaptionHeight: Integer): TRect; static;
    /// <summary>Lage im Container: AClientOffset ist der Abstand des Clients zur Außenkante.</summary>
    class function IntoContainer(const ABounds, AContainer: TRect; const AClientOffset: TPoint): TRect; static;
    /// <summary>Lage im Parent des Containers (Auflösen).</summary>
    class function OutOfContainer(const ABounds, AContainer: TRect; const AClientOffset: TPoint): TRect; static;
    /// <summary>Indizes nach TabOrder.</summary>
    class function ByTabOrder(const ATabOrders: TArray<Integer>): TArray<Integer>; static;
    /// <summary>Neue TabOrder der Kinder beim Auflösen: ab der des Containers, in ihrer Reihenfolge.</summary>
    class function UnwrapTabOrders(AContainerTabOrder: Integer;
      const AChildOrders: TArray<Integer>): TArray<Integer>; static;
    /// <summary>Anchors des Containers: was alle Kinder gemeinsam haben, mindestens links oder rechts und oben oder
    /// unten.</summary>
    class function ContainerAnchors(const AChildAnchors: TArray<TAtlasAnchorSet>): TAtlasAnchorSet; static;
    /// <summary>Zeilen, Spalten und Reihenfolge der Rechtecke ABounds als Raster.</summary>
    class function GridCells(const ABounds: TArray<TRect>): TAtlasGridCells; static;
    /// <summary>Zeilen (ab 1) im Quelltext, die AName als Wort nennen, ohne Deklaration und Kommentar.</summary>
    class function References(const ASource, AName: string): TArray<Integer>; static;
    /// <summary>Namenspräfix für einen Container der Klasse AClassName.</summary>
    class function PrefixFor(const AClassName: string): string; static;
  end;

  /// <summary>Namen, Reihenfolgen und Texte rund um Einpacken und Auflösen.</summary>
  TAtlasWrapOrder = class
  public
    /// <summary>AName, sonst AName2, AName3, … bis AExists den Namen nicht kennt.</summary>
    class function UniqueName(const AName: string; const AExists: TFunc<string, Boolean>): string; static;
    /// <summary>Vorschlag für die Seite eines neuen PageControls: Präfix der Seite und, was im Namen des
    /// Containers nach dessen Präfix steht (pgcDaten → tshDaten).</summary>
    class function SheetName(const AContainerName, AContainerClass: string): string; static;
    /// <summary>Menü: eingebaute Klassen, dann die aus AExtra (Komma oder Semikolon) ohne Doppelte.</summary>
    class function ClassNames(const ABuiltIn: array of string; const AExtra: string): TArray<string>; static;
    /// <summary>Z-Reihenfolge nach dem Einpacken: der Container an der Stelle des obersten Kinds, die Kinder
    /// nicht mehr im Parent.</summary>
    class function WrapStack(const AStack, AChildren: TArray<string>; const AContainer: string): TArray<string>;
      static;
    /// <summary>Z-Reihenfolge nach dem Auflösen: an der Stelle des Containers seine Kinder.</summary>
    class function UnwrapStack(const AStack, AChildren: TArray<string>; const AContainer: string): TArray<string>;
      static;
    /// <summary>TabOrder des neuen Containers: die kleinste der Kinder (-1 ohne).</summary>
    class function ContainerTabOrder(const AChildTabs: TArray<Integer>): Integer; static;
    /// <summary>Kinder mit TabOrder (ATabs[i] >= 0): Namen und TabOrder in ihrer Reihenfolge.</summary>
    class procedure TabbedChildren(const ANames: TArray<string>; const ATabs: TArray<Integer>;
      out ATabbedNames: TArray<string>; out ATabbedTabs: TArray<Integer>); static;
    /// <summary>Zeilen ALines (ab 1) aus ASource als „Zeile: Text“, je in einer neuen Zeile, höchstens
    /// AMax.</summary>
    class function ReferenceText(const ASource: string; const ALines: TArray<Integer>; AMax: Integer): string;
      static;
  end;

  /// <summary>IAtlasContainerWrap über die Klassenmethoden von TAtlasContainerWrap (für das Hosting).</summary>
  TAtlasContainerWrapService = class(TInterfacedObject, IAtlasContainerWrap)
  public
    /// <inheritdoc/>
    function ContainerBounds(const ABounds: TArray<TRect>; APadding, ACaptionHeight: Integer): TRect;
    /// <inheritdoc/>
    function IntoContainer(const ABounds, AContainer: TRect; const AClientOffset: TPoint): TRect;
    /// <inheritdoc/>
    function OutOfContainer(const ABounds, AContainer: TRect; const AClientOffset: TPoint): TRect;
    /// <inheritdoc/>
    function ByTabOrder(const ATabOrders: TArray<Integer>): TArray<Integer>;
    /// <inheritdoc/>
    function UnwrapTabOrders(AContainerTabOrder: Integer;
      const AChildOrders: TArray<Integer>): TArray<Integer>;
    /// <inheritdoc/>
    function ContainerAnchors(const AChildAnchors: TArray<TAtlasAnchorSet>): TAtlasAnchorSet;
    /// <inheritdoc/>
    function GridCells(const ABounds: TArray<TRect>): TAtlasGridCells;
    /// <inheritdoc/>
    function References(const ASource, AName: string): TArray<Integer>;
    /// <inheritdoc/>
    function PrefixFor(const AClassName: string): string;
  end;

  /// <summary>IAtlasWrapOrder über die Klassenmethoden von TAtlasWrapOrder (für das Hosting).</summary>
  TAtlasWrapOrderService = class(TInterfacedObject, IAtlasWrapOrder)
  public
    /// <inheritdoc/>
    function UniqueName(const AName: string; const AExists: TFunc<string, Boolean>): string;
    /// <inheritdoc/>
    function SheetName(const AContainerName, AContainerClass: string): string;
    /// <inheritdoc/>
    function ClassNames(const ABuiltIn: array of string; const AExtra: string): TArray<string>;
    /// <inheritdoc/>
    function WrapStack(const AStack, AChildren: TArray<string>; const AContainer: string): TArray<string>;
    /// <inheritdoc/>
    function UnwrapStack(const AStack, AChildren: TArray<string>; const AContainer: string): TArray<string>;
    /// <inheritdoc/>
    function ContainerTabOrder(const AChildTabs: TArray<Integer>): Integer;
    /// <inheritdoc/>
    procedure TabbedChildren(const ANames: TArray<string>; const ATabs: TArray<Integer>;
      out ATabbedNames: TArray<string>; out ATabbedTabs: TArray<Integer>);
    /// <inheritdoc/>
    function ReferenceText(const ASource: string; const ALines: TArray<Integer>; AMax: Integer): string;
  end;

implementation

uses
  System.Math,
  System.Character,
  Atlas.IDE.Designer.Forms.Names;

{ TAtlasContainerWrap }

class function TAtlasContainerWrap.Enclosing(const ABounds: TArray<TRect>): TRect;
var
  mBounds: TRect;
begin
  if Length(ABounds) = 0 then
  begin
    Exit(TRect.Empty);
  end;
  Result := ABounds[0];
  for mBounds in ABounds do
  begin
    Result := TRect.Union(Result, mBounds);
  end;
end;

class function TAtlasContainerWrap.ContainerBounds(const ABounds: TArray<TRect>;
  APadding, ACaptionHeight: Integer): TRect;
begin
  Result := Enclosing(ABounds);
  Result := Rect(Result.Left - APadding, Result.Top - APadding - ACaptionHeight, Result.Right + APadding,
    Result.Bottom + APadding);
end;

class function TAtlasContainerWrap.IntoContainer(const ABounds, AContainer: TRect; const AClientOffset: TPoint): TRect;
begin
  Result := ABounds;
  Result.Offset(-AContainer.Left - AClientOffset.X, -AContainer.Top - AClientOffset.Y);
end;

class function TAtlasContainerWrap.OutOfContainer(const ABounds, AContainer: TRect; const AClientOffset: TPoint): TRect;
begin
  Result := ABounds;
  Result.Offset(AContainer.Left + AClientOffset.X, AContainer.Top + AClientOffset.Y);
end;

class function TAtlasContainerWrap.ByTabOrder(const ATabOrders: TArray<Integer>): TArray<Integer>;
var
  mOuter, mInner, mSwap: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ATabOrders));
  for mOuter := 0 to High(Result) do
  begin
    Result[mOuter] := mOuter;
  end;
  for mOuter := 1 to High(Result) do
  begin
    mInner := mOuter;
    while (mInner > 0) and (ATabOrders[Result[mInner]] < ATabOrders[Result[mInner - 1]]) do
    begin
      mSwap := Result[mInner];
      Result[mInner] := Result[mInner - 1];
      Result[mInner - 1] := mSwap;
      Dec(mInner);
    end;
  end;
end;

class function TAtlasContainerWrap.UnwrapTabOrders(AContainerTabOrder: Integer;
  const AChildOrders: TArray<Integer>): TArray<Integer>;
var
  mOrder: TArray<Integer>;
  mIndex: Integer;
begin
  mOrder := ByTabOrder(AChildOrders);
  Result := nil;
  SetLength(Result, Length(AChildOrders));
  for mIndex := 0 to High(mOrder) do
  begin
    Result[mOrder[mIndex]] := AContainerTabOrder + mIndex;
  end;
end;

class function TAtlasContainerWrap.ContainerAnchors(const AChildAnchors: TArray<TAtlasAnchorSet>): TAtlasAnchorSet;
var
  mAnchors: TAtlasAnchorSet;
begin
  if Length(AChildAnchors) = 0 then
  begin
    Exit([TAtlasAnchorSide.Left, TAtlasAnchorSide.Top]);
  end;
  Result := [TAtlasAnchorSide.Left, TAtlasAnchorSide.Top, TAtlasAnchorSide.Right, TAtlasAnchorSide.Bottom];
  for mAnchors in AChildAnchors do
  begin
    Result := Result * mAnchors;
  end;
  if not ((TAtlasAnchorSide.Left in Result) or (TAtlasAnchorSide.Right in Result)) then
  begin
    Include(Result, TAtlasAnchorSide.Left);
  end;
  if not ((TAtlasAnchorSide.Top in Result) or (TAtlasAnchorSide.Bottom in Result)) then
  begin
    Include(Result, TAtlasAnchorSide.Top);
  end;
end;

function SortedBy(const ABounds: TArray<TRect>; const AIndices: TArray<Integer>; AByLeft: Boolean): TArray<Integer>;
var
  mOuter, mInner, mSwap: Integer;

  function Before(A, B: Integer): Boolean;
  begin
    if AByLeft then
    begin
      Result := ABounds[A].Left < ABounds[B].Left;
    end
    else
    begin
      Result := (ABounds[A].Top < ABounds[B].Top) or ((ABounds[A].Top = ABounds[B].Top) and
        (ABounds[A].Left < ABounds[B].Left));
    end;
  end;

begin
  Result := Copy(AIndices);
  for mOuter := 1 to High(Result) do
  begin
    mInner := mOuter;
    while (mInner > 0) and Before(Result[mInner], Result[mInner - 1]) do
    begin
      mSwap := Result[mInner];
      Result[mInner] := Result[mInner - 1];
      Result[mInner - 1] := mSwap;
      Dec(mInner);
    end;
  end;
end;

class function TAtlasContainerWrap.GridCells(const ABounds: TArray<TRect>): TAtlasGridCells;
var
  mAll, mRow: TArray<Integer>;
  mIndex, mRowTop, mRowHalf: Integer;

  procedure CloseRow;
  begin
    if Length(mRow) > 0 then
    begin
      Result.Order := Result.Order + SortedBy(ABounds, mRow, True);
      Result.Columns := Max(Result.Columns, Length(mRow));
      Inc(Result.Rows);
      mRow := nil;
    end;
  end;

begin
  Result.Columns := 0;
  Result.Rows := 0;
  Result.Order := nil;
  mAll := nil;
  for mIndex := 0 to High(ABounds) do
  begin
    mAll := mAll + [mIndex];
  end;
  mRow := nil;
  mRowTop := 0;
  mRowHalf := 0;
  for mIndex in SortedBy(ABounds, mAll, False) do
  begin
    if (Length(mRow) > 0) and (ABounds[mIndex].Top > mRowTop + mRowHalf) then
    begin
      CloseRow;
    end;
    if Length(mRow) = 0 then
    begin
      mRowTop := ABounds[mIndex].Top;
      mRowHalf := ABounds[mIndex].Height div 2;
    end;
    mRow := mRow + [mIndex];
  end;
  CloseRow;
end;

function IsWordAt(const ALine, AName: string; APos: Integer): Boolean;
var
  mAfter: Integer;
begin
  mAfter := APos + Length(AName);
  Result := ((APos = 1) or not (ALine[APos - 1].IsLetterOrDigit or (ALine[APos - 1] = '_'))) and
    ((mAfter > Length(ALine)) or not (ALine[mAfter].IsLetterOrDigit or (ALine[mAfter] = '_')));
end;

function NamesWord(const ALine, AName: string): Boolean;
var
  mLower, mName: string;
  mPos: Integer;
begin
  mLower := LowerCase(ALine);
  mName := LowerCase(AName);
  mPos := Pos(mName, mLower);
  while mPos > 0 do
  begin
    if IsWordAt(mLower, mName, mPos) then
    begin
      Exit(True);
    end;
    mPos := Pos(mName, mLower, mPos + 1);
  end;
  Result := False;
end;

function IsDeclaration(const ALine, AName: string): Boolean;
var
  mText: string;
begin
  mText := LowerCase(Trim(ALine));
  Result := mText.StartsWith(LowerCase(AName)) and Trim(Copy(mText, Length(AName) + 1, MaxInt)).StartsWith(':');
end;

function IsComment(const ALine: string): Boolean;
var
  mText: string;
begin
  mText := Trim(ALine);
  Result := mText.StartsWith('//') or mText.StartsWith('{') or mText.StartsWith('(*');
end;

class function TAtlasContainerWrap.References(const ASource, AName: string): TArray<Integer>;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  mLines := ASource.Replace(#13#10, #10).Split([#10]);
  for mIndex := 0 to High(mLines) do
  begin
    if NamesWord(mLines[mIndex], AName) and not IsDeclaration(mLines[mIndex], AName) and
      not IsComment(mLines[mIndex]) then
    begin
      Result := Result + [mIndex + 1];
    end;
  end;
end;

class function TAtlasContainerWrap.PrefixFor(const AClassName: string): string;
const
  cClasses: array[0..6] of string = ('TPanel', 'TGroupBox', 'TFlowPanel', 'TGridPanel', 'TScrollBox', 'TPageControl',
    'TTabSheet');
  cPrefixes: array[0..6] of string = ('pnl', 'gbx', 'fpn', 'gpn', 'sbx', 'pgc', 'tsh');
  /// <summary>Andere Klassen: die ersten Buchstaben des Namens ohne „T“, so lang wie die bekannten Präfixe.</summary>
  cPrefixLength = 3;
var
  mIndex: Integer;
begin
  for mIndex := Low(cClasses) to High(cClasses) do
  begin
    if SameText(AClassName, cClasses[mIndex]) then
    begin
      Exit(cPrefixes[mIndex]);
    end;
  end;
  Result := AClassName;
  if (Length(Result) > 1) and ((Result[1] = 'T') or (Result[1] = 't')) then
  begin
    Result := Copy(Result, 2, MaxInt);
  end;
  Result := LowerCase(Copy(Result, 1, cPrefixLength));
end;

{ TAtlasWrapOrder }

class function TAtlasWrapOrder.UniqueName(const AName: string; const AExists: TFunc<string, Boolean>): string;
var
  mNumber: Integer;
begin
  Result := AName;
  mNumber := 1;
  while AExists(Result) do
  begin
    Inc(mNumber);
    Result := AName + IntToStr(mNumber);
  end;
end;

class function TAtlasWrapOrder.SheetName(const AContainerName, AContainerClass: string): string;
begin
  Result := TAtlasContainerWrap.PrefixFor('TTabSheet') +
    Copy(AContainerName, Length(TAtlasContainerWrap.PrefixFor(AContainerClass)) + 1, MaxInt);
end;

class function TAtlasWrapOrder.ClassNames(const ABuiltIn: array of string; const AExtra: string): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in ABuiltIn do
  begin
    Result := Result + [mName];
  end;
  for mName in AExtra.Split([',', ';']) do
  begin
    if (Trim(mName) <> '') and not TAtlasDesignerNames.Contains(Result, Trim(mName)) then
    begin
      Result := Result + [Trim(mName)];
    end;
  end;
end;

class function TAtlasWrapOrder.WrapStack(const AStack, AChildren: TArray<string>;
  const AContainer: string): TArray<string>;
var
  mTop, mIndex: Integer;
begin
  mTop := -1;
  for mIndex := 0 to High(AStack) do
  begin
    if TAtlasDesignerNames.Contains(AChildren, AStack[mIndex]) then
    begin
      mTop := mIndex;
    end;
  end;
  Result := nil;
  for mIndex := 0 to High(AStack) do
  begin
    if mIndex = mTop then
    begin
      Result := Result + [AContainer];
    end
    else if not TAtlasDesignerNames.Contains(AChildren, AStack[mIndex]) then
    begin
      Result := Result + [AStack[mIndex]];
    end;
  end;
end;

class function TAtlasWrapOrder.UnwrapStack(const AStack, AChildren: TArray<string>;
  const AContainer: string): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in AStack do
  begin
    if SameText(mName, AContainer) then
    begin
      Result := Result + AChildren;
    end
    else
    begin
      Result := Result + [mName];
    end;
  end;
end;

class function TAtlasWrapOrder.ContainerTabOrder(const AChildTabs: TArray<Integer>): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex in TAtlasContainerWrap.ByTabOrder(AChildTabs) do
  begin
    if (Result < 0) and (AChildTabs[mIndex] >= 0) then
    begin
      Result := AChildTabs[mIndex];
    end;
  end;
end;

class procedure TAtlasWrapOrder.TabbedChildren(const ANames: TArray<string>; const ATabs: TArray<Integer>;
  out ATabbedNames: TArray<string>; out ATabbedTabs: TArray<Integer>);
var
  mIndex: Integer;
begin
  ATabbedNames := nil;
  ATabbedTabs := nil;
  for mIndex := 0 to High(ANames) do
  begin
    if ATabs[mIndex] >= 0 then
    begin
      ATabbedNames := ATabbedNames + [ANames[mIndex]];
      ATabbedTabs := ATabbedTabs + [ATabs[mIndex]];
    end;
  end;
end;

class function TAtlasWrapOrder.ReferenceText(const ASource: string; const ALines: TArray<Integer>;
  AMax: Integer): string;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  Result := '';
  mLines := ASource.Replace(#13#10, #10).Split([#10]);
  for mIndex := 0 to Min(High(ALines), AMax - 1) do
  begin
    if (ALines[mIndex] >= 1) and (ALines[mIndex] <= Length(mLines)) then
    begin
      Result := Result + sLineBreak + IntToStr(ALines[mIndex]) + ': ' + Trim(mLines[ALines[mIndex] - 1]);
    end;
  end;
end;

{ TAtlasContainerWrapService }

function TAtlasContainerWrapService.ContainerBounds(const ABounds: TArray<TRect>; APadding,
    ACaptionHeight: Integer): TRect;
begin
  Result := TAtlasContainerWrap.ContainerBounds(ABounds, APadding, ACaptionHeight);
end;

function TAtlasContainerWrapService.IntoContainer(const ABounds, AContainer: TRect; const AClientOffset: TPoint): TRect;
begin
  Result := TAtlasContainerWrap.IntoContainer(ABounds, AContainer, AClientOffset);
end;

function TAtlasContainerWrapService.OutOfContainer(const ABounds, AContainer: TRect;
    const AClientOffset: TPoint): TRect;
begin
  Result := TAtlasContainerWrap.OutOfContainer(ABounds, AContainer, AClientOffset);
end;

function TAtlasContainerWrapService.ByTabOrder(const ATabOrders: TArray<Integer>): TArray<Integer>;
begin
  Result := TAtlasContainerWrap.ByTabOrder(ATabOrders);
end;

function TAtlasContainerWrapService.UnwrapTabOrders(AContainerTabOrder: Integer;
    const AChildOrders: TArray<Integer>): TArray<Integer>;
begin
  Result := TAtlasContainerWrap.UnwrapTabOrders(AContainerTabOrder, AChildOrders);
end;

function TAtlasContainerWrapService.ContainerAnchors(const AChildAnchors: TArray<TAtlasAnchorSet>): TAtlasAnchorSet;
begin
  Result := TAtlasContainerWrap.ContainerAnchors(AChildAnchors);
end;

function TAtlasContainerWrapService.GridCells(const ABounds: TArray<TRect>): TAtlasGridCells;
begin
  Result := TAtlasContainerWrap.GridCells(ABounds);
end;

function TAtlasContainerWrapService.References(const ASource, AName: string): TArray<Integer>;
begin
  Result := TAtlasContainerWrap.References(ASource, AName);
end;

function TAtlasContainerWrapService.PrefixFor(const AClassName: string): string;
begin
  Result := TAtlasContainerWrap.PrefixFor(AClassName);
end;

{ TAtlasWrapOrderService }

function TAtlasWrapOrderService.UniqueName(const AName: string; const AExists: TFunc<string, Boolean>): string;
begin
  Result := TAtlasWrapOrder.UniqueName(AName, AExists);
end;

function TAtlasWrapOrderService.SheetName(const AContainerName, AContainerClass: string): string;
begin
  Result := TAtlasWrapOrder.SheetName(AContainerName, AContainerClass);
end;

function TAtlasWrapOrderService.ClassNames(const ABuiltIn: array of string; const AExtra: string): TArray<string>;
begin
  Result := TAtlasWrapOrder.ClassNames(ABuiltIn, AExtra);
end;

function TAtlasWrapOrderService.WrapStack(const AStack, AChildren: TArray<string>;
    const AContainer: string): TArray<string>;
begin
  Result := TAtlasWrapOrder.WrapStack(AStack, AChildren, AContainer);
end;

function TAtlasWrapOrderService.UnwrapStack(const AStack, AChildren: TArray<string>;
    const AContainer: string): TArray<string>;
begin
  Result := TAtlasWrapOrder.UnwrapStack(AStack, AChildren, AContainer);
end;

function TAtlasWrapOrderService.ContainerTabOrder(const AChildTabs: TArray<Integer>): Integer;
begin
  Result := TAtlasWrapOrder.ContainerTabOrder(AChildTabs);
end;

procedure TAtlasWrapOrderService.TabbedChildren(const ANames: TArray<string>; const ATabs: TArray<Integer>;
    out ATabbedNames: TArray<string>; out ATabbedTabs: TArray<Integer>);
begin
  TAtlasWrapOrder.TabbedChildren(ANames, ATabs, ATabbedNames, ATabbedTabs);
end;

function TAtlasWrapOrderService.ReferenceText(const ASource: string; const ALines: TArray<Integer>;
    AMax: Integer): string;
begin
  Result := TAtlasWrapOrder.ReferenceText(ASource, ALines, AMax);
end;

end.
