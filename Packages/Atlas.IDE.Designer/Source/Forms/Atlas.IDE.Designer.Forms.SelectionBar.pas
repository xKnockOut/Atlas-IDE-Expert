/// <summary>Schnellleiste über einer Mehrfachauswahl im Designer, ohne VCL und Windows.</summary>
/// <remarks>
/// Schnellleiste über einer Mehrfachauswahl im Designer (#735), ohne VCL und
/// Windows:
/// - Knöpfe (TAtlasBarItem) mit Schlüsseln für designer.selectionBar.items;
///   ParseItems liest Auswahl und Reihenfolge, Unbekanntes fällt weg.
/// - Combine fasst die Werte einer Eigenschaft über alle markierten
///   Komponenten zusammen: gemeinsam, gemischt oder bei keiner vorhanden, mit
///   der Zahl der Komponenten, die sie haben („für 3 von 4“).
/// - Flag/SetFlag ergeben den Zustand eines Umschalters (an, aus, gemischt)
///   für einen Wert bzw. ein Element einer Menge (Font.Style, Anchors);
///   SetWith schaltet ein Element in einer Menge.
/// - NextFontSize: Schriftgröße in Punktschritten.
/// - Place: Lage der Leiste über (sonst unter) dem umschließenden Rechteck.
/// - Due: ob die Leiste jetzt stehen darf (Fokus, Modus, Verzögerung);
///   TAtlasBarTracking verfolgt dafür Namen und Grenzen der Auswahl.
/// - TAtlasBarItems: Eigenschaft, Typ, Element und Beschriftung je Knopf.
/// - TAtlasBarHistory: Schritte zum Rückgängigmachen je Formulardatei.</remarks>
unit Atlas.IDE.Designer.Forms.SelectionBar;

interface

uses
  System.Types,
  Atlas.IDE.Designer.Forms.Contract.SelectionBar;

type
  TAtlasSelectionBar = class(TInterfacedObject, IAtlasSelectionBar)
  public const
    cModeShortcut = 'shortcut';
    cMinFontSize = TAtlasSelectionBarConsts.cMinFontSize;
    cMaxFontSize = TAtlasSelectionBarConsts.cMaxFontSize;
  public
    /// <summary>Schlüssel des Knopfs in designer.selectionBar.items.</summary>
    class function KeyOf(AItem: TAtlasBarItem): string; static;
    /// <summary>Knopf zum Schlüssel; False bei Unbekanntem.</summary>
    class function TryItemOf(const AKey: string; out AItem: TAtlasBarItem): Boolean; static;
    /// <summary>Vorgabe für items: alle außer den optionalen (FitText).</summary>
    class function DefaultItems: string; static;
    /// <inheritdoc/>
    function ParseItems(const AText: string): TArray<TAtlasBarItem>;
    /// <inheritdoc/>
    function GroupOf(AItem: TAtlasBarItem): Integer;
    /// <inheritdoc/>
    function Combine(const AProps: TArray<TAtlasBarProp>): TAtlasBarValue;
    /// <summary>Umschalter: On, wenn alle mit der Eigenschaft AOn haben, Off, wenn keine, sonst Mixed.</summary>
    class function Flag(const AProps: TArray<TAtlasBarProp>; const AOn: string): TAtlasBarState; static;
    /// <summary>Wie Flag für ein Element einer Menge („[fsBold,fsItalic]“).</summary>
    class function SetFlag(const AProps: TArray<TAtlasBarProp>; const AElement: string): TAtlasBarState; static;
    /// <inheritdoc/>
    function SetHas(const ASet, AElement: string): Boolean;
    /// <inheritdoc/>
    function SetWith(const ASet, AElement: string; AOn: Boolean): string;
    /// <inheritdoc/>
    function Target(AState: TAtlasBarState): Boolean;
    /// <inheritdoc/>
    function NextFontSize(ASize, AStep: Integer): Integer;
    /// <inheritdoc/>
    function Place(const ASelection: TRect; const ASize: TSize; const AArea: TRect;
      AGap: Integer): TRect;
    /// <inheritdoc/>
    function IsShortcut(const AMode: string): Boolean;
    /// <inheritdoc/>
    function Due(AFocused, AShortcut, ARequested: Boolean; ANow, ASince: UInt64;
      ADelayMs: Integer): Boolean;
    /// <inheritdoc/>
    function TryFontSize(const AText: string; out ASize: Integer): Boolean;
    /// <inheritdoc/>
    function ColorChoices(const AUsed, AStandard: TArray<Integer>; out AUsedCount: Integer): TArray<Integer>;
  end;

  /// <summary>Feste Daten je Knopf: Eigenschaft (Pfad über RTTI), verlangter Typ, Element bzw. Wert und
  /// Beschriftung; Zustand des Knopfs aus den Werten der Auswahl.</summary>
  TAtlasBarItems = class(TInterfacedObject, IAtlasBarItems)
  public
    /// <inheritdoc/>
    function PathOf(AItem: TAtlasBarItem): string;
    /// <inheritdoc/>
    function PropTypeOf(AItem: TAtlasBarItem): string;
    /// <inheritdoc/>
    function ElementOf(AItem: TAtlasBarItem): string;
    /// <inheritdoc/>
    function TextOf(AItem: TAtlasBarItem): string;
    /// <inheritdoc/>
    function StateOf(AItem: TAtlasBarItem; const AProps: TArray<TAtlasBarProp>): TAtlasBarState;
    /// <inheritdoc/>
    function HintArgument(AItem: TAtlasBarItem; const AFirstName: string): string;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math;

const
  cItemKeys: array[TAtlasBarItem] of string = ('fontSmaller', 'fontSize', 'fontLarger', 'bold', 'italic',
    'fontColor', 'enabled', 'visible', 'parentFont', 'parentColor', 'anchorLeft', 'anchorTop', 'anchorRight',
    'anchorBottom', 'sameWidth', 'sameHeight', 'alignLeft', 'alignCenter', 'alignRight', 'transfer',
    'fitText');
  cItemGroups: array[TAtlasBarItem] of Integer = (0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2, 3, 3, 3, 4, 4);
  cItemPaths: array[TAtlasBarItem] of string = ('Font.Size', 'Font.Size', 'Font.Size', 'Font.Style', 'Font.Style',
    'Font.Color', 'Enabled', 'Visible', 'ParentFont', 'ParentColor', 'Anchors', 'Anchors', 'Anchors', 'Anchors',
    'Width', 'Height', 'Alignment', 'Alignment', 'Alignment', '', 'Width');
  cItemTypes: array[TAtlasBarItem] of string = ('', '', '', '', '', '', 'Boolean', 'Boolean', 'Boolean', 'Boolean',
    'TAnchors', 'TAnchors', 'TAnchors', 'TAnchors', '', '', 'TAlignment', 'TAlignment', 'TAlignment', '', '');
  cItemElements: array[TAtlasBarItem] of string = ('', '', '', 'fsBold', 'fsItalic', '', 'True', 'True', 'True',
    'True', 'akLeft', 'akTop', 'akRight', 'akBottom', '', '', 'taLeftJustify', 'taCenter', 'taRightJustify', '',
    '');
  cItemTexts: array[TAtlasBarItem] of string = ('A−', '–', 'A+', '', '', 'A', 'Enabled', 'Visible', 'ParentFont',
    'ParentColor', 'L', 'T', 'R', 'B', 'W=', 'H=', '◧', '◫', '◨', '⇉', 'Aa↔');

{ TAtlasBarValue }

{ TAtlasSelectionBar }

class function TAtlasSelectionBar.KeyOf(AItem: TAtlasBarItem): string;
begin
  Result := cItemKeys[AItem];
end;

class function TAtlasSelectionBar.TryItemOf(const AKey: string; out AItem: TAtlasBarItem): Boolean;
var
  mItem: TAtlasBarItem;
begin
  for mItem := Low(TAtlasBarItem) to High(TAtlasBarItem) do
  begin
    if SameText(cItemKeys[mItem], Trim(AKey)) then
    begin
      AItem := mItem;
      Exit(True);
    end;
  end;
  AItem := TAtlasBarItem.FontSmaller;
  Result := False;
end;

class function TAtlasSelectionBar.DefaultItems: string;
var
  mItem: TAtlasBarItem;
begin
  Result := '';
  for mItem := Low(TAtlasBarItem) to TAtlasBarItem.Transfer do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + cItemKeys[mItem];
  end;
end;

function TAtlasSelectionBar.ParseItems(const AText: string): TArray<TAtlasBarItem>;
var
  mPart: string;
  mItem, mSeen: TAtlasBarItem;
  mKnown: Boolean;
begin
  Result := nil;
  for mPart in AText.Split([',', ';', ' ']) do
  begin
    if not TryItemOf(mPart, mItem) then
    begin
      Continue;
    end;
    mKnown := False;
    for mSeen in Result do
    begin
      mKnown := mKnown or (mSeen = mItem);
    end;
    if not mKnown then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

function TAtlasSelectionBar.GroupOf(AItem: TAtlasBarItem): Integer;
begin
  Result := cItemGroups[AItem];
end;

function TAtlasSelectionBar.Combine(const AProps: TArray<TAtlasBarProp>): TAtlasBarValue;
var
  mProp: TAtlasBarProp;
begin
  Result.State := TAtlasBarState.None;
  Result.Value := '';
  Result.Count := 0;
  Result.Total := Length(AProps);
  for mProp in AProps do
  begin
    if not mProp.Present then
    begin
      Continue;
    end;
    Inc(Result.Count);
    if Result.Count = 1 then
    begin
      Result.State := TAtlasBarState.On;
      Result.Value := mProp.Value;
    end
    else if (Result.State = TAtlasBarState.On) and not SameText(Result.Value, mProp.Value) then
    begin
      Result.State := TAtlasBarState.Mixed;
      Result.Value := '';
    end;
  end;
end;

class function TAtlasSelectionBar.Flag(const AProps: TArray<TAtlasBarProp>; const AOn: string): TAtlasBarState;
var
  mProp: TAtlasBarProp;
  mOn, mOff: Integer;
begin
  mOn := 0;
  mOff := 0;
  for mProp in AProps do
  begin
    if mProp.Present and SameText(mProp.Value, AOn) then
    begin
      Inc(mOn);
    end
    else if mProp.Present then
    begin
      Inc(mOff);
    end;
  end;
  if mOn + mOff = 0 then
  begin
    Result := TAtlasBarState.None;
  end
  else if mOff = 0 then
  begin
    Result := TAtlasBarState.On;
  end
  else if mOn = 0 then
  begin
    Result := TAtlasBarState.Off;
  end
  else
  begin
    Result := TAtlasBarState.Mixed;
  end;
end;

function SetElements(const ASet: string): TArray<string>;
var
  mPart: string;
begin
  Result := nil;
  for mPart in ASet.Trim.TrimLeft(['[']).TrimRight([']']).Split([',']) do
  begin
    if Trim(mPart) <> '' then
    begin
      Result := Result + [Trim(mPart)];
    end;
  end;
end;

class function TAtlasSelectionBar.SetFlag(const AProps: TArray<TAtlasBarProp>;
  const AElement: string): TAtlasBarState;
var
  mFlags: TArray<TAtlasBarProp>;
  mIndex: Integer;
begin
  SetLength(mFlags, Length(AProps));
  for mIndex := 0 to High(AProps) do
  begin
    mFlags[mIndex] := AProps[mIndex];
    if AProps[mIndex].Present then
    begin
      mFlags[mIndex].Value := BoolToStr(MatchText(AElement, SetElements(AProps[mIndex].Value)), True);
    end;
  end;
  Result := Flag(mFlags, BoolToStr(True, True));
end;

function TAtlasSelectionBar.SetHas(const ASet, AElement: string): Boolean;
begin
  Result := MatchText(AElement, SetElements(ASet));
end;

function TAtlasSelectionBar.SetWith(const ASet, AElement: string; AOn: Boolean): string;
var
  mParts: TArray<string>;
  mPart: string;
  mFound: Boolean;
begin
  mParts := nil;
  mFound := False;
  for mPart in SetElements(ASet) do
  begin
    if not SameText(mPart, AElement) then
    begin
      mParts := mParts + [mPart];
    end
    else if AOn and not mFound then
    begin
      mParts := mParts + [mPart];
      mFound := True;
    end;
  end;
  if AOn and not mFound then
  begin
    mParts := mParts + [AElement];
  end;
  Result := '[' + string.Join(',', mParts) + ']';
end;

function TAtlasSelectionBar.Target(AState: TAtlasBarState): Boolean;
begin
  Result := AState <> TAtlasBarState.On;
end;

function TAtlasSelectionBar.NextFontSize(ASize, AStep: Integer): Integer;
begin
  Result := EnsureRange(Max(ASize, cMinFontSize) + AStep, cMinFontSize, cMaxFontSize);
end;

function TAtlasSelectionBar.Place(const ASelection: TRect; const ASize: TSize; const AArea: TRect;
  AGap: Integer): TRect;
var
  mLeft, mTop: Integer;
begin
  if (ASelection.Right <= AArea.Left) or (ASelection.Left >= AArea.Right) or
    (ASelection.Bottom <= AArea.Top) or (ASelection.Top >= AArea.Bottom) then
  begin
    Exit(Rect(0, 0, 0, 0));
  end;
  mLeft := EnsureRange(ASelection.Left, AArea.Left, Max(AArea.Left, AArea.Right - ASize.cx));
  mTop := ASelection.Top - AGap - ASize.cy;
  if mTop < AArea.Top then
  begin
    mTop := Min(ASelection.Bottom + AGap, Max(AArea.Top, AArea.Bottom - ASize.cy));
  end;
  Result := Rect(mLeft, mTop, mLeft + ASize.cx, mTop + ASize.cy);
end;

function TAtlasSelectionBar.IsShortcut(const AMode: string): Boolean;
begin
  Result := SameText(AMode, cModeShortcut);
end;

function TAtlasSelectionBar.Due(AFocused, AShortcut, ARequested: Boolean; ANow, ASince: UInt64;
  ADelayMs: Integer): Boolean;
begin
  if not AFocused then
  begin
    Exit(False);
  end;
  if AShortcut then
  begin
    Exit(ARequested);
  end;
  Result := (ANow < ASince) or (ANow - ASince >= UInt64(Max(ADelayMs, 0)));
end;

function TAtlasSelectionBar.TryFontSize(const AText: string; out ASize: Integer): Boolean;
begin
  Result := TryStrToInt(Trim(AText), ASize) and (ASize >= cMinFontSize) and (ASize <= cMaxFontSize);
end;

procedure AddColor(var AColors: TArray<Integer>; AColor: Integer);
var
  mOther: Integer;
begin
  for mOther in AColors do
  begin
    if mOther = AColor then
    begin
      Exit;
    end;
  end;
  SetLength(AColors, Length(AColors) + 1);
  AColors[High(AColors)] := AColor;
end;

function TAtlasSelectionBar.ColorChoices(const AUsed, AStandard: TArray<Integer>;
  out AUsedCount: Integer): TArray<Integer>;
var
  mColor: Integer;
begin
  Result := nil;
  for mColor in AUsed do
  begin
    AddColor(Result, mColor);
  end;
  AUsedCount := Length(Result);
  for mColor in AStandard do
  begin
    AddColor(Result, mColor);
  end;
end;

{ TAtlasBarItems }

function TAtlasBarItems.PathOf(AItem: TAtlasBarItem): string;
begin
  Result := cItemPaths[AItem];
end;

function TAtlasBarItems.PropTypeOf(AItem: TAtlasBarItem): string;
begin
  Result := cItemTypes[AItem];
end;

function TAtlasBarItems.ElementOf(AItem: TAtlasBarItem): string;
begin
  Result := cItemElements[AItem];
end;

function TAtlasBarItems.TextOf(AItem: TAtlasBarItem): string;
begin
  Result := cItemTexts[AItem];
end;

function TAtlasBarItems.StateOf(AItem: TAtlasBarItem; const AProps: TArray<TAtlasBarProp>): TAtlasBarState;
begin
  case AItem of
    TAtlasBarItem.Bold, TAtlasBarItem.Italic, TAtlasBarItem.AnchorLeft..TAtlasBarItem.AnchorBottom:
      Result := TAtlasSelectionBar.SetFlag(AProps, cItemElements[AItem]);
    TAtlasBarItem.Enabled..TAtlasBarItem.ParentColor, TAtlasBarItem.AlignLeft..TAtlasBarItem.AlignRight:
      Result := TAtlasSelectionBar.Flag(AProps, cItemElements[AItem]);
  else
    Result := TAtlasBarState.Off;
  end;
end;

function TAtlasBarItems.HintArgument(AItem: TAtlasBarItem; const AFirstName: string): string;
begin
  case AItem of
    TAtlasBarItem.Enabled..TAtlasBarItem.ParentColor:
      Result := cItemTexts[AItem];
    TAtlasBarItem.AnchorLeft..TAtlasBarItem.AnchorBottom:
      Result := cItemElements[AItem];
    TAtlasBarItem.SameWidth, TAtlasBarItem.SameHeight:
      Result := AFirstName;
  else
    Result := '';
  end;
end;

{ TAtlasBarChange }

end.
