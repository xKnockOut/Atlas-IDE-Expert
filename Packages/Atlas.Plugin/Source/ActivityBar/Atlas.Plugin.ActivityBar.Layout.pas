unit Atlas.Plugin.ActivityBar.Layout;

// Aktivitätsleisten (#3055), Belegung und Klickentscheidung ohne VCL und OTA:
// - ui.activityBar.items ist die Liste der Einträge, die der Nutzer gelegt hat, durch Komma getrennt, je Eintrag
//   „Kennung:Seite“ bzw. „Kennung:Seite:hidden“ (Seite left oder right). Die Reihenfolge in der Liste ist die
//   Reihenfolge in der Leiste. Parse liest nur gültige Einträge, jede Kennung einmal (ohne Groß-/Kleinschreibung,
//   der erste gilt); Format schreibt sie in dieser Form zurück.
// - Resolve legt die Einträge der Liste über die bekannten Einträge (Vorgabe-Seite und Reihenfolge der Beiträge):
//   zuerst die gelisteten in ihrer Reihenfolge, auch solche, deren Modul gerade fehlt (sie bleiben beim
//   Zurückschreiben erhalten), dahinter die übrigen bekannten nach Vorgabe (Reihenfolge, dann Kennung). Ein neues
//   Modul hängt seine Einträge so hinten an.
// - Verschieben, Ausblenden und Einblenden arbeiten auf der aufgelösten Liste und liefern sie ganz zurück; danach
//   steht jeder bekannte Eintrag in der Einstellung. MoveToSide hängt den Eintrag ans Ende der anderen Leiste,
//   MoveBy tauscht ihn mit dem sichtbaren Nachbarn derselben Leiste, MoveTo legt ihn beim Ziehen an eine Stelle
//   einer Leiste.
// - Click entscheidet, was ein Klick auf einen Eintrag tut (Modus Toggle bzw. Switch) und ob das Fenster auf der
//   Seite der Leiste andockt: Im Modus Toggle nur beim ersten Zeigen über die Leiste je Seite und Sitzung (DockKey),
//   danach bleibt es, wohin der Nutzer es zieht; im Modus Switch immer, weil alle Fenster einer Seite sich dort einen
//   Bereich teilen. SwitchExtras nennt beim Wechsel nach Switch die Fenster, die ausgehen.

interface

uses
  System.SysUtils,
  Atlas.Plugin.ActivityBar.Contract;

type
  /// <summary>Bekannter Eintrag: Kennung, Vorgabe-Seite und Reihenfolge (kleiner zuerst).</summary>
  TAtlasActivityEntry = record
    Id: string;
    Side: TAtlasActivitySide;
    Order: Integer;
    class function Create(const AId: string; ASide: TAtlasActivitySide; AOrder: Integer): TAtlasActivityEntry;
      static;
  end;

  TAtlasActivityEntries = TArray<TAtlasActivityEntry>;

  /// <summary>Lage eines Eintrags: Seite und ausgeblendet.</summary>
  TAtlasActivityPlacement = record
    Id: string;
    Side: TAtlasActivitySide;
    Hidden: Boolean;
    class function Create(const AId: string; ASide: TAtlasActivitySide; AHidden: Boolean): TAtlasActivityPlacement;
      static;
  end;

  TAtlasActivityPlacements = TArray<TAtlasActivityPlacement>;

  /// <summary>Ergebnis eines Klicks: zeigen (sonst ausblenden) und welche gezeigten Einträge dabei ausgehen.
  /// </summary>
  TAtlasActivityClick = record
    Show: Boolean;
    HideOthers: TArray<string>;
    /// <summary>Das Fenster nach dem Zeigen auf der Seite der Leiste andocken.</summary>
    Dock: Boolean;
  end;

  /// <summary>Über die Leiste schon angedockte Fenster einer Sitzung (Schlüssel aus TAtlasActivityLayout.DockKey).
  /// </summary>
  TAtlasActivityDockMemory = record
  private
    FKeys: TArray<string>;
  public
    function Has(const AKey: string): Boolean;
    procedure Add(const AKey: string);
  end;

  TAtlasActivityLayout = class
  public const
    cDelimiter = ',';
    cSeparator = ':';
    cLeft = 'left';
    cRight = 'right';
    cHidden = 'hidden';
    cToggle = 'toggle';
    cSwitch = 'switch';
    /// <summary>Höchste Zahl auf einer Plakette; darüber „99+“.</summary>
    cMaxBadge = 99;
  public
    class function SideText(ASide: TAtlasActivitySide): string; static;
    /// <summary>Gültige Einträge in Reihenfolge, jede Kennung einmal.</summary>
    class function Parse(const AText: string): TAtlasActivityPlacements; static;
    class function Format(const APlacements: TAtlasActivityPlacements): string; static;
    /// <summary>Format über Parse.</summary>
    class function Normalize(const AText: string): string; static;
    /// <summary>Gelistete Einträge in ihrer Reihenfolge, dahinter die übrigen bekannten nach Vorgabe.</summary>
    class function Resolve(const AEntries: TAtlasActivityEntries;
      const APlacements: TAtlasActivityPlacements): TAtlasActivityPlacements; static;
    /// <summary>Sichtbare bekannte Einträge der Leiste ASide in Reihenfolge.</summary>
    class function Visible(const AEntries: TAtlasActivityEntries; const APlacements: TAtlasActivityPlacements;
      ASide: TAtlasActivitySide): TArray<string>; static;
    /// <summary>Ausgeblendete bekannte Einträge in Reihenfolge.</summary>
    class function Hidden(const AEntries: TAtlasActivityEntries;
      const APlacements: TAtlasActivityPlacements): TArray<string>; static;
    /// <summary>Lage des bekannten Eintrags AId; False, wenn er nicht bekannt ist.</summary>
    class function Find(const AEntries: TAtlasActivityEntries; const APlacements: TAtlasActivityPlacements;
      const AId: string; out APlacement: TAtlasActivityPlacement): Boolean; static;
    /// <summary>AId sichtbar ans Ende der Leiste ASide.</summary>
    class function MoveToSide(const AEntries: TAtlasActivityEntries; const APlacements: TAtlasActivityPlacements;
      const AId: string; ASide: TAtlasActivitySide): TAtlasActivityPlacements; static;
    /// <summary>Lässt sich AId in seiner Leiste um ADelta (−1 hoch, +1 runter) verschieben?</summary>
    class function CanMove(const AEntries: TAtlasActivityEntries; const APlacements: TAtlasActivityPlacements;
      const AId: string; ADelta: Integer): Boolean; static;
    /// <summary>AId mit dem sichtbaren Nachbarn seiner Leiste tauschen; ohne Nachbarn unverändert.</summary>
    class function MoveBy(const AEntries: TAtlasActivityEntries; const APlacements: TAtlasActivityPlacements;
      const AId: string; ADelta: Integer): TAtlasActivityPlacements; static;
    /// <summary>AId sichtbar in die Leiste ASide vor die Stelle AIndex der dort gezeigten Einträge legen (Ziehen);
    /// AIndex zählt die Einträge, wie die Leiste sie vor dem Ziehen zeigt, samt AId selbst; ab ihrer Zahl ans Ende.
    /// </summary>
    class function MoveTo(const AEntries: TAtlasActivityEntries; const APlacements: TAtlasActivityPlacements;
      const AId: string; ASide: TAtlasActivitySide; AIndex: Integer): TAtlasActivityPlacements; static;
    /// <summary>AId aus- bzw. an seiner Stelle wieder einblenden.</summary>
    class function SetHidden(const AEntries: TAtlasActivityEntries; const APlacements: TAtlasActivityPlacements;
      const AId: string; AHidden: Boolean): TAtlasActivityPlacements; static;
    /// <summary>Klick auf AId (gezeigt: AShown); ADocked: auf dieser Seite schon einmal über die Leiste angedockt;
    /// AShownOnSide: gezeigte Einträge derselben Leiste.</summary>
    class function Click(AMode: TAtlasActivityMode; const AId: string; AShown, ADocked: Boolean;
      const AShownOnSide: TArray<string>): TAtlasActivityClick; static;
    /// <summary>Merkname „Kennung auf Seite“ für die schon angedockten Fenster einer Sitzung; nach einem Wechsel der
    /// Leiste ist er neu.</summary>
    class function DockKey(const AId: string; ASide: TAtlasActivitySide): string; static;
    /// <summary>Modus Switch: Von den gezeigten Einträgen einer Leiste bleibt der erste, die übrigen gehen aus.
    /// </summary>
    class function SwitchExtras(const AShownOnSide: TArray<string>): TArray<string>; static;
    /// <summary>ui.activityBar.mode lesen; Unbekanntes ist Toggle.</summary>
    class function ModeOf(const AText: string): TAtlasActivityMode; static;
    class function ModeText(AMode: TAtlasActivityMode): string; static;
    /// <summary>Text der Plakette: '' bei 0 oder weniger, bis 99 die Zahl, darüber „99+“.</summary>
    class function BadgeText(ACount: Integer): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults;

{ TAtlasActivityEntry }

class function TAtlasActivityEntry.Create(const AId: string; ASide: TAtlasActivitySide;
  AOrder: Integer): TAtlasActivityEntry;
begin
  Result.Id := AId;
  Result.Side := ASide;
  Result.Order := AOrder;
end;

{ TAtlasActivityPlacement }

class function TAtlasActivityPlacement.Create(const AId: string; ASide: TAtlasActivitySide;
  AHidden: Boolean): TAtlasActivityPlacement;
begin
  Result.Id := AId;
  Result.Side := ASide;
  Result.Hidden := AHidden;
end;

function IndexOfId(const APlacements: TAtlasActivityPlacements; const AId: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(APlacements) do
  begin
    if SameText(APlacements[mIndex].Id, AId) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function IsKnown(const AEntries: TAtlasActivityEntries; const AId: string): Boolean;
var
  mEntry: TAtlasActivityEntry;
begin
  for mEntry in AEntries do
  begin
    if SameText(mEntry.Id, AId) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Seite aus dem Text; False bei Unbekanntem.</summary>
function TryParseSide(const AText: string; out ASide: TAtlasActivitySide): Boolean;
begin
  Result := True;
  if SameText(AText, TAtlasActivityLayout.cLeft) then
  begin
    ASide := TAtlasActivitySide.Left;
  end
  else if SameText(AText, TAtlasActivityLayout.cRight) then
  begin
    ASide := TAtlasActivitySide.Right;
  end
  else
  begin
    ASide := TAtlasActivitySide.Left;
    Result := False;
  end;
end;

/// <summary>Ein Eintrag „Kennung:Seite[:hidden]“; False, wenn er nicht gültig ist.</summary>
function TryParseOne(const AText: string; out APlacement: TAtlasActivityPlacement): Boolean;
const
  /// <summary>Teile „Kennung:Seite“ bzw. „Kennung:Seite:hidden“.</summary>
  cShownParts = 2;
  cHiddenParts = 3;
var
  mParts: TArray<string>;
  mSide: TAtlasActivitySide;
begin
  APlacement := Default(TAtlasActivityPlacement);
  mParts := AText.Split([TAtlasActivityLayout.cSeparator]);
  Result := (Length(mParts) in [cShownParts, cHiddenParts]) and (Trim(mParts[0]) <> '') and
    TryParseSide(Trim(mParts[1]), mSide);
  if Result and (Length(mParts) = cHiddenParts) then
  begin
    Result := SameText(Trim(mParts[2]), TAtlasActivityLayout.cHidden);
  end;
  if Result then
  begin
    APlacement := TAtlasActivityPlacement.Create(Trim(mParts[0]), mSide, Length(mParts) = cHiddenParts);
  end;
end;

/// <summary>Bekannte Einträge, die in APlacements fehlen, nach Reihenfolge und Kennung.</summary>
function Missing(const AEntries: TAtlasActivityEntries;
  const APlacements: TAtlasActivityPlacements): TAtlasActivityEntries;
var
  mEntry: TAtlasActivityEntry;
  mList: TList<TAtlasActivityEntry>;
begin
  mList := TList<TAtlasActivityEntry>.Create;
  try
    for mEntry in AEntries do
    begin
      if (IndexOfId(APlacements, mEntry.Id) < 0) and (mEntry.Id <> '') then
      begin
        mList.Add(mEntry);
      end;
    end;
    // Nach Reihenfolge, bei Gleichstand nach Kennung: Sort ist nicht stabil.
    mList.Sort(TComparer<TAtlasActivityEntry>.Construct(
      function(const ALeft, ARight: TAtlasActivityEntry): Integer
      begin
        Result := ALeft.Order - ARight.Order;
        if Result = 0 then
        begin
          Result := CompareText(ALeft.Id, ARight.Id);
        end;
      end));
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

/// <summary>Indizes in AResolved der sichtbaren bekannten Einträge der Leiste ASide.</summary>
function VisibleIndexes(const AEntries: TAtlasActivityEntries; const AResolved: TAtlasActivityPlacements;
  ASide: TAtlasActivitySide): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(AResolved) do
  begin
    if (AResolved[mIndex].Side = ASide) and not AResolved[mIndex].Hidden and
      IsKnown(AEntries, AResolved[mIndex].Id) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

{ TAtlasActivityDockMemory }

function TAtlasActivityDockMemory.Has(const AKey: string): Boolean;
var
  mKey: string;
begin
  for mKey in FKeys do
  begin
    if mKey = AKey then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TAtlasActivityDockMemory.Add(const AKey: string);
begin
  if not Has(AKey) then
  begin
    FKeys := FKeys + [AKey];
  end;
end;

{ TAtlasActivityLayout }

class function TAtlasActivityLayout.SideText(ASide: TAtlasActivitySide): string;
begin
  if ASide = TAtlasActivitySide.Right then
  begin
    Result := cRight;
  end
  else
  begin
    Result := cLeft;
  end;
end;

class function TAtlasActivityLayout.Parse(const AText: string): TAtlasActivityPlacements;
var
  mPart: string;
  mPlacement: TAtlasActivityPlacement;
begin
  Result := nil;
  for mPart in AText.Split([cDelimiter]) do
  begin
    if TryParseOne(mPart, mPlacement) and (IndexOfId(Result, mPlacement.Id) < 0) then
    begin
      Result := Result + [mPlacement];
    end;
  end;
end;

class function TAtlasActivityLayout.Format(const APlacements: TAtlasActivityPlacements): string;
var
  mPlacement: TAtlasActivityPlacement;
  mParts: TArray<string>;
  mText: string;
begin
  mParts := nil;
  for mPlacement in APlacements do
  begin
    mText := mPlacement.Id + cSeparator + SideText(mPlacement.Side);
    if mPlacement.Hidden then
    begin
      mText := mText + cSeparator + cHidden;
    end;
    mParts := mParts + [mText];
  end;
  Result := string.Join(cDelimiter, mParts);
end;

class function TAtlasActivityLayout.Normalize(const AText: string): string;
begin
  Result := Format(Parse(AText));
end;

class function TAtlasActivityLayout.Resolve(const AEntries: TAtlasActivityEntries;
  const APlacements: TAtlasActivityPlacements): TAtlasActivityPlacements;
var
  mEntry: TAtlasActivityEntry;
  mPlacement: TAtlasActivityPlacement;
begin
  Result := nil;
  for mPlacement in APlacements do
  begin
    if (mPlacement.Id <> '') and (IndexOfId(Result, mPlacement.Id) < 0) then
    begin
      Result := Result + [mPlacement];
    end;
  end;
  for mEntry in Missing(AEntries, Result) do
  begin
    Result := Result + [TAtlasActivityPlacement.Create(mEntry.Id, mEntry.Side, False)];
  end;
end;

class function TAtlasActivityLayout.Visible(const AEntries: TAtlasActivityEntries;
  const APlacements: TAtlasActivityPlacements; ASide: TAtlasActivitySide): TArray<string>;
var
  mResolved: TAtlasActivityPlacements;
  mIndex: Integer;
begin
  Result := nil;
  mResolved := Resolve(AEntries, APlacements);
  for mIndex in VisibleIndexes(AEntries, mResolved, ASide) do
  begin
    Result := Result + [mResolved[mIndex].Id];
  end;
end;

class function TAtlasActivityLayout.Hidden(const AEntries: TAtlasActivityEntries;
  const APlacements: TAtlasActivityPlacements): TArray<string>;
var
  mPlacement: TAtlasActivityPlacement;
begin
  Result := nil;
  for mPlacement in Resolve(AEntries, APlacements) do
  begin
    if mPlacement.Hidden and IsKnown(AEntries, mPlacement.Id) then
    begin
      Result := Result + [mPlacement.Id];
    end;
  end;
end;

class function TAtlasActivityLayout.Find(const AEntries: TAtlasActivityEntries;
  const APlacements: TAtlasActivityPlacements; const AId: string; out APlacement: TAtlasActivityPlacement): Boolean;
var
  mResolved: TAtlasActivityPlacements;
  mIndex: Integer;
begin
  APlacement := Default(TAtlasActivityPlacement);
  Result := IsKnown(AEntries, AId);
  if not Result then
  begin
    Exit;
  end;
  mResolved := Resolve(AEntries, APlacements);
  mIndex := IndexOfId(mResolved, AId);
  APlacement := mResolved[mIndex];
end;

class function TAtlasActivityLayout.MoveToSide(const AEntries: TAtlasActivityEntries;
  const APlacements: TAtlasActivityPlacements; const AId: string; ASide: TAtlasActivitySide): TAtlasActivityPlacements;
var
  mIndex: Integer;
  mPlacement: TAtlasActivityPlacement;
begin
  Result := Resolve(AEntries, APlacements);
  mIndex := IndexOfId(Result, AId);
  if (mIndex < 0) or not IsKnown(AEntries, AId) then
  begin
    Exit;
  end;
  mPlacement := TAtlasActivityPlacement.Create(Result[mIndex].Id, ASide, False);
  Delete(Result, mIndex, 1);
  Result := Result + [mPlacement];
end;

class function TAtlasActivityLayout.CanMove(const AEntries: TAtlasActivityEntries;
  const APlacements: TAtlasActivityPlacements; const AId: string; ADelta: Integer): Boolean;
var
  mResolved: TAtlasActivityPlacements;
  mVisible: TArray<Integer>;
  mIndex, mPosition: Integer;
begin
  Result := False;
  mResolved := Resolve(AEntries, APlacements);
  mIndex := IndexOfId(mResolved, AId);
  if (mIndex < 0) or mResolved[mIndex].Hidden or not IsKnown(AEntries, AId) then
  begin
    Exit;
  end;
  mVisible := VisibleIndexes(AEntries, mResolved, mResolved[mIndex].Side);
  for mPosition := 0 to High(mVisible) do
  begin
    if mVisible[mPosition] = mIndex then
    begin
      Result := (mPosition + ADelta >= 0) and (mPosition + ADelta <= High(mVisible)) and (ADelta <> 0);
      Exit;
    end;
  end;
end;

class function TAtlasActivityLayout.MoveBy(const AEntries: TAtlasActivityEntries;
  const APlacements: TAtlasActivityPlacements; const AId: string; ADelta: Integer): TAtlasActivityPlacements;
var
  mVisible: TArray<Integer>;
  mIndex, mPosition, mOther: Integer;
  mSwap: TAtlasActivityPlacement;
begin
  Result := Resolve(AEntries, APlacements);
  if not CanMove(AEntries, APlacements, AId, ADelta) then
  begin
    Exit;
  end;
  mIndex := IndexOfId(Result, AId);
  mVisible := VisibleIndexes(AEntries, Result, Result[mIndex].Side);
  mOther := -1;
  for mPosition := 0 to High(mVisible) do
  begin
    if mVisible[mPosition] = mIndex then
    begin
      mOther := mVisible[mPosition + ADelta];
    end;
  end;
  mSwap := Result[mIndex];
  Result[mIndex] := Result[mOther];
  Result[mOther] := mSwap;
end;

class function TAtlasActivityLayout.MoveTo(const AEntries: TAtlasActivityEntries;
  const APlacements: TAtlasActivityPlacements; const AId: string; ASide: TAtlasActivitySide;
  AIndex: Integer): TAtlasActivityPlacements;
var
  mVisible: TArray<Integer>;
  mIndex, mPosition, mTarget: Integer;
  mPlacement: TAtlasActivityPlacement;
begin
  Result := Resolve(AEntries, APlacements);
  mIndex := IndexOfId(Result, AId);
  if (mIndex < 0) or not IsKnown(AEntries, AId) then
  begin
    Exit;
  end;
  // Stelle ohne den gezogenen Eintrag: Lag er in derselben Leiste darüber, rückt alles darunter eins nach oben.
  mVisible := VisibleIndexes(AEntries, Result, ASide);
  for mPosition := 0 to High(mVisible) do
  begin
    if (mVisible[mPosition] = mIndex) and (mPosition < AIndex) then
    begin
      Dec(AIndex);
    end;
  end;
  mPlacement := TAtlasActivityPlacement.Create(Result[mIndex].Id, ASide, False);
  Delete(Result, mIndex, 1);
  mVisible := VisibleIndexes(AEntries, Result, ASide);
  if AIndex < 0 then
  begin
    AIndex := 0;
  end;
  if AIndex <= High(mVisible) then
  begin
    mTarget := mVisible[AIndex];
  end
  else if mVisible <> nil then
  begin
    mTarget := mVisible[High(mVisible)] + 1;
  end
  else
  begin
    mTarget := Length(Result);
  end;
  Insert(mPlacement, Result, mTarget);
end;

class function TAtlasActivityLayout.SetHidden(const AEntries: TAtlasActivityEntries;
  const APlacements: TAtlasActivityPlacements; const AId: string; AHidden: Boolean): TAtlasActivityPlacements;
var
  mIndex: Integer;
begin
  Result := Resolve(AEntries, APlacements);
  mIndex := IndexOfId(Result, AId);
  if (mIndex >= 0) and IsKnown(AEntries, AId) then
  begin
    Result[mIndex].Hidden := AHidden;
  end;
end;

class function TAtlasActivityLayout.Click(AMode: TAtlasActivityMode; const AId: string; AShown, ADocked: Boolean;
  const AShownOnSide: TArray<string>): TAtlasActivityClick;
var
  mId: string;
begin
  Result := Default(TAtlasActivityClick);
  Result.Show := not AShown;
  Result.Dock := Result.Show and ((AMode = TAtlasActivityMode.Switch) or not ADocked);
  if not Result.Show or (AMode <> TAtlasActivityMode.Switch) then
  begin
    Exit;
  end;
  for mId in AShownOnSide do
  begin
    if not SameText(mId, AId) then
    begin
      Result.HideOthers := Result.HideOthers + [mId];
    end;
  end;
end;

class function TAtlasActivityLayout.DockKey(const AId: string; ASide: TAtlasActivitySide): string;
begin
  Result := LowerCase(AId) + cSeparator + SideText(ASide);
end;

class function TAtlasActivityLayout.SwitchExtras(const AShownOnSide: TArray<string>): TArray<string>;
begin
  Result := nil;
  if Length(AShownOnSide) > 1 then
  begin
    Result := Copy(AShownOnSide, 1, Length(AShownOnSide) - 1);
  end;
end;

class function TAtlasActivityLayout.ModeOf(const AText: string): TAtlasActivityMode;
begin
  if SameText(Trim(AText), cSwitch) then
  begin
    Result := TAtlasActivityMode.Switch;
  end
  else
  begin
    Result := TAtlasActivityMode.Toggle;
  end;
end;

class function TAtlasActivityLayout.ModeText(AMode: TAtlasActivityMode): string;
begin
  if AMode = TAtlasActivityMode.Switch then
  begin
    Result := cSwitch;
  end
  else
  begin
    Result := cToggle;
  end;
end;

class function TAtlasActivityLayout.BadgeText(ACount: Integer): string;
begin
  if ACount <= 0 then
  begin
    Result := '';
  end
  else if ACount > cMaxBadge then
  begin
    Result := IntToStr(cMaxBadge) + '+';
  end
  else
  begin
    Result := IntToStr(ACount);
  end;
end;

end.
