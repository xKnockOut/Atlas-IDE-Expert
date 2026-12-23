/// <summary>Eigene Kacheln der Willkommensseite: Typen einer Kachel aus den Einstellungen oder der .atlas.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807), ohne VCL und Open Tools API. Eine Kachel ist reine Beschreibung:
/// Kennung, Titel, Art und die Angaben ihrer Art. Lesen, Schreiben und Zusammenführen stehen in
/// Atlas.Plugin.OwnTiles.Store.</remarks>
unit Atlas.Plugin.OwnTiles.Contract;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer eigenen Kachel: Treffer einer Abfrage, Notiz in Markdown, Knöpfe mit Zielen, Zahlen des
  /// aktiven Projekts.</summary>
  TAtlasOwnTileKind = (Query, Note, Links, Numbers);

  /// <summary>Herkunft: persönlich (Einstellungen) oder aus der Projektdatei .atlas (nur lesbar).</summary>
  TAtlasOwnTileSource = (Personal, Team);

  /// <summary>Ziel eines Knopfs: Webadresse (http, https) oder Befehl der Befehlspalette.</summary>
  TAtlasOwnTileLinkKind = (Url, Command);
{$SCOPEDENUMS OFF}

  /// <summary>Knopf einer Kachel der Art Links.</summary>
  TAtlasOwnTileLink = record
    /// <summary>Art des Ziels.</summary>
    Kind: TAtlasOwnTileLinkKind;
    /// <summary>Beschriftung; '' = das Ziel selbst.</summary>
    Caption: string;
    /// <summary>Webadresse bzw. Kennung des Befehls (Atlas.…).</summary>
    Target: string;
    /// <summary>Knopf der Art AKind mit Beschriftung ACaption und Ziel ATarget.</summary>
    class function Create(AKind: TAtlasOwnTileLinkKind; const ACaption, ATarget: string): TAtlasOwnTileLink; static;
  end;

  /// <summary>Eine eigene Kachel.</summary>
  TAtlasOwnTile = record
    /// <summary>Kennung innerhalb ihrer Herkunft, klein geschrieben (a–z, 0–9, -).</summary>
    Id: string;
    /// <summary>Titel in der Titelzeile.</summary>
    Title: string;
    /// <summary>Art; bestimmt, welche der folgenden Angaben gelten.</summary>
    Kind: TAtlasOwnTileKind;
    /// <summary>Anzeigen?</summary>
    Enabled: Boolean;
    /// <summary>Herkunft.</summary>
    Source: TAtlasOwnTileSource;
    /// <summary>Query: Name der Verbindung (issues.connections); '' = Tracker des aktiven Projekts.</summary>
    Connection: string;
    /// <summary>Query: Name der benannten Abfrage bzw. der gespeicherten Suche.</summary>
    Query: string;
    /// <summary>Query: Kennung der gespeicherten Suche im Tracker (#2439); '' = benannte Abfrage.</summary>
    SavedId: string;
    /// <summary>Query: so viele Treffer zeigen.</summary>
    Rows: Integer;
    /// <summary>Query: nach so vielen Minuten neu laden.</summary>
    RefreshMinutes: Integer;
    /// <summary>Note: Text in Markdown, Zeilen mit #10.</summary>
    Text: string;
    /// <summary>Links: die Knöpfe in ihrer Reihenfolge.</summary>
    Links: TArray<TAtlasOwnTileLink>;
    /// <summary>Stimmen alle Angaben mit AOther überein?</summary>
    function SameAs(const AOther: TAtlasOwnTile): Boolean;
    /// <summary>Stimmen die Angaben der Titelzeile (Titel, Anzeigen) mit AOther überein?</summary>
    function SameHeadAs(const AOther: TAtlasOwnTile): Boolean;
  end;

implementation

{ TAtlasOwnTileLink }

class function TAtlasOwnTileLink.Create(AKind: TAtlasOwnTileLinkKind;
  const ACaption, ATarget: string): TAtlasOwnTileLink;
begin
  Result.Kind := AKind;
  Result.Caption := ACaption;
  Result.Target := ATarget;
end;

/// <summary>Gleiche Knöpfe in gleicher Reihenfolge?</summary>
function SameLinks(const AFirst, ASecond: TArray<TAtlasOwnTileLink>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(AFirst) = Length(ASecond);
  mIndex := 0;
  while Result and (mIndex < Length(AFirst)) do
  begin
    Result := (AFirst[mIndex].Kind = ASecond[mIndex].Kind) and (AFirst[mIndex].Caption = ASecond[mIndex].Caption) and
      (AFirst[mIndex].Target = ASecond[mIndex].Target);
    Inc(mIndex);
  end;
end;

{ TAtlasOwnTile }

function TAtlasOwnTile.SameHeadAs(const AOther: TAtlasOwnTile): Boolean;
begin
  Result := (Title = AOther.Title) and (Enabled = AOther.Enabled);
end;

function TAtlasOwnTile.SameAs(const AOther: TAtlasOwnTile): Boolean;
begin
  Result := (Id = AOther.Id) and (Source = AOther.Source) and SameHeadAs(AOther) and (Kind = AOther.Kind) and
    (Connection = AOther.Connection) and (Query = AOther.Query) and (SavedId = AOther.SavedId) and
    (Rows = AOther.Rows) and (RefreshMinutes = AOther.RefreshMinutes) and (Text = AOther.Text) and
    SameLinks(Links, AOther.Links);
end;

end.
