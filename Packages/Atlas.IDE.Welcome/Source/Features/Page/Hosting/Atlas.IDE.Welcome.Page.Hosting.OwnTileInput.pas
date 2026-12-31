/// <summary>Eingaben des Dialogs „Kachel bearbeiten“ ohne VCL: was fehlt, Angaben für die Ablage, Knopfliste.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807). „OK“ ist erst frei, wenn TAtlasOwnTileInput.Missing nichts mehr
/// nennt. Ziele der Knöpfe sind nur Webadressen mit http(s) und Atlas-Befehle: Atlas startet über eine Kachel nie
/// ein Programm.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTileInput;

{$SCOPEDENUMS ON}

interface

uses
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.Plugin.OwnTiles.Contract;

type
  /// <summary>Was für „OK“ noch fehlt oder nicht stimmt; None = nichts.</summary>
  TAtlasOwnTileMissing = (None, Title, Query, Rows, Text, Links);

  /// <summary>Prüft die Angaben einer Kachel und bereitet sie für die Ablage auf.</summary>
  TAtlasOwnTileInput = class
  public
    /// <summary>Die erste Angabe von ATile, die fehlt oder nicht stimmt, in der Reihenfolge des Dialogs.</summary>
    class function Missing(const ATile: TAtlasOwnTile): TAtlasOwnTileMissing; static;
    /// <summary>Hinweis zu AMissing; '' bei None.</summary>
    class function Hint(AMissing: TAtlasOwnTileMissing): string; static;
    /// <summary>ATile für den Dialog: Zeilen und Takt mit den Vorgaben, wenn die Kachel keine hat. Sie gelten, sobald
    /// der Benutzer eine Abfrage daraus macht. Der Titel ist leer, wenn die Kachel wie ihre Abfrage heißt.</summary>
    class function ForDialog(const ATile: TAtlasOwnTile): TAtlasOwnTile; static;
    /// <summary>ATile für die Ablage: Titel ohne Leerraum am Rand (bei einer Abfrage ersatzweise deren Name), Text
    /// mit #10 und nur die Angaben der gewählten Art.</summary>
    class function Clean(const ATile: TAtlasOwnTile): TAtlasOwnTile; static;
    /// <summary>Auswahl für „Aktualisieren alle“ in Minuten, aufsteigend; ACurrent ist immer dabei.</summary>
    class function RefreshMinutes(ACurrent: Integer): TArray<Integer>; static;
  end;

  /// <summary>Knöpfe einer Links-Kachel mit Auswahl.</summary>
  TAtlasOwnTileLinkList = class
  private
    FLinks: TArray<TAtlasOwnTileLink>;
    FCommands: TArray<TAtlasOwnTileCommand>;
    FSelected: Integer;
    /// <summary>Schreibzugriff von Selected; begrenzt auf die vorhandenen Knöpfe.</summary>
    procedure SetSelected(AValue: Integer);
    /// <summary>ALink anhängen und wählen.</summary>
    procedure Add(const ALink: TAtlasOwnTileLink);
  public
    /// <summary>Liste mit den Knöpfen ALinks; ACommands sind die Befehle zur Auswahl.</summary>
    constructor Create(const ALinks: TArray<TAtlasOwnTileLink>; const ACommands: TArray<TAtlasOwnTileCommand>);
    /// <summary>Beschriftung des Befehls AId; '', wenn es ihn gerade nicht gibt.</summary>
    function CommandCaption(const AId: string): string;
    /// <summary>Weblink anhängen; False, wenn AAddress keine Webadresse mit http(s) ist.</summary>
    function AddUrl(const ACaption, AAddress: string): Boolean;
    /// <summary>Befehl ACommand (Index in der Auswahl) anhängen; außerhalb der Auswahl nichts.</summary>
    procedure AddCommand(ACommand: Integer);
    /// <summary>Gewählten Knopf ändern; bei einem Befehl nur die Beschriftung. False ohne Auswahl oder ohne
    /// gültige Webadresse.</summary>
    function Change(const ACaption, AAddress: string): Boolean;
    /// <summary>Gewählten Knopf entfernen; gewählt ist danach der nächste.</summary>
    procedure Remove;
    /// <summary>Beschriftung des Knopfs AIndex, ohne eigene die Adresse bzw. der Befehl.</summary>
    function Caption(AIndex: Integer): string;
    /// <summary>Ziel des Knopfs AIndex zum Lesen.</summary>
    function Target(AIndex: Integer): string;
    /// <summary>Die Knöpfe in ihrer Reihenfolge.</summary>
    property Links: TArray<TAtlasOwnTileLink> read FLinks;
    /// <summary>Gewählter Knopf, -1 ohne.</summary>
    property Selected: Integer read FSelected write SetSelected;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileTexts,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.Text.WebAddress;

const
  /// <summary>Angebotene Abstände in Minuten.</summary>
  cRefreshMinutes: array[0..5] of Integer = (5, 10, 15, 30, 60, 240);

{ TAtlasOwnTileInput }

class function TAtlasOwnTileInput.Missing(const ATile: TAtlasOwnTile): TAtlasOwnTileMissing;
begin
  Result := TAtlasOwnTileMissing.None;
  if (Trim(ATile.Title) = '') and (ATile.Kind <> TAtlasOwnTileKind.Query) then
  begin
    Exit(TAtlasOwnTileMissing.Title);
  end;
  case ATile.Kind of
    TAtlasOwnTileKind.Query:
      if ATile.Query = '' then
      begin
        Result := TAtlasOwnTileMissing.Query;
      end
      else if not InRange(ATile.Rows, TAtlasOwnTiles.cMinRows, TAtlasOwnTiles.cMaxRows) then
      begin
        Result := TAtlasOwnTileMissing.Rows;
      end;
    TAtlasOwnTileKind.Note:
      if Trim(ATile.Text) = '' then
      begin
        Result := TAtlasOwnTileMissing.Text;
      end;
    TAtlasOwnTileKind.Links:
      if Length(ATile.Links) = 0 then
      begin
        Result := TAtlasOwnTileMissing.Links;
      end;
    TAtlasOwnTileKind.Numbers:
      // Zahlen brauchen nur den Titel.
      Result := TAtlasOwnTileMissing.None;
  end;
end;

class function TAtlasOwnTileInput.Hint(AMissing: TAtlasOwnTileMissing): string;
begin
  case AMissing of
    TAtlasOwnTileMissing.Title:
      Result := TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.MissingTitle);
    TAtlasOwnTileMissing.Query:
      Result := TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.MissingQuery);
    TAtlasOwnTileMissing.Rows:
      Result := TAtlasOwnTileEditTexts.Fmt(TAtlasOwnTileEditTextId.MissingRows,
        [TAtlasOwnTiles.cMinRows, TAtlasOwnTiles.cMaxRows]);
    TAtlasOwnTileMissing.Text:
      Result := TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.MissingText);
    TAtlasOwnTileMissing.Links:
      Result := TAtlasOwnTileEditTexts.Text(TAtlasOwnTileEditTextId.MissingLinks);
  else
    Result := '';
  end;
end;

class function TAtlasOwnTileInput.ForDialog(const ATile: TAtlasOwnTile): TAtlasOwnTile;
begin
  Result := ATile;
  if Result.Rows = 0 then
  begin
    Result.Rows := TAtlasOwnTiles.cDefaultRows;
  end;
  if Result.RefreshMinutes = 0 then
  begin
    Result.RefreshMinutes := TAtlasOwnTiles.cDefaultRefreshMinutes;
  end;
  // Der Name der Abfrage steht im leeren Titelfeld als Hinweis; so folgt der Titel einer anderen Abfrage.
  if (Result.Kind = TAtlasOwnTileKind.Query) and SameText(Result.Title, Result.Query) then
  begin
    Result.Title := '';
  end;
end;

class function TAtlasOwnTileInput.Clean(const ATile: TAtlasOwnTile): TAtlasOwnTile;
begin
  Result := Default(TAtlasOwnTile);
  Result.Id := ATile.Id;
  Result.Kind := ATile.Kind;
  Result.Enabled := ATile.Enabled;
  Result.Source := ATile.Source;
  Result.Title := Trim(ATile.Title);
  Result.Rows := TAtlasOwnTiles.cDefaultRows;
  Result.RefreshMinutes := TAtlasOwnTiles.cDefaultRefreshMinutes;
  // Zahlen haben keine weiteren Angaben.
  if ATile.Kind = TAtlasOwnTileKind.Query then
  begin
    Result.Connection := ATile.Connection;
    Result.Query := ATile.Query;
    Result.SavedId := ATile.SavedId;
    Result.Rows := ATile.Rows;
    Result.RefreshMinutes := ATile.RefreshMinutes;
    if Result.Title = '' then
    begin
      Result.Title := ATile.Query;
    end;
  end
  else if ATile.Kind = TAtlasOwnTileKind.Note then
  begin
    Result.Text := AdjustLineBreaks(ATile.Text, tlbsLF);
  end
  else if ATile.Kind = TAtlasOwnTileKind.Links then
  begin
    Result.Links := Copy(ATile.Links);
  end;
end;

class function TAtlasOwnTileInput.RefreshMinutes(ACurrent: Integer): TArray<Integer>;
var
  mMinutes: Integer;
  mTaken: Boolean;
begin
  Result := nil;
  mTaken := False;
  for mMinutes in cRefreshMinutes do
  begin
    if (not mTaken) and (ACurrent < mMinutes) then
    begin
      Result := Result + [ACurrent];
      mTaken := True;
    end;
    mTaken := mTaken or (ACurrent = mMinutes);
    Result := Result + [mMinutes];
  end;
  if not mTaken then
  begin
    Result := Result + [ACurrent];
  end;
end;

{ TAtlasOwnTileLinkList }

constructor TAtlasOwnTileLinkList.Create(const ALinks: TArray<TAtlasOwnTileLink>;
  const ACommands: TArray<TAtlasOwnTileCommand>);
begin
  inherited Create;
  FLinks := Copy(ALinks);
  FCommands := ACommands;
  SetSelected(0);
end;

procedure TAtlasOwnTileLinkList.SetSelected(AValue: Integer);
begin
  FSelected := EnsureRange(AValue, -1, Integer(Length(FLinks)) - 1);
end;

procedure TAtlasOwnTileLinkList.Add(const ALink: TAtlasOwnTileLink);
begin
  FLinks := FLinks + [ALink];
  SetSelected(Integer(High(FLinks)));
end;

function TAtlasOwnTileLinkList.AddUrl(const ACaption, AAddress: string): Boolean;
begin
  Result := TWebAddress.IsValid(Trim(AAddress));
  if Result then
  begin
    Add(TAtlasOwnTileLink.Create(TAtlasOwnTileLinkKind.Url, Trim(ACaption), Trim(AAddress)));
  end;
end;

procedure TAtlasOwnTileLinkList.AddCommand(ACommand: Integer);
begin
  if InRange(ACommand, 0, Integer(High(FCommands))) then
  begin
    Add(TAtlasOwnTileLink.Create(TAtlasOwnTileLinkKind.Command, FCommands[ACommand].Caption, FCommands[ACommand].Id));
  end;
end;

function TAtlasOwnTileLinkList.Change(const ACaption, AAddress: string): Boolean;
begin
  Result := FSelected >= 0;
  if Result and (FLinks[FSelected].Kind = TAtlasOwnTileLinkKind.Url) then
  begin
    Result := TWebAddress.IsValid(Trim(AAddress));
    if Result then
    begin
      FLinks[FSelected].Target := Trim(AAddress);
    end;
  end;
  if Result then
  begin
    FLinks[FSelected].Caption := Trim(ACaption);
  end;
end;

procedure TAtlasOwnTileLinkList.Remove;
begin
  if FSelected >= 0 then
  begin
    Delete(FLinks, FSelected, 1);
    SetSelected(FSelected);
  end;
end;

function TAtlasOwnTileLinkList.CommandCaption(const AId: string): string;
var
  mCommand: TAtlasOwnTileCommand;
begin
  Result := '';
  for mCommand in FCommands do
  begin
    if SameText(mCommand.Id, AId) then
    begin
      Result := mCommand.Caption;
    end;
  end;
end;

function TAtlasOwnTileLinkList.Caption(AIndex: Integer): string;
begin
  Result := FLinks[AIndex].Caption;
  if (Result = '') and (FLinks[AIndex].Kind = TAtlasOwnTileLinkKind.Command) then
  begin
    Result := CommandCaption(FLinks[AIndex].Target);
  end;
  if Result = '' then
  begin
    Result := FLinks[AIndex].Target;
  end;
end;

function TAtlasOwnTileLinkList.Target(AIndex: Integer): string;
begin
  Result := TAtlasOwnTileEditTexts.LinkTarget(FLinks[AIndex], CommandCaption(FLinks[AIndex].Target));
end;

end.
