/// <summary>Tabelle „Eigene Kacheln“ der Optionsseite ohne VCL: Zeilen, Auswahl und was die Knöpfe tun.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807). Zuerst die persönlichen Kacheln in ihrer Reihenfolge, dahinter die
/// der .atlas.
/// - Kacheln der .atlas ändert die Optionsseite nie: Sie lassen sich nur ausblenden (Liste Hidden) und kopieren;
///   die Kopie ist persönlich.
/// - Ohne Änderung liefert PersonalJson den gelesenen Text unverändert, sonst schreibt TAtlasOwnTiles.Rewrite die
///   Änderung hinein. Einträge und Felder, die diese Fassung von Atlas nicht kennt, bleiben so erhalten.
/// - Ist der gelesene Text kein JSON-Array (Handbearbeitung), gibt es keine persönlichen Zeilen und keine neuen: Sie
///   zu speichern, ginge nur auf Kosten der bisherigen.
/// - Höchstens TAtlasOwnTiles.cMaxTiles persönliche Kacheln; so viele zeigt die Seite.</remarks>
unit Atlas.IDE.Welcome.Page.OwnTileTable;

{$SCOPEDENUMS ON}

interface

uses
  Atlas.Plugin.OwnTiles.Contract;

type
  /// <summary>Was die Tabelle gerade einschränkt: nichts, gespeicherte Kacheln nicht lesbar (kein JSON-Array), mehr
  /// eingeschaltete Kacheln als die Seite zeigt, keine weitere persönliche Kachel möglich, gewählte Kachel aus der
  /// .atlas.</summary>
  TAtlasOwnTileNote = (None, Unreadable, TooManyShown, Full, Team);

  /// <summary>Zeilen der Tabelle, Auswahl und Änderungen.</summary>
  TAtlasOwnTileTable = class
  private
    FPersonal: TArray<TAtlasOwnTile>;
    FTeam: TArray<TAtlasOwnTile>;
    FHidden: string;
    /// <summary>Gelesener Text der persönlichen Kacheln; gilt, solange sie noch denen in FLoaded gleichen.</summary>
    FStored: string;
    /// <summary>Persönliche Kacheln nach dem Lesen, wie ToJson sie schreibt.</summary>
    FLoaded: string;
    /// <summary>FStored ist kein JSON-Array.</summary>
    FUnreadable: Boolean;
    FSelected: Integer;
    /// <summary>Lesezugriff von PersonalJson: ohne Änderung der gelesene Text.</summary>
    function GetPersonalJson: string;
    /// <summary>Lesezugriff von Rows.</summary>
    function GetRows: TArray<TAtlasOwnTile>;
    /// <summary>Schreibzugriff von Selected: begrenzt auf die vorhandenen Zeilen, mit Zeilen nie ohne Auswahl.
    /// </summary>
    procedure SetSelected(AValue: Integer);
    /// <summary>ATile an Stelle AIndex der persönlichen Kacheln einfügen und wählen.</summary>
    procedure InsertAt(AIndex: Integer; const ATile: TAtlasOwnTile);
    /// <summary>Gewählte Zeile; False ohne Auswahl.</summary>
    function TrySelected(out ATile: TAtlasOwnTile): Boolean;
  public
    /// <summary>Zeilen aus den JSON-Texten APersonal (Einstellungen) und ATeam (.atlas) und der Liste AHidden der
    /// ausgeblendeten Kacheln der .atlas; gewählt ist danach die erste Zeile.</summary>
    procedure Load(const APersonal, ATeam, AHidden: string);
    /// <summary>Vorgabe für eine neue persönliche Kachel; in der Tabelle steht sie erst nach Add.</summary>
    class function NewTile(AKind: TAtlasOwnTileKind; const ATitle: string): TAtlasOwnTile; static;
    /// <summary>ATile hinter die persönlichen Kacheln stellen und wählen; False, wenn keine mehr hineinpasst.
    /// </summary>
    function Add(const ATile: TAtlasOwnTile): Boolean;
    /// <summary>Persönliche Kopie der gewählten Zeile mit dem Titel ATitle: hinter dem Original, bei einer Kachel
    /// der .atlas hinter den persönlichen. False ohne Auswahl oder wenn keine mehr hineinpasst.</summary>
    function Duplicate(const ATitle: string): Boolean;
    /// <summary>Angaben der gewählten persönlichen Kachel durch ATile ersetzen; Kennung und Herkunft bleiben.
    /// </summary>
    procedure Replace(const ATile: TAtlasOwnTile);
    /// <summary>Gewählte persönliche Kachel entfernen; gewählt ist danach die nächste Zeile.</summary>
    procedure Remove;
    /// <summary>Gewählte persönliche Kachel um ADelta Zeilen verschieben (-1 nach oben, 1 nach unten).</summary>
    procedure MoveBy(ADelta: Integer);
    /// <summary>Geht MoveBy(ADelta)?</summary>
    function CanMove(ADelta: Integer): Boolean;
    /// <summary>Passt noch eine persönliche Kachel hinein, und lässt sich der gespeicherte Text ergänzen?</summary>
    function CanAdd: Boolean;
    /// <summary>Ist die gewählte Zeile persönlich, also änderbar?</summary>
    function Editable: Boolean;
    /// <summary>Zeigt die Seite Zeile AIndex, soweit es an ihr liegt (ohne die Höchstzahl)?</summary>
    function IsShown(AIndex: Integer): Boolean;
    /// <summary>Zeile AIndex zeigen oder nicht. Eine in der .atlas abgeschaltete Kachel bleibt aus.</summary>
    procedure Show(AIndex: Integer; AShow: Boolean);
    /// <summary>Ist die Kachel mit der Kennung AId auf der Seite eingeblendet? Wie TAtlasOwnTileSettings.IsOn: True
    /// auch für unbekannte; eine der .atlas zählt nach der Liste Hidden, auch wenn die Datei sie abschaltet.</summary>
    function IsTileOn(const AId: string): Boolean;
    /// <summary>Kachel AId ein- oder ausblenden, wie TAtlasOwnTileSettings.WithShown. Eine der .atlas muss dazu nicht
    /// in der Tabelle stehen: Layouts gelten für alle Projekte.</summary>
    procedure SwitchTile(const AId: string; AOn: Boolean);
    /// <summary>Was die Tabelle gerade einschränkt; das Wichtigere zuerst.</summary>
    function Note: TAtlasOwnTileNote;
    /// <summary>Alle Zeilen, die persönlichen zuerst.</summary>
    property Rows: TArray<TAtlasOwnTile> read GetRows;
    /// <summary>Gewählte Zeile, -1 ohne Zeilen.</summary>
    property Selected: Integer read FSelected write SetSelected;
    /// <summary>Persönliche Kacheln für die Einstellungen.</summary>
    property PersonalJson: string read GetPersonalJson;
    /// <summary>Ausgeblendete Kacheln der .atlas für die Einstellungen.</summary>
    property Hidden: string read FHidden;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.SysUtils,
  Atlas.Plugin.OwnTiles.Store;

{ TAtlasOwnTileTable }

procedure TAtlasOwnTileTable.Load(const APersonal, ATeam, AHidden: string);
begin
  FStored := APersonal;
  FHidden := AHidden;
  FUnreadable := not TAtlasOwnTiles.IsReadable(APersonal);
  FPersonal := TAtlasOwnTiles.Read(APersonal, TAtlasOwnTileSource.Personal);
  FLoaded := TAtlasOwnTiles.ToJson(FPersonal);
  FTeam := TAtlasOwnTiles.Read(ATeam, TAtlasOwnTileSource.Team);
  SetSelected(0);
end;

class function TAtlasOwnTileTable.NewTile(AKind: TAtlasOwnTileKind; const ATitle: string): TAtlasOwnTile;
begin
  Result := Default(TAtlasOwnTile);
  Result.Id := TAtlasOwnTiles.NewId;
  Result.Title := ATitle;
  Result.Kind := AKind;
  Result.Enabled := True;
  Result.Source := TAtlasOwnTileSource.Personal;
  Result.Rows := TAtlasOwnTiles.cDefaultRows;
  Result.RefreshMinutes := TAtlasOwnTiles.cDefaultRefreshMinutes;
end;

function TAtlasOwnTileTable.GetRows: TArray<TAtlasOwnTile>;
begin
  Result := FPersonal + FTeam;
end;

function TAtlasOwnTileTable.GetPersonalJson: string;
begin
  Result := FStored;
  if TAtlasOwnTiles.ToJson(FPersonal) <> FLoaded then
  begin
    Result := TAtlasOwnTiles.Rewrite(FStored, FPersonal);
  end;
end;

procedure TAtlasOwnTileTable.SetSelected(AValue: Integer);
begin
  FSelected := EnsureRange(AValue, -1, Integer(Length(FPersonal) + Length(FTeam)) - 1);
  if (FSelected < 0) and (Length(FPersonal) + Length(FTeam) > 0) then
  begin
    FSelected := 0;
  end;
end;

function TAtlasOwnTileTable.TrySelected(out ATile: TAtlasOwnTile): Boolean;
begin
  ATile := Default(TAtlasOwnTile);
  Result := FSelected >= 0;
  if Result then
  begin
    ATile := GetRows[FSelected];
  end;
end;

procedure TAtlasOwnTileTable.InsertAt(AIndex: Integer; const ATile: TAtlasOwnTile);
begin
  Insert(ATile, FPersonal, AIndex);
  SetSelected(AIndex);
end;

function TAtlasOwnTileTable.CanAdd: Boolean;
begin
  Result := (not FUnreadable) and (Length(FPersonal) < TAtlasOwnTiles.cMaxTiles);
end;

function TAtlasOwnTileTable.Add(const ATile: TAtlasOwnTile): Boolean;
var
  mTile: TAtlasOwnTile;
begin
  Result := CanAdd;
  if Result then
  begin
    mTile := ATile;
    mTile.Source := TAtlasOwnTileSource.Personal;
    InsertAt(Length(FPersonal), mTile);
  end;
end;

function TAtlasOwnTileTable.Duplicate(const ATitle: string): Boolean;
var
  mTile: TAtlasOwnTile;
begin
  Result := CanAdd and TrySelected(mTile);
  if Result then
  begin
    mTile.Id := TAtlasOwnTiles.NewId;
    mTile.Source := TAtlasOwnTileSource.Personal;
    mTile.Title := ATitle;
    mTile.Enabled := True;
    // Eigenes Array: Eine Record-Zuweisung teilt es mit dem Original.
    mTile.Links := Copy(mTile.Links);
    InsertAt(Min(FSelected + 1, Integer(Length(FPersonal))), mTile);
  end;
end;

procedure TAtlasOwnTileTable.Replace(const ATile: TAtlasOwnTile);
var
  mId: string;
begin
  if Editable then
  begin
    mId := FPersonal[FSelected].Id;
    FPersonal[FSelected] := ATile;
    FPersonal[FSelected].Id := mId;
    FPersonal[FSelected].Source := TAtlasOwnTileSource.Personal;
  end;
end;

procedure TAtlasOwnTileTable.Remove;
begin
  if Editable then
  begin
    Delete(FPersonal, FSelected, 1);
    SetSelected(FSelected);
  end;
end;

function TAtlasOwnTileTable.CanMove(ADelta: Integer): Boolean;
begin
  Result := Editable and InRange(FSelected + ADelta, 0, Integer(Length(FPersonal)) - 1);
end;

procedure TAtlasOwnTileTable.MoveBy(ADelta: Integer);
var
  mTile: TAtlasOwnTile;
begin
  if CanMove(ADelta) then
  begin
    mTile := FPersonal[FSelected];
    Delete(FPersonal, FSelected, 1);
    InsertAt(FSelected + ADelta, mTile);
  end;
end;

function TAtlasOwnTileTable.Editable: Boolean;
begin
  Result := InRange(FSelected, 0, Integer(Length(FPersonal)) - 1);
end;

function TAtlasOwnTileTable.IsShown(AIndex: Integer): Boolean;
var
  mTile: TAtlasOwnTile;
begin
  mTile := GetRows[AIndex];
  Result := mTile.Enabled;
  if mTile.Source = TAtlasOwnTileSource.Team then
  begin
    Result := Result and (not TAtlasOwnTiles.IsHidden(FHidden, TAtlasOwnTiles.TileId(mTile)));
  end;
end;

procedure TAtlasOwnTileTable.Show(AIndex: Integer; AShow: Boolean);
var
  mTile: TAtlasOwnTile;
begin
  if IsShown(AIndex) = AShow then
  begin
    Exit;
  end;
  mTile := GetRows[AIndex];
  if mTile.Source = TAtlasOwnTileSource.Personal then
  begin
    FPersonal[AIndex].Enabled := AShow;
  end
  else if mTile.Enabled then
  begin
    FHidden := TAtlasOwnTiles.WithHidden(FHidden, TAtlasOwnTiles.TileId(mTile), not AShow);
  end;
end;

function TAtlasOwnTileTable.IsTileOn(const AId: string): Boolean;
var
  mTile: TAtlasOwnTile;
begin
  Result := True;
  if StartsText(TAtlasOwnTiles.cTeamPrefix, AId) then
  begin
    Result := not TAtlasOwnTiles.IsHidden(FHidden, AId);
  end
  else
  begin
    for mTile in FPersonal do
    begin
      if SameText(TAtlasOwnTiles.TileId(mTile), AId) then
      begin
        Result := mTile.Enabled;
      end;
    end;
  end;
end;

procedure TAtlasOwnTileTable.SwitchTile(const AId: string; AOn: Boolean);
var
  mIndex: Integer;
begin
  if StartsText(TAtlasOwnTiles.cTeamPrefix, AId) then
  begin
    FHidden := TAtlasOwnTiles.WithHidden(FHidden, AId, not AOn);
  end
  else
  begin
    for mIndex := 0 to High(FPersonal) do
    begin
      if SameText(TAtlasOwnTiles.TileId(FPersonal[mIndex]), AId) then
      begin
        FPersonal[mIndex].Enabled := AOn;
      end;
    end;
  end;
end;

function TAtlasOwnTileTable.Note: TAtlasOwnTileNote;
var
  mIndex, mShown: Integer;
begin
  mShown := 0;
  for mIndex := 0 to Integer(Length(FPersonal) + Length(FTeam)) - 1 do
  begin
    if IsShown(mIndex) then
    begin
      Inc(mShown);
    end;
  end;
  Result := TAtlasOwnTileNote.None;
  if FUnreadable then
  begin
    Result := TAtlasOwnTileNote.Unreadable;
  end
  else if mShown > TAtlasOwnTiles.cMaxTiles then
  begin
    Result := TAtlasOwnTileNote.TooManyShown;
  end
  else if not CanAdd then
  begin
    Result := TAtlasOwnTileNote.Full;
  end
  else if (FSelected >= 0) and (not Editable) then
  begin
    Result := TAtlasOwnTileNote.Team;
  end;
end;

end.
