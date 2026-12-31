/// <summary>Optionssuche in der Befehlspalette ohne VCL und Open Tools API: Zusatzquelle „option:“ mit den besten
/// Treffern des Servers.</summary>
/// <remarks>
/// Optionssuche (#792) in der Befehlspalette, ohne VCL und Open Tools API: Beginnt die Eingabe mit „option:“, zeigt die
/// Palette die Gruppe „Projektoptionen“ mit den besten Treffern („option: range“ findet die Bereichsprüfung). Jede
/// Eingabe fragt den Server ohne Dialog (AQuery); Enter öffnet die Projektoptionen auf der Seite des Treffers (AOpen),
/// Strg+C kopiert Name und Werte (ACopy), die Palette bleibt offen. Mit der Palette endet die Anfrage.</remarks>
unit Atlas.IDE.Build.ProjectOptionSearch.Adapters.Palette;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Build.ProjectOptionSearch.Contract;

type
  /// <summary>Texte der Gruppe in der Sprache von Base.</summary>
  TAtlasOptionSearchPaletteTexts = record
    /// <summary>Überschrift der Gruppe („Projektoptionen“).</summary>
    Title: string;
    /// <summary>Statuszeile mit Treffern: „Enter: Seite öffnen · Strg+C: kopieren“.</summary>
    Status: string;
    /// <summary>Statuszeile, solange nur „option:“ dasteht: Beispiel.</summary>
    Empty: string;
    /// <summary>Statuszeile ohne Treffer.</summary>
    NoHits: string;
    /// <summary>Statuszeile, solange die Antwort aussteht.</summary>
    Searching: string;
    /// <summary>Statuszeile, wenn der Server nicht erreichbar ist.</summary>
    NoServer: string;
    /// <summary>Werte des Treffers für die Beschreibung der Zeile („gesetzt: True“, „nicht gesetzt“).</summary>
    Value: TAtlasOptionSearchHitText;
  end;

  TAtlasOptionSearchPaletteSource = class(TInterfacedObject, IAtlasPaletteSource, IAtlasPalettePrefix)
  public const
    cPrefix = 'option:';
    cItemPrefix = 'Atlas.ProjectOption:';
    /// <summary>Mehr Zeilen zeigt die Gruppe nicht; wer mehr sehen will, tippt genauer oder nimmt das Fenster.
    /// </summary>
    cMaxItems = 12;
  private
    FTexts: TAtlasOptionSearchPaletteTexts;
    FQuery: TAtlasOptionSearchQuery;
    FOpen: TAtlasOptionSearchOpenHit;
    FCopy: TAtlasOptionSearchCopyHit;
    FShow: TProc<TAtlasPaletteGroup>;
    FText: string;
    FHits: TAtlasOptionSearchHits;
    FColumns: TArray<string>;
    FFailed: Boolean;
    /// <summary>Eintrag der Palette zum Treffer AHit.</summary>
    function ItemOf(const AHit: TAtlasOptionSearchHit): TAtlasCommand;
    /// <summary>Einträge der Palette zu den gemerkten Treffern.</summary>
    function Items: TArray<TAtlasCommand>;
    /// <summary>Gruppe „Projektoptionen“ mit der Statuszeile AStatus und den Einträgen.</summary>
    function GroupFor(const AStatus: string): TAtlasPaletteGroup;
    /// <summary>Übernimmt höchstens die ersten Treffer aus AResult und zeigt sie.</summary>
    procedure Arrived(const AResult: TAtlasOptionSearchResult);
    /// <summary>Zeigt die Gruppe mit dem passenden Status (wartet, kein Server, Treffer).</summary>
    procedure Present(AWaiting: Boolean);
    /// <summary>Treffer zum Eintrag AItem in AHit; False, wenn es keinen gibt.</summary>
    function HitOf(const AItem: TAtlasCommand; out AHit: TAtlasOptionSearchHit): Boolean;
    function Ask: Boolean;
  public
    /// <summary>Merkt Texte, Anfrage, Öffnen und Kopieren.</summary>
    constructor Create(const ATexts: TAtlasOptionSearchPaletteTexts; const AQuery: TAtlasOptionSearchQuery;
      const AOpen: TAtlasOptionSearchOpenHit; const ACopy: TAtlasOptionSearchCopyHit);
    /// <summary>Eingabe hinter „option:“ ohne Leerraum am Rand; False ohne Präfix (Groß-/Kleinschreibung egal).
    /// </summary>
    class function QueryOf(const APattern: string; out AQuery: string): Boolean; static;
    /// <inheritdoc/>
    function Prefix: string;
    /// <inheritdoc/>
    procedure Opened(const AShow: TProc<TAtlasPaletteGroup>);
    /// <inheritdoc/>
    procedure Changed(const APattern: string);
    /// <inheritdoc/>
    procedure Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
    /// <inheritdoc/>
    procedure Closed;
  end;

implementation

{ TAtlasOptionSearchPaletteSource }

constructor TAtlasOptionSearchPaletteSource.Create(const ATexts: TAtlasOptionSearchPaletteTexts;
  const AQuery: TAtlasOptionSearchQuery; const AOpen: TAtlasOptionSearchOpenHit;
  const ACopy: TAtlasOptionSearchCopyHit);
begin
  inherited Create;
  FTexts := ATexts;
  FQuery := AQuery;
  FOpen := AOpen;
  FCopy := ACopy;
end;

class function TAtlasOptionSearchPaletteSource.QueryOf(const APattern: string; out AQuery: string): Boolean;
begin
  AQuery := '';
  Result := APattern.StartsWith(cPrefix, True);
  if Result then
  begin
    AQuery := Trim(Copy(APattern, Length(cPrefix) + 1, MaxInt));
  end;
end;

function TAtlasOptionSearchPaletteSource.Prefix: string;
begin
  Result := cPrefix;
end;

procedure TAtlasOptionSearchPaletteSource.Opened(const AShow: TProc<TAtlasPaletteGroup>);
begin
  FShow := AShow;
end;

function TAtlasOptionSearchPaletteSource.ItemOf(const AHit: TAtlasOptionSearchHit): TAtlasCommand;
begin
  Result := Default(TAtlasCommand);
  Result.Id := cItemPrefix + AHit.Name;
  Result.Caption := AHit.Display;
  Result.Path := AHit.Page;
  Result.Description := FTexts.Value(AHit);
  Result.Badge := AHit.Switch;
  Result.IsAtlas := True;
end;

function TAtlasOptionSearchPaletteSource.Items: TArray<TAtlasCommand>;
var
  mHit: TAtlasOptionSearchHit;
begin
  Result := nil;
  for mHit in FHits do
  begin
    Result := Result + [ItemOf(mHit)];
  end;
end;

function TAtlasOptionSearchPaletteSource.GroupFor(const AStatus: string): TAtlasPaletteGroup;
begin
  Result := TAtlasPaletteGroup.Create(FTexts.Title, AStatus, FText, Items);
end;

procedure TAtlasOptionSearchPaletteSource.Present(AWaiting: Boolean);
var
  mStatus: string;
begin
  if not Assigned(FShow) then
  begin
    Exit;
  end;
  mStatus := FTexts.Status;
  if FFailed then
  begin
    mStatus := FTexts.NoServer;
  end
  else if AWaiting then
  begin
    mStatus := FTexts.Searching;
  end
  else if Length(FHits) = 0 then
  begin
    mStatus := FTexts.NoHits;
  end;
  FShow(GroupFor(mStatus));
end;

procedure TAtlasOptionSearchPaletteSource.Arrived(const AResult: TAtlasOptionSearchResult);
var
  mCount: Integer;
begin
  mCount := Length(AResult.Hits);
  if mCount > cMaxItems then
  begin
    mCount := cMaxItems;
  end;
  FHits := Copy(AResult.Hits, 0, mCount);
  FColumns := AResult.Columns;
  Present(False);
end;

/// <summary>Frage an den Server; die Antwort hält die Quelle am Leben, bis sie eintrifft (die Palette kann vorher
/// geschlossen sein, dann zeigt Arrived nichts mehr).</summary>
function TAtlasOptionSearchPaletteSource.Ask: Boolean;
var
  mKeep: IAtlasPaletteSource;
begin
  mKeep := Self;
  Result := FQuery(FText,
    procedure(AResult: TAtlasOptionSearchResult)
    begin
      if mKeep <> nil then
      begin
        Arrived(AResult);
      end;
    end);
end;

procedure TAtlasOptionSearchPaletteSource.Changed(const APattern: string);
begin
  FFailed := False;
  if not QueryOf(APattern, FText) or (FText = '') then
  begin
    FText := '';
    FHits := nil;
    if Assigned(FShow) then
    begin
      FShow(TAtlasPaletteGroup.Create(FTexts.Title, FTexts.Empty, '', nil));
    end;
    Exit;
  end;
  // Die Treffer der vorigen Eingabe bleiben stehen, bis die Antwort kommt.
  Present(True);
  if not Ask then
  begin
    FFailed := True;
    FHits := nil;
    Present(False);
  end;
end;

function TAtlasOptionSearchPaletteSource.HitOf(const AItem: TAtlasCommand; out AHit: TAtlasOptionSearchHit): Boolean;
var
  mHit: TAtlasOptionSearchHit;
begin
  AHit := Default(TAtlasOptionSearchHit);
  Result := False;
  for mHit in FHits do
  begin
    if cItemPrefix + mHit.Name = AItem.Id then
    begin
      AHit := mHit;
      Result := True;
      Exit;
    end;
  end;
end;

procedure TAtlasOptionSearchPaletteSource.Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
var
  mHit: TAtlasOptionSearchHit;
begin
  if not HitOf(AItem, mHit) then
  begin
    Exit;
  end;
  if AAction = TAtlasPaletteAction.Copy then
  begin
    FCopy(mHit, FColumns);
  end
  else
  begin
    FOpen(mHit);
  end;
end;

procedure TAtlasOptionSearchPaletteSource.Closed;
begin
  // Antworten, die später kommen, erreichen die Palette nicht mehr (Arrived ruft mit FShow nil nichts).
  FShow := nil;
  FHits := nil;
  FColumns := nil;
  FText := '';
end;

end.
