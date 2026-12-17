/// <summary>Ebenen der Einstellungen im Dialog: Standard, globale settings.json und atlas.json des Projekts.</summary>
/// <remarks>
/// Ebenen der Einstellungen im Dialog (#227): Standard aus dem Schema, globale
/// Datei %APPDATA%\Atlas\settings.json und atlas.json des Projekts. Vorrang wie
/// im Server: Projekt vor global vor Standard. Bearbeitet wird genau eine Datei
/// (global oder Projekt); im Projekt zeigt das Modell, was global gilt, und
/// „Auf global zurücksetzen“ entfernt den Schlüssel aus atlas.json.
/// Geschrieben wird als Textersetzung (TAtlasJsonText): Kommentare, Reihenfolge,
/// Einrückung und unbekannte Schlüssel bleiben; ohne Änderung bleibt der Text
/// gleich.
/// </remarks>
unit Atlas.Plugin.Settings.Layers;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Plugin.Settings.Schema;

type
{$SCOPEDENUMS ON}
  /// <summary>Woher der wirksame Wert einer Einstellung kommt.</summary>
  TAtlasSettingOrigin = (Default_, Global, Project);
{$SCOPEDENUMS OFF}

  TAtlasSettingsModel = class
  private
    FFields: TArray<TAtlasSettingField>;
    FText: string;
    FGlobal: Boolean;
    FOriginal: TArray<string>;
    FCurrent: TArray<string>;
    FInherited: TArray<string>;
    // Änderungen unterhalb eines Felds (einzelne Regel in "rules"), in Reihenfolge; die letzte gilt.
    FPaths: TArray<TPair<string, string>>;
    /// <summary>Anzahl der Felder.</summary>
    function GetCount: Integer;
    /// <summary>Feld AIndex.</summary>
    function GetField(AIndex: Integer): TAtlasSettingField;
  public
    /// <summary>AText: Inhalt der bearbeiteten Datei ('' wenn es sie nicht gibt). AGlobalText: Inhalt der
    /// globalen Datei; nur im Projektmodus (AGlobal = False) bedeutsam.</summary>
    constructor Create(const AFields: TArray<TAtlasSettingField>; const AText, AGlobalText: string;
      AGlobal: Boolean);
    /// <summary>Feld mit APath; -1 ohne.</summary>
    function IndexOf(const APath: string): Integer;
    /// <summary>Wert in der bearbeiteten Datei beim Öffnen bzw. jetzt; '' = nicht gesetzt.</summary>
    function Original(AIndex: Integer): string;
    /// <summary>Eigener Wert des Felds AIndex in der bearbeiteten Datei jetzt; '' = nicht gesetzt.</summary>
    function Current(AIndex: Integer): string;
    /// <summary>Wert der globalen Datei (Projektmodus); '' im globalen Modus.</summary>
    function Inherited_(AIndex: Integer): string;
    /// <summary>Was ohne Wert in der bearbeiteten Datei gilt: global, sonst Standard; '' ohne beides.</summary>
    function Fallback(AIndex: Integer): string;
    /// <summary>Wirksamer Wert: eigener, sonst Fallback.</summary>
    function Effective(AIndex: Integer): string;
    /// <summary>Woher der wirksame Wert des Felds AIndex kommt: eigene Datei, globale Datei oder Standard.</summary>
    function Origin(AIndex: Integer): TAtlasSettingOrigin;
    /// <summary>Bedienelement nach der Art des Felds (Kontrollkästchen, Zahl, Auswahl, Liste); False für
    /// Complex und für Werte, die nicht zur Art passen (z. B. profile als Objekt): Die bearbeitet der Dialog
    /// als JSON-Text.</summary>
    function Typed(AIndex: Integer): Boolean;
    /// <summary>Setzt den eigenen Wert (JSON-Text); '' entfernt ihn.</summary>
    procedure SetValue(AIndex: Integer; const AJson: string);
    /// <summary>Eigenen Wert entfernen: im Projekt „Auf global zurücksetzen“, global „Auf Standard“.</summary>
    procedure Reset(AIndex: Integer);
    /// <summary>Ändert einen Pfad unterhalb eines Felds, z. B. "rules.no-with", ohne den übrigen Wert neu zu
    /// schreiben; '' entfernt ihn.</summary>
    procedure SetPath(const APath, AJson: string);
    /// <summary>Geänderte Pfade mit JSON-Text, '' = entfernen.</summary>
    function Changes: TArray<TPair<string, string>>;
    /// <summary>Gibt es eine Änderung gegenüber dem Stand beim Öffnen?</summary>
    function Modified: Boolean;
    /// <summary>Neuer Inhalt der Datei; ohne Änderung genau der alte Text.</summary>
    function ResultText: string;
    /// <summary>Anzahl der Felder.</summary>
    property Count: Integer read GetCount;
    /// <summary>Feld AIndex.</summary>
    property Fields[AIndex: Integer]: TAtlasSettingField read GetField;
    /// <summary>Alle Felder in Schemareihenfolge.</summary>
    property AllFields: TArray<TAtlasSettingField> read FFields;
    /// <summary>Bearbeitet das Modell die globale Datei (sonst atlas.json des Projekts)?</summary>
    property Global: Boolean read FGlobal;
    /// <summary>Inhalt der bearbeiteten Datei beim Öffnen.</summary>
    property Text: string read FText;
  end;

  TAtlasSettingsFiles = class
  public const
    cGlobalFolder = 'Atlas';
    cGlobalName = 'settings.json';
    cProjectName = 'atlas.json';
  public
    /// <summary>Globale Datei unter AAppData (%APPDATA%); '' ohne AAppData. Wie der Server.</summary>
    class function GlobalFile(const AAppData: string): string; static;
    /// <summary>atlas.json neben der .dproj AProject; '' ohne Projekt.</summary>
    class function ProjectFile(const AProject: string): string; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Settings.JsonText;

{ TAtlasSettingsModel }

constructor TAtlasSettingsModel.Create(const AFields: TArray<TAtlasSettingField>; const AText, AGlobalText: string;
  AGlobal: Boolean);
var
  mRoot, mGlobalRoot: TJSONObject;
  mIndex: Integer;
begin
  inherited Create;
  FFields := AFields;
  FText := AText;
  FGlobal := AGlobal;
  SetLength(FOriginal, Length(FFields));
  SetLength(FCurrent, Length(FFields));
  SetLength(FInherited, Length(FFields));
  mRoot := TAtlasJsonText.Parse(AText);
  mGlobalRoot := nil;
  if not AGlobal then
  begin
    mGlobalRoot := TAtlasJsonText.Parse(AGlobalText);
  end;
  try
    for mIndex := 0 to High(FFields) do
    begin
      if mRoot <> nil then
      begin
        FOriginal[mIndex] := TAtlasJsonText.ValueAt(mRoot, FFields[mIndex].Path);
      end;
      FCurrent[mIndex] := FOriginal[mIndex];
      if mGlobalRoot <> nil then
      begin
        FInherited[mIndex] := TAtlasJsonText.ValueAt(mGlobalRoot, FFields[mIndex].Path);
      end;
    end;
  finally
    mGlobalRoot.Free;
    mRoot.Free;
  end;
end;

function TAtlasSettingsModel.GetCount: Integer;
begin
  Result := Length(FFields);
end;

function TAtlasSettingsModel.GetField(AIndex: Integer): TAtlasSettingField;
begin
  Result := FFields[AIndex];
end;

function TAtlasSettingsModel.IndexOf(const APath: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FFields) do
  begin
    if SameText(FFields[mIndex].Path, APath) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasSettingsModel.Original(AIndex: Integer): string;
begin
  Result := FOriginal[AIndex];
end;

function TAtlasSettingsModel.Current(AIndex: Integer): string;
begin
  Result := FCurrent[AIndex];
end;

function TAtlasSettingsModel.Inherited_(AIndex: Integer): string;
begin
  Result := FInherited[AIndex];
end;

function TAtlasSettingsModel.Fallback(AIndex: Integer): string;
begin
  Result := FInherited[AIndex];
  if Result = '' then
  begin
    Result := FFields[AIndex].DefaultJson;
  end;
end;

function TAtlasSettingsModel.Effective(AIndex: Integer): string;
begin
  Result := FCurrent[AIndex];
  if Result = '' then
  begin
    Result := Fallback(AIndex);
  end;
end;

function TAtlasSettingsModel.Origin(AIndex: Integer): TAtlasSettingOrigin;
begin
  if FCurrent[AIndex] <> '' then
  begin
    if FGlobal then
    begin
      Result := TAtlasSettingOrigin.Global;
    end
    else
    begin
      Result := TAtlasSettingOrigin.Project;
    end;
  end
  else if FInherited[AIndex] <> '' then
  begin
    Result := TAtlasSettingOrigin.Global;
  end
  else
  begin
    Result := TAtlasSettingOrigin.Default_;
  end;
end;

function TAtlasSettingsModel.Typed(AIndex: Integer): Boolean;
begin
  Result := (FFields[AIndex].Kind <> TAtlasSettingKind.Complex) and FFields[AIndex].Accepts(FOriginal[AIndex]) and
    FFields[AIndex].Accepts(Fallback(AIndex));
end;

procedure TAtlasSettingsModel.SetValue(AIndex: Integer; const AJson: string);
begin
  FCurrent[AIndex] := AJson;
end;

procedure TAtlasSettingsModel.Reset(AIndex: Integer);
begin
  FCurrent[AIndex] := '';
end;

procedure TAtlasSettingsModel.SetPath(const APath, AJson: string);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FPaths) do
  begin
    if SameText(FPaths[mIndex].Key, APath) then
    begin
      FPaths[mIndex].Value := AJson;
      Exit;
    end;
  end;
  FPaths := FPaths + [TPair<string, string>.Create(APath, AJson)];
end;

function TAtlasSettingsModel.Changes: TArray<TPair<string, string>>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(FFields) do
  begin
    if FCurrent[mIndex] <> FOriginal[mIndex] then
    begin
      Result := Result + [TPair<string, string>.Create(FFields[mIndex].Path, FCurrent[mIndex])];
    end;
  end;
  Result := Result + FPaths;
end;

function TAtlasSettingsModel.Modified: Boolean;
begin
  Result := Length(Changes) > 0;
end;

function TAtlasSettingsModel.ResultText: string;
var
  mPending: TArray<TPair<string, string>>;
begin
  mPending := Changes;
  if Length(mPending) = 0 then
  begin
    Exit(FText);
  end;
  Result := TAtlasJsonText.ApplyChanges(FText, mPending);
end;

{ TAtlasSettingsFiles }

class function TAtlasSettingsFiles.GlobalFile(const AAppData: string): string;
begin
  Result := '';
  if AAppData <> '' then
  begin
    Result := TPath.Combine(TPath.Combine(AAppData, cGlobalFolder), cGlobalName);
  end;
end;

class function TAtlasSettingsFiles.ProjectFile(const AProject: string): string;
begin
  Result := '';
  if AProject <> '' then
  begin
    Result := TPath.Combine(ExtractFileDir(AProject), cProjectName);
  end;
end;

end.
