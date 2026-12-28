/// <summary>Angeheftete Favoriten der Vervollständigung je Typ und Member.</summary>
/// <remarks>
/// Angeheftete Favoriten der Vervollständigung (#458), ohne Fenster und ohne IDE.
///   - Schlüssel wie bei der lernenden Gewichtung (#418): Paar (Typ, Member), Typ = deklarierende Klasse, auf
///     Unit-Ebene die Unit (TAtlasUsage.KeyOf). Ein Favorit von TDataSet.Open gilt damit für jede Datenmenge.
///   - Höchstens MaxPerType Favoriten je Typ. Ein weiterer ersetzt keinen: Toggle meldet Full, die Liste zeigt
///     einen Hinweis in der Fußzeile.
///   - Die Rangfolge (TAtlasRanking) stellt Favoriten vor alle anderen Gruppen, unabhängig von Lernen und Rang,
///     aber nur, wenn sie zum getippten Präfix passen. Der Controller setzt dafür TAtlasCompletionItem.Favorite.
///   - Ablage als JSON (UTF-8), Pfad von der IDE-Schicht (%APPDATA%\Atlas\favorites.json,
///     TAtlasIdeFavorites.FileName). Lesbar ohne Server und ohne IDE über LoadFromFile bzw. Parse, etwa für den
///     Reiter „Gemerkt“ der Willkommensseite (#755):
///       {"version": 1, "favorites": [{"type": "TDataSet", "member": "Open", "kind": "method",
///         "unit": "Data.DB", "signature": "procedure Open", "added": "2026-10-15T09:30:00"}]}
///     Reihenfolge der Einträge = Reihenfolge des Anheftens; "type" ist leer bei Einträgen ohne Typ und Unit
///     (etwa Code-Vorlagen); "added" ist Ortszeit ohne Zeitzone.
///   - Lesen und Schreiben über TAtlasDataFile: atomar ersetzt; eine unbrauchbare Datei liegt danach
///     als favorites.json.defekt daneben, eine gesperrte bleibt unverändert und wird nicht überschrieben.
/// </remarks>
unit Atlas.Plugin.Completion.Favorites;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Files.DataFile;

{$SCOPEDENUMS ON}

type
  TAtlasFavoriteToggle = Atlas.Plugin.Completion.Contract.TAtlasFavoriteToggle;

  TAtlasFavorite = record
    /// <summary>Typ wie angezeigt, z. B. "TDataSet"; auf Unit-Ebene die Unit, '' ohne beides.</summary>
    TypeName: string;
    /// <summary>Name des Members wie angezeigt, z. B. "Open".</summary>
    Member: string;
    Kind: TAtlasItemKind;
    /// <summary>Unit der Deklaration; '' wenn unbekannt.</summary>
    UnitName: string;
    Signature: string;
    /// <summary>Zeitpunkt des Anheftens (Ortszeit); 0 = unbekannt.</summary>
    Added: TDateTime;
    /// <summary>Schlüssel "typ|member" in Kleinbuchstaben, wie TAtlasUsage.KeyOf.</summary>
    function Key: string;
    /// <summary>"TDataSet.Open", ohne Typ nur "Open".</summary>
    function DisplayName: string;
  end;

  TAtlasFavorites = class
  public const
    cMaxPerType = 5;
    cFormatVersion = 1;
  private
    FItems: TList<TAtlasFavorite>;
    FChanged: Boolean;
    /// <summary>Vorhandene Datei, die LoadFromFile nicht lesen konnte: SaveToFile überschreibt sie nicht.</summary>
    FKept: string;
    /// <summary>Index des Favoriten mit Schlüssel AKey; -1 ohne.</summary>
    function IndexOf(const AKey: string): Integer;
    /// <summary>Anzahl der Favoriten beim Typ ATypeKey (klein geschrieben).</summary>
    function TypeCount(const ATypeKey: string): Integer;
    /// <summary>Hängt AFavorite an, wenn der Schlüssel neu ist und der Typ Platz hat.</summary>
    function TryAdd(const AFavorite: TAtlasFavorite): Boolean;
  public
    /// <summary>Leere Liste.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Typ von AItem wie angezeigt: deklarierende Klasse, sonst Unit.</summary>
    class function TypeNameOf(const AItem: TAtlasCompletionItem): string; static;
    /// <summary>Schlüssel von AItem wie bei der lernenden Gewichtung (TAtlasUsage.KeyOf).</summary>
    class function KeyOf(const AItem: TAtlasCompletionItem): string; static;
    /// <summary>Lässt sich AItem anheften? Nicht: Aktionen, Hinweise, „Alle Werte einfügen“, Freigabe
    /// absichern, Interface-Stapel, Deklarationen unbekannter Namen und Einträge ohne Namen.</summary>
    class function CanPin(const AItem: TAtlasCompletionItem): Boolean; static;
    /// <summary>Art als Text der Ablage ("method", "property", …).</summary>
    class function KindName(AKind: TAtlasItemKind): string; static;
    /// <summary>Art zum Text AName der Ablage (ohne Groß-/Kleinschreibung); unbekannt = Unknown.</summary>
    class function KindFromName(const AName: string): TAtlasItemKind; static;
    /// <summary>Ist AItem angeheftet?</summary>
    function IsFavorite(const AItem: TAtlasCompletionItem): Boolean;
    /// <summary>Gibt es einen Favoriten mit Schlüssel AKey?</summary>
    function Contains(const AKey: string): Boolean;
    /// <summary>Favoriten beim Typ ATypeName (Groß-/Kleinschreibung egal).</summary>
    function CountOf(const ATypeName: string): Integer;
    /// <summary>Anheften bzw. lösen; angeheftet wird mit dem aktuellen Zeitpunkt.</summary>
    function Toggle(const AItem: TAtlasCompletionItem): TAtlasFavoriteToggle; overload;
    /// <summary>Anheften bzw. lösen; angeheftet wird mit dem Zeitpunkt AAdded.</summary>
    function Toggle(const AItem: TAtlasCompletionItem; AAdded: TDateTime): TAtlasFavoriteToggle; overload;
    /// <summary>Löst den Favoriten mit AKey; False, wenn es ihn nicht gibt.</summary>
    function Remove(const AKey: string): Boolean;
    /// <summary>Alle Favoriten lösen.</summary>
    procedure Clear;
    /// <summary>Anzahl der Favoriten.</summary>
    function Count: Integer;
    /// <summary>Alle Favoriten in der Reihenfolge des Anheftens.</summary>
    function Items: TArray<TAtlasFavorite>;
    /// <summary>Alle Favoriten als JSON mit Formatversion.</summary>
    function ToJson: string;
    /// <summary>Ersetzt den Inhalt durch AJson; ungültige Einträge, doppelte und solche über MaxPerType je Typ
    /// fallen weg. False (und leer), wenn AJson kein Objekt mit der Liste "favorites" ist.</summary>
    function Parse(const AJson: string): Boolean;
    /// <summary>Liest die Datei über TAtlasDataFile.Load; fehlt sie oder ist sie unbrauchbar, bleibt die Liste
    /// leer. Ergebnis Kept: Die Datei bleibt unverändert, SaveToFile schreibt sie nicht.</summary>
    function LoadFromFile(const AFileName: string): TAtlasDataLoad;
    /// <summary>Schreibt atomar; False, wenn LoadFromFile die vorhandene Datei nicht lesen konnte.</summary>
    function SaveToFile(const AFileName: string): Boolean;
    /// <summary>Seit dem Laden bzw. Speichern geändert.</summary>
    property Changed: Boolean read FChanged;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Completion.Usage,
  Atlas.Text.Timestamps;

const
  cKindNames: array[TAtlasItemKind] of string = ('unknown', 'method', 'function', 'procedure', 'constructor',
    'destructor', 'property', 'field', 'event', 'variable', 'parameter', 'constant', 'type', 'class', 'interface',
    'record', 'enum', 'enumMember', 'unit', 'keyword', 'snippet', 'xmlDocTag');

function MakeKey(const ATypeName, AMember: string): string;
begin
  Result := LowerCase(ATypeName) + '|' + LowerCase(AMember);
end;

/// <summary>"2026-10-15T09:30:00", Ortszeit ohne Zeitzone.</summary>
function StampText(AValue: TDateTime): string;
begin
  if AValue <= 0 then
  begin
    Exit('');
  end;
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss', AValue);
end;

{ TAtlasFavorite }

function TAtlasFavorite.Key: string;
begin
  Result := MakeKey(TypeName, Member);
end;

function TAtlasFavorite.DisplayName: string;
begin
  if TypeName = '' then
  begin
    Result := Member;
  end
  else
  begin
    Result := TypeName + '.' + Member;
  end;
end;

{ TAtlasFavorites }

constructor TAtlasFavorites.Create;
begin
  inherited Create;
  FItems := TList<TAtlasFavorite>.Create;
end;

destructor TAtlasFavorites.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TAtlasFavorites.IndexOf(const AKey: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to FItems.Count - 1 do
  begin
    if FItems[mIndex].Key = AKey then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasFavorites.TypeCount(const ATypeKey: string): Integer;
var
  mFavorite: TAtlasFavorite;
begin
  Result := 0;
  for mFavorite in FItems do
  begin
    if LowerCase(mFavorite.TypeName) = ATypeKey then
    begin
      Inc(Result);
    end;
  end;
end;

function TAtlasFavorites.TryAdd(const AFavorite: TAtlasFavorite): Boolean;
begin
  Result := (Trim(AFavorite.Member) <> '') and (IndexOf(AFavorite.Key) < 0) and
    (TypeCount(LowerCase(AFavorite.TypeName)) < cMaxPerType);
  if Result then
  begin
    FItems.Add(AFavorite);
  end;
end;

class function TAtlasFavorites.TypeNameOf(const AItem: TAtlasCompletionItem): string;
begin
  Result := AItem.DeclaringClass;
  if Result = '' then
  begin
    Result := AItem.DeclaringUnit;
  end;
end;

class function TAtlasFavorites.KeyOf(const AItem: TAtlasCompletionItem): string;
begin
  Result := TAtlasUsage.KeyOf(AItem);
end;

class function TAtlasFavorites.CanPin(const AItem: TAtlasCompletionItem): Boolean;
begin
  Result := (Trim(AItem.Name) <> '') and not AItem.IsAction and not AItem.Hint and not AItem.Pinned and
    not AItem.Guard and not AItem.Batch and (AItem.Unknown = '');
end;

class function TAtlasFavorites.KindName(AKind: TAtlasItemKind): string;
begin
  Result := cKindNames[AKind];
end;

class function TAtlasFavorites.KindFromName(const AName: string): TAtlasItemKind;
var
  mKind: TAtlasItemKind;
begin
  for mKind := Low(TAtlasItemKind) to High(TAtlasItemKind) do
  begin
    if SameText(cKindNames[mKind], AName) then
    begin
      Exit(mKind);
    end;
  end;
  Result := TAtlasItemKind.Unknown;
end;

function TAtlasFavorites.IsFavorite(const AItem: TAtlasCompletionItem): Boolean;
begin
  Result := (FItems.Count > 0) and (IndexOf(KeyOf(AItem)) >= 0);
end;

function TAtlasFavorites.Contains(const AKey: string): Boolean;
begin
  Result := IndexOf(LowerCase(AKey)) >= 0;
end;

function TAtlasFavorites.CountOf(const ATypeName: string): Integer;
begin
  Result := TypeCount(LowerCase(ATypeName));
end;

function TAtlasFavorites.Toggle(const AItem: TAtlasCompletionItem): TAtlasFavoriteToggle;
begin
  Result := Toggle(AItem, Now);
end;

function TAtlasFavorites.Toggle(const AItem: TAtlasCompletionItem; AAdded: TDateTime): TAtlasFavoriteToggle;
var
  mIndex: Integer;
  mFavorite: TAtlasFavorite;
begin
  if not CanPin(AItem) then
  begin
    Exit(TAtlasFavoriteToggle.NotAllowed);
  end;
  mIndex := IndexOf(KeyOf(AItem));
  if mIndex >= 0 then
  begin
    FItems.Delete(mIndex);
    FChanged := True;
    Exit(TAtlasFavoriteToggle.Removed);
  end;
  mFavorite := Default(TAtlasFavorite);
  mFavorite.TypeName := TypeNameOf(AItem);
  mFavorite.Member := AItem.Name;
  mFavorite.Kind := AItem.Kind;
  mFavorite.UnitName := AItem.DeclaringUnit;
  mFavorite.Signature := AItem.Signature;
  mFavorite.Added := AAdded;
  // Ein sechster ersetzt nichts (#458): erst einen anderen lösen.
  if not TryAdd(mFavorite) then
  begin
    Exit(TAtlasFavoriteToggle.Full);
  end;
  FChanged := True;
  Result := TAtlasFavoriteToggle.Added;
end;

function TAtlasFavorites.Remove(const AKey: string): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOf(LowerCase(AKey));
  Result := mIndex >= 0;
  if not Result then
  begin
    Exit;
  end;
  FItems.Delete(mIndex);
  FChanged := True;
end;

procedure TAtlasFavorites.Clear;
begin
  if FItems.Count > 0 then
  begin
    FChanged := True;
  end;
  FItems.Clear;
end;

function TAtlasFavorites.Count: Integer;
begin
  Result := FItems.Count;
end;

function TAtlasFavorites.Items: TArray<TAtlasFavorite>;
begin
  Result := FItems.ToArray;
end;

function TAtlasFavorites.ToJson: string;
var
  mRoot, mEntry: TJSONObject;
  mList: TJSONArray;
  mFavorite: TAtlasFavorite;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('version', TJSONNumber.Create(cFormatVersion));
    mList := TJSONArray.Create;
    mRoot.AddPair('favorites', mList);
    for mFavorite in FItems do
    begin
      mEntry := TJSONObject.Create;
      mEntry.AddPair('type', mFavorite.TypeName);
      mEntry.AddPair('member', mFavorite.Member);
      mEntry.AddPair('kind', KindName(mFavorite.Kind));
      mEntry.AddPair('unit', mFavorite.UnitName);
      mEntry.AddPair('signature', mFavorite.Signature);
      mEntry.AddPair('added', StampText(mFavorite.Added));
      mList.AddElement(mEntry);
    end;
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

function TAtlasFavorites.Parse(const AJson: string): Boolean;
var
  mRoot, mList: TJSONValue;
  mValue: TJSONValue;
  mEntry: TJSONObject;
  mFavorite: TAtlasFavorite;
begin
  Result := False;
  FItems.Clear;
  FChanged := False;
  // Ungültiges JSON ergibt nil; was damit geschieht, entscheidet der Aufrufer (TAtlasDataFile.Load).
  mRoot := TJSONObject.ParseJSONValue(AJson);
  if mRoot = nil then
  begin
    Exit;
  end;
  try
    if not (mRoot is TJSONObject) then
    begin
      Exit;
    end;
    mList := TJSONObject(mRoot).GetValue('favorites');
    if not (mList is TJSONArray) then
    begin
      Exit;
    end;
    Result := True;
    for mValue in TJSONArray(mList) do
    begin
      if not (mValue is TJSONObject) then
      begin
        Continue;
      end;
      mEntry := TJSONObject(mValue);
      mFavorite := Default(TAtlasFavorite);
      mFavorite.TypeName := mEntry.GetValue<string>('type', '');
      mFavorite.Member := mEntry.GetValue<string>('member', '');
      mFavorite.Kind := KindFromName(mEntry.GetValue<string>('kind', ''));
      mFavorite.UnitName := mEntry.GetValue<string>('unit', '');
      mFavorite.Signature := mEntry.GetValue<string>('signature', '');
      mFavorite.Added := TTextTimestamp.ParseOrZero(mEntry.GetValue<string>('added', ''));
      TryAdd(mFavorite);
    end;
  finally
    mRoot.Free;
  end;
end;

function TAtlasFavorites.LoadFromFile(const AFileName: string): TAtlasDataLoad;
begin
  FItems.Clear;
  FChanged := False;
  FKept := '';
  Result := TAtlasDataFile.Load(AFileName, 'Favoriten',
    function(const AText: string): Boolean
    begin
      Result := Parse(AText);
    end);
  if not TAtlasDataFile.Writable(Result) then
  begin
    FKept := AFileName;
  end;
  // Unbrauchbarer Inhalt bleibt nicht halb geladen stehen.
  if Result <> TAtlasDataLoad.Loaded then
  begin
    FItems.Clear;
  end;
end;

function TAtlasFavorites.SaveToFile(const AFileName: string): Boolean;
begin
  Result := not TPathKeys.Same(AFileName, FKept);
  if not Result then
  begin
    Exit;
  end;
  TAtlasDataFile.Write(AFileName, ToJson);
  FChanged := False;
end;

end.
