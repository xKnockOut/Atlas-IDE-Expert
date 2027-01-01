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
unit Atlas.IDE.Welcome.Page.Providers.OwnTileTable;

interface

uses
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.IDE.Welcome.Page.Contract.SettingsPage;

type
  /// <summary>Zeilen der Tabelle, Auswahl und Änderungen.</summary>
  TAtlasOwnTileTable = class(TInterfacedObject, IAtlasOwnTileTable)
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
    /// <summary>ATile an Stelle AIndex der persönlichen Kacheln einfügen und wählen.</summary>
    procedure InsertAt(AIndex: Integer; const ATile: TAtlasOwnTile);
    /// <summary>Gewählte Zeile; False ohne Auswahl.</summary>
    function TrySelected(out ATile: TAtlasOwnTile): Boolean;
  public
    { IAtlasOwnTileTable }
    /// <inheritdoc/>
    function GetRows: TArray<TAtlasOwnTile>;
    /// <inheritdoc/>
    function GetSelected: Integer;
    /// <inheritdoc/>
    procedure SetSelected(AValue: Integer);
    /// <inheritdoc/>
    function GetPersonalJson: string;
    /// <inheritdoc/>
    function GetHidden: string;
    /// <inheritdoc/>
    procedure Load(const APersonal, ATeam, AHidden: string);
    /// <inheritdoc/>
    function NewTile(AKind: TAtlasOwnTileKind; const ATitle: string): TAtlasOwnTile;
    /// <inheritdoc/>
    function Add(const ATile: TAtlasOwnTile): Boolean;
    /// <inheritdoc/>
    function Duplicate(const ATitle: string): Boolean;
    /// <inheritdoc/>
    procedure Replace(const ATile: TAtlasOwnTile);
    /// <inheritdoc/>
    procedure Remove;
    /// <inheritdoc/>
    procedure MoveBy(ADelta: Integer);
    /// <inheritdoc/>
    function CanMove(ADelta: Integer): Boolean;
    /// <inheritdoc/>
    function CanAdd: Boolean;
    /// <inheritdoc/>
    function Editable: Boolean;
    /// <inheritdoc/>
    function IsShown(AIndex: Integer): Boolean;
    /// <inheritdoc/>
    procedure Show(AIndex: Integer; AShow: Boolean);
    /// <inheritdoc/>
    function IsTileOn(const AId: string): Boolean;
    /// <inheritdoc/>
    procedure SwitchTile(const AId: string; AOn: Boolean);
    /// <inheritdoc/>
    function Note: TAtlasOwnTileNote;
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

function TAtlasOwnTileTable.NewTile(AKind: TAtlasOwnTileKind; const ATitle: string): TAtlasOwnTile;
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

function TAtlasOwnTileTable.GetHidden: string;
begin
  Result := FHidden;
end;

function TAtlasOwnTileTable.GetSelected: Integer;
begin
  Result := FSelected;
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
