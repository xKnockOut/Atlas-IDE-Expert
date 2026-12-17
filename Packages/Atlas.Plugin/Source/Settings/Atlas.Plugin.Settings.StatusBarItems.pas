/// <summary>Belegung der Atlas-Statusleiste (editor.statusBar.items) lesen und schreiben.</summary>
/// <remarks>
/// Atlas-Statusleiste (#1155), Belegung ohne VCL und OTA. Gehört zu den
/// Einstellungen, weil der Parser (Atlas.Plugin.Settings.StoreIo) die Liste
/// bereinigt.
/// - editor.statusBar.items ist die Liste der sichtbaren Elemente in
///   Reihenfolge, durch Komma getrennt: status, findings, liveCheck, method.
/// - Parse liest nur bekannte Elemente (ohne Groß-/Kleinschreibung, in der
///   Schreibweise oben), jedes höchstens einmal; Normalize schreibt die Liste in
///   dieser Form. Eine leere Liste bleibt leer (alle Elemente aus).
/// - Toggle ist der Schritt im Menü „Leiste anpassen“: Ein sichtbares Element
///   verschwindet, ein ausgeblendetes kommt an seine Stelle nach der Vorgabe
///   zurück (vor das erste vorhandene, das in der Vorgabe nach ihm steht).
/// Die Listenlogik teilt sie mit der Leiste der Atlas-Prüfung: Atlas.Plugin.Settings.ItemList (#3541).
/// </remarks>
unit Atlas.Plugin.Settings.StatusBarItems;

interface

uses
  System.SysUtils;

type
  TAtlasStatusBarItems = class
  public const
    cDelimiter = ',';
    cStatus = 'status';
    cFindings = 'findings';
    cLiveCheck = 'liveCheck';
    cMethod = 'method';
  public
    /// <summary>Alle Elemente in der Vorgabe-Reihenfolge.</summary>
    class function All: TArray<string>; static;
    /// <summary>Vorgabe als Text: alle Elemente.</summary>
    class function DefaultText: string; static;
    /// <summary>Bekanntes Element? AId in Schreibweise der Konstanten; '' sonst.</summary>
    class function Canonical(const AId: string): string; static;
    /// <summary>Bekannte Elemente in Reihenfolge, jedes einmal; Unbekanntes und Leerraum fallen weg.</summary>
    class function Parse(const AText: string): TArray<string>; static;
    /// <summary>Elemente AItems als kommagetrennter Text.</summary>
    class function Format(const AItems: TArray<string>): string; static;
    /// <summary>Format über Parse.</summary>
    class function Normalize(const AText: string): string; static;
    /// <summary>Steht AId in AItems (ohne Groß-/Kleinschreibung)?</summary>
    class function Contains(const AItems: TArray<string>; const AId: string): Boolean; static;
    /// <summary>AId aus- bzw. an seiner Vorgabe-Stelle wieder einblenden.</summary>
    class function Toggle(const AItems: TArray<string>; const AId: string): TArray<string>; static;
  end;

implementation

uses
  Atlas.Plugin.Settings.ItemList;

{ TAtlasStatusBarItems }

class function TAtlasStatusBarItems.All: TArray<string>;
begin
  Result := TArray<string>.Create(cStatus, cFindings, cLiveCheck, cMethod);
end;

class function TAtlasStatusBarItems.DefaultText: string;
begin
  Result := Format(All);
end;

class function TAtlasStatusBarItems.Canonical(const AId: string): string;
begin
  Result := TAtlasItemList.Canonical(All, AId);
end;

class function TAtlasStatusBarItems.Parse(const AText: string): TArray<string>;
begin
  Result := TAtlasItemList.Parse(All, AText);
end;

class function TAtlasStatusBarItems.Format(const AItems: TArray<string>): string;
begin
  Result := TAtlasItemList.Format(AItems);
end;

class function TAtlasStatusBarItems.Normalize(const AText: string): string;
begin
  Result := TAtlasItemList.Normalize(All, AText);
end;

class function TAtlasStatusBarItems.Contains(const AItems: TArray<string>; const AId: string): Boolean;
begin
  Result := TAtlasItemList.Contains(AItems, AId);
end;

class function TAtlasStatusBarItems.Toggle(const AItems: TArray<string>; const AId: string): TArray<string>;
begin
  Result := TAtlasItemList.Toggle(All, AItems, AId);
end;

end.
