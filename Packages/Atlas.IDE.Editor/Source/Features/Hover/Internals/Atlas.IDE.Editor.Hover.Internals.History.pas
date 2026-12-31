/// <summary>Verlauf im Hover-Tooltip: Kurzform, angeheftete Typen, Zurück und Pfadzeile.</summary>
/// <remarks>
/// Verlauf im Hover-Tooltip (#588): Der erste Inhalt ist die Kurzform. Ein Klick
/// auf einen Typ heftet den Tooltip an; seinen Inhalt holt der Aufrufer über den
/// Fundort im Hintergrund und hängt ihn mit FinishOpen an (der Hauptthread wartet
/// nie auf den Server). Zurück und Sprung auf einen Eintrag im Pfad kürzen den
/// Verlauf; höchstens zehn Schritte, die ältesten fallen weg. Ein Klick auf den
/// gerade angezeigten Typ erzeugt keinen neuen Eintrag. Stamp zählt jede Änderung
/// der Einträge: Eine Antwort, die nach Zurück, Sprung, neuem Tooltip oder einem
/// anderen Klick ankommt, verwirft FinishOpen.</remarks>
unit Atlas.IDE.Editor.Hover.Internals.History;

interface

uses
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Contract.Rules;

type
  TAtlasHoverHistory = class(TInterfacedObject, IAtlasHoverHistory)
  public const
    cMaxSteps = 10;
    /// <summary>Mehr Einträge zeigt die Pfadzeile nicht; davor steht "…".</summary>
    cMaxPathShown = 4;
  private
    FItems: TArray<TAtlasHoverData>;
    FPinned: Boolean;
    FStamp: Integer;
    /// <summary>Zählt Stamp weiter.</summary>
    procedure Changed;
    /// <inheritdoc/>
    function GetCurrent: TAtlasHoverData;
    /// <inheritdoc/>
    function GetCount: Integer;
    /// <summary>Lesezugriff für Items.</summary>
    function GetItem(AIndex: Integer): TAtlasHoverData;
    /// <inheritdoc/>
    function GetPinned: Boolean;
    /// <inheritdoc/>
    procedure SetPinned(AValue: Boolean);
    /// <inheritdoc/>
    function GetStamp: Integer;
  public
    /// <inheritdoc/>
    procedure Start(const AData: TAtlasHoverData);
    /// <inheritdoc/>
    procedure Clear;
    /// <summary>Klick auf den Typ ARef: None ohne Verlauf oder Fundort; Shown bei demselben Typ (angeheftet, kein
    /// neuer Eintrag); Fetch heftet an, der Aufrufer holt den Inhalt und ruft FinishOpen mit dem jetzigen
    /// Stamp.</summary>
    function BeginOpen(const ARef: TAtlasHoverTypeRef): TAtlasHoverOpenStep;
    /// <summary>Hängt den geholten Inhalt AData zu ARef an. False, wenn nichts gefunden wurde oder sich der Verlauf
    /// seit AStamp geändert hat.</summary>
    function FinishOpen(const ARef: TAtlasHoverTypeRef; const AData: TAtlasHoverData; AStamp: Integer): Boolean;
    /// <inheritdoc/>
    function Back: Boolean;
    /// <inheritdoc/>
    function JumpTo(AIndex: Integer): Boolean;
    /// <inheritdoc/>
    function CanGoBack: Boolean;
    /// <summary>Einträge der Pfadzeile, höchstens MaxPathShown; bei mehr zuerst "…" und die letzten.</summary>
    function Path: TArray<TAtlasHoverPathItem>;
    /// <inheritdoc/>
    property Current: TAtlasHoverData read GetCurrent;
    /// <inheritdoc/>
    property Count: Integer read GetCount;
    /// <summary>Eintrag AIndex, der älteste zuerst.</summary>
    property Items[AIndex: Integer]: TAtlasHoverData read GetItem;
    /// <inheritdoc/>
    property Pinned: Boolean read GetPinned write SetPinned;
    /// <inheritdoc/>
    property Stamp: Integer read GetStamp;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys;

{ TAtlasHoverHistory }

procedure TAtlasHoverHistory.Changed;
begin
  Inc(FStamp);
end;

function TAtlasHoverHistory.GetCurrent: TAtlasHoverData;
begin
  if Length(FItems) = 0 then
  begin
    Result := Default(TAtlasHoverData);
  end
  else
  begin
    Result := FItems[High(FItems)];
  end;
end;

function TAtlasHoverHistory.GetCount: Integer;
begin
  Result := Length(FItems);
end;

function TAtlasHoverHistory.GetItem(AIndex: Integer): TAtlasHoverData;
begin
  Result := FItems[AIndex];
end;

function TAtlasHoverHistory.GetPinned: Boolean;
begin
  Result := FPinned;
end;

procedure TAtlasHoverHistory.SetPinned(AValue: Boolean);
begin
  FPinned := AValue;
end;

function TAtlasHoverHistory.GetStamp: Integer;
begin
  Result := FStamp;
end;

procedure TAtlasHoverHistory.Start(const AData: TAtlasHoverData);
begin
  FItems := [AData];
  FPinned := False;
  Changed;
end;

procedure TAtlasHoverHistory.Clear;
begin
  FItems := nil;
  FPinned := False;
  Changed;
end;

/// <summary>Schlüssel für „derselbe Typ“: Datei und Position, ohne Fundort der Name.</summary>
function KeyOf(const ARef: TAtlasHoverTypeRef): string;
begin
  if ARef.HasLocation then
  begin
    Result := Format('%s|%d|%d', [TPathKeys.KeyOf(ARef.FileName), ARef.Line, ARef.Character]);
  end
  else
  begin
    Result := UpperCase(ARef.Name);
  end;
end;

function TAtlasHoverHistory.BeginOpen(const ARef: TAtlasHoverTypeRef): TAtlasHoverOpenStep;
begin
  if (Length(FItems) = 0) or not ARef.HasLocation then
  begin
    Exit(TAtlasHoverOpenStep.None);
  end;
  // Angeheftet, sobald geklickt: Der Tooltip bleibt stehen, solange der Inhalt unterwegs ist.
  FPinned := True;
  // Derselbe Typ wie angezeigt: kein neuer Eintrag.
  if KeyOf(ARef) = KeyOf(Current.Location) then
  begin
    Exit(TAtlasHoverOpenStep.Shown);
  end;
  Result := TAtlasHoverOpenStep.Fetch;
end;

function TAtlasHoverHistory.FinishOpen(const ARef: TAtlasHoverTypeRef; const AData: TAtlasHoverData;
  AStamp: Integer): Boolean;
var
  mData: TAtlasHoverData;
begin
  if (AStamp <> FStamp) or (Length(FItems) = 0) or not AData.Found then
  begin
    Exit(False);
  end;
  mData := AData;
  if mData.Location.Name = '' then
  begin
    mData.Location.Name := ARef.Name;
  end;
  FItems := FItems + [mData];
  if Length(FItems) > cMaxSteps then
  begin
    Delete(FItems, 0, Length(FItems) - cMaxSteps);
  end;
  FPinned := True;
  Changed;
  Result := True;
end;

function TAtlasHoverHistory.Back: Boolean;
begin
  Result := CanGoBack;
  if Result then
  begin
    SetLength(FItems, Length(FItems) - 1);
    Changed;
  end;
end;

function TAtlasHoverHistory.JumpTo(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex < Length(FItems));
  if Result then
  begin
    SetLength(FItems, AIndex + 1);
    Changed;
  end;
end;

function TAtlasHoverHistory.CanGoBack: Boolean;
begin
  Result := Length(FItems) > 1;
end;

function TAtlasHoverHistory.Path: TArray<TAtlasHoverPathItem>;
var
  mFirst, mIndex: Integer;
  mItem: TAtlasHoverPathItem;
begin
  Result := nil;
  mFirst := 0;
  if Length(FItems) > cMaxPathShown then
  begin
    mFirst := Length(FItems) - cMaxPathShown + 1;
    mItem.Index := -1;
    mItem.Caption := '…';
    Result := Result + [mItem];
  end;
  for mIndex := mFirst to High(FItems) do
  begin
    mItem.Index := mIndex;
    mItem.Caption := FItems[mIndex].Title;
    Result := Result + [mItem];
  end;
end;

end.
