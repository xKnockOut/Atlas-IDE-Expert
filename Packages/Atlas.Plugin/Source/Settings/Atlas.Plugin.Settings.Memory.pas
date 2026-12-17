/// <summary>Einstellungen im Arbeitsspeicher unter ihren Registry-Namen, ohne Groß-/Kleinschreibung.</summary>
/// <remarks>
/// Einstellungen im Arbeitsspeicher (#722, #2929): Werte unter den Namen, die TAtlasPluginSettings.SaveTo schreibt,
/// ohne Groß-/Kleinschreibung wie in der Registry, Namen in der Reihenfolge des ersten Schreibens. Grundlage von
/// TAtlasMemorySettingsStore (Atlas.Plugin.Settings.History) und von Teilen ohne Base, die eine Einstellung über ihren
/// Namen lesen oder umschalten (Atlas.Plugin.Editor.Hide).
/// </remarks>
unit Atlas.Plugin.Settings.Memory;

interface

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.Values;

type
  TAtlasSettingsMemory = class
  private
    FIntegers: TDictionary<string, Integer>;
    FStrings: TDictionary<string, string>;
    FNames: TList<string>;
    /// <summary>Namen in FNames, klein geschrieben: Remember prüft in konstanter Zeit statt mit IndexOf.</summary>
    FKnown: TDictionary<string, Byte>;
    /// <summary>AName (mit ALower klein geschrieben) beim ersten Schreiben in die Liste der Namen.</summary>
    procedure Remember(const AName, ALower: string);
  public
    /// <summary>Leerer Speicher.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Speicher mit den Werten von ASettings; der Aufrufer gibt ihn frei.</summary>
    class function FromSettings(const ASettings: TAtlasPluginSettings): TAtlasSettingsMemory; static;
    /// <summary>Werte von ASettings als eingerücktes JSON (Fehlerbericht, Diagnosemodus).</summary>
    class function JsonOf(const ASettings: TAtlasPluginSettings): string; static;
    /// <summary>Zahl unter AName; ADefault ohne Zahl.</summary>
    function ReadInteger(const AName: string; ADefault: Integer): Integer;
    /// <summary>Zahl AValue unter AName speichern.</summary>
    procedure WriteInteger(const AName: string; AValue: Integer);
    /// <summary>Text unter AName; ADefault ohne Text.</summary>
    function ReadString(const AName, ADefault: string): string;
    /// <summary>Text AValue unter AName speichern.</summary>
    procedure WriteString(const AName, AValue: string);
    /// <summary>Steht unter AName eine Zahl?</summary>
    function HasInteger(const AName: string): Boolean;
    /// <summary>Alle Namen in der Reihenfolge des ersten Schreibens.</summary>
    function Names: TArray<string>;
    /// <summary>Wert als Text (Zahl bzw. String) für Vergleiche; '' ohne.</summary>
    function Text(const AName: string): string;
    /// <summary>{"Name": Zahl | "Text", …}; der Aufrufer gibt es frei.</summary>
    function ToJson: TJSONObject;
    /// <summary>Werte aus ToJson; Unbekanntes wird übersprungen.</summary>
    procedure FromJson(AValues: TJSONObject);
    /// <summary>Steht unter AName ein Wert (Zahl oder Text)?</summary>
    function Contains(const AName: string): Boolean;
    /// <summary>Wert unter AName entfernen; ohne Wert nichts.</summary>
    procedure Remove(const AName: string);
    /// <summary>Lesen und Schreiben für TAtlasPluginSettings.LoadFrom/SaveTo; gilt, solange der Speicher lebt.
    /// </summary>
    function Io: TAtlasSettingsIo;
  end;

implementation

{ TAtlasSettingsMemory }

constructor TAtlasSettingsMemory.Create;
begin
  inherited Create;
  FIntegers := TDictionary<string, Integer>.Create;
  FStrings := TDictionary<string, string>.Create;
  FNames := TList<string>.Create;
  FKnown := TDictionary<string, Byte>.Create;
end;

destructor TAtlasSettingsMemory.Destroy;
begin
  FKnown.Free;
  FNames.Free;
  FStrings.Free;
  FIntegers.Free;
  inherited;
end;

class function TAtlasSettingsMemory.FromSettings(const ASettings: TAtlasPluginSettings): TAtlasSettingsMemory;
var
  mCopy: TAtlasPluginSettings;
begin
  Result := TAtlasSettingsMemory.Create;
  try
    mCopy := ASettings;
    mCopy.SaveTo(Result.Io);
  except
    Result.Free;
    raise;
  end;
end;

class function TAtlasSettingsMemory.JsonOf(const ASettings: TAtlasPluginSettings): string;
var
  mMemory: TAtlasSettingsMemory;
  mValues: TJSONObject;
begin
  mMemory := FromSettings(ASettings);
  try
    mValues := mMemory.ToJson;
    try
      Result := mValues.Format(2);
    finally
      mValues.Free;
    end;
  finally
    mMemory.Free;
  end;
end;

procedure TAtlasSettingsMemory.Remember(const AName, ALower: string);
begin
  // Vorher TList.IndexOf je Schreiben: Speichern aller Einstellungen (FromSettings, rund tausend Namen) war
  // quadratisch und kostete im Hauptthread je Aufruf spürbar Zeit (Hänger beim Speichern der Einstellungen).
  if not FKnown.ContainsKey(ALower) then
  begin
    FKnown.Add(ALower, 0);
    FNames.Add(AName);
  end;
end;

function TAtlasSettingsMemory.ReadInteger(const AName: string; ADefault: Integer): Integer;
begin
  if not FIntegers.TryGetValue(LowerCase(AName), Result) then
  begin
    Result := ADefault;
  end;
end;

procedure TAtlasSettingsMemory.WriteInteger(const AName: string; AValue: Integer);
var
  mLower: string;
begin
  mLower := LowerCase(AName);
  FIntegers.AddOrSetValue(mLower, AValue);
  Remember(AName, mLower);
end;

function TAtlasSettingsMemory.ReadString(const AName, ADefault: string): string;
begin
  if not FStrings.TryGetValue(LowerCase(AName), Result) then
  begin
    Result := ADefault;
  end;
end;

procedure TAtlasSettingsMemory.WriteString(const AName, AValue: string);
var
  mLower: string;
begin
  mLower := LowerCase(AName);
  FStrings.AddOrSetValue(mLower, AValue);
  Remember(AName, mLower);
end;

function TAtlasSettingsMemory.HasInteger(const AName: string): Boolean;
begin
  Result := FIntegers.ContainsKey(LowerCase(AName));
end;

function TAtlasSettingsMemory.Names: TArray<string>;
begin
  Result := FNames.ToArray;
end;

function TAtlasSettingsMemory.Text(const AName: string): string;
var
  mValue: Integer;
begin
  if FIntegers.TryGetValue(LowerCase(AName), mValue) then
  begin
    Result := IntToStr(mValue);
  end
  else if not FStrings.TryGetValue(LowerCase(AName), Result) then
  begin
    Result := '';
  end;
end;

function TAtlasSettingsMemory.ToJson: TJSONObject;
var
  mName: string;
  mValue: Integer;
begin
  Result := TJSONObject.Create;
  for mName in FNames do
  begin
    if FIntegers.TryGetValue(LowerCase(mName), mValue) then
    begin
      Result.AddPair(mName, TJSONNumber.Create(mValue));
    end
    else
    begin
      Result.AddPair(mName, TJSONString.Create(ReadString(mName, '')));
    end;
  end;
end;

procedure TAtlasSettingsMemory.FromJson(AValues: TJSONObject);
var
  mPair: TJSONPair;
begin
  if AValues = nil then
  begin
    Exit;
  end;
  for mPair in AValues do
  begin
    if mPair.JsonValue is TJSONNumber then
    begin
      WriteInteger(mPair.JsonString.Value, TJSONNumber(mPair.JsonValue).AsInt);
    end
    else if mPair.JsonValue is TJSONString then
    begin
      WriteString(mPair.JsonString.Value, TJSONString(mPair.JsonValue).Value);
    end;
  end;
end;

function TAtlasSettingsMemory.Contains(const AName: string): Boolean;
begin
  Result := FIntegers.ContainsKey(LowerCase(AName)) or FStrings.ContainsKey(LowerCase(AName));
end;

procedure TAtlasSettingsMemory.Remove(const AName: string);
var
  mIndex: Integer;
begin
  FIntegers.Remove(LowerCase(AName));
  FStrings.Remove(LowerCase(AName));
  FKnown.Remove(LowerCase(AName));
  for mIndex := FNames.Count - 1 downto 0 do
  begin
    if SameText(FNames[mIndex], AName) then
    begin
      FNames.Delete(mIndex);
    end;
  end;
end;

function TAtlasSettingsMemory.Io: TAtlasSettingsIo;
var
  mSelf: TAtlasSettingsMemory;
begin
  mSelf := Self;
  Result.ReadInteger :=
    function(const AName: string; ADefault: Integer): Integer
    begin
      Result := mSelf.ReadInteger(AName, ADefault);
    end;
  Result.WriteInteger :=
    procedure(const AName: string; AValue: Integer)
    begin
      mSelf.WriteInteger(AName, AValue);
    end;
  Result.ReadString :=
    function(const AName, ADefault: string): string
    begin
      Result := mSelf.ReadString(AName, ADefault);
    end;
  Result.WriteString :=
    procedure(const AName, AValue: string)
    begin
      mSelf.WriteString(AName, AValue);
    end;
end;

end.
