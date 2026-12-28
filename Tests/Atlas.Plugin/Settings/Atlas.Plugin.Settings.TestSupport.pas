unit Atlas.Plugin.Settings.TestSupport;

// Gemeinsame Hilfen der Einstellungs-Tests (Atlas.Plugin.Settings.*.Tests).

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings,
  Atlas.Plugin.Settings.Values;

type
  /// <summary>Einstellungsspeicher im Speicher statt in der Registry.</summary>
  TMemoryStore = class(TInterfacedObject, IAtlasSettingsStore)
  protected
    FValues: TDictionary<string, Integer>;
    FStrings: TDictionary<string, string>;
  public
    constructor Create;
    destructor Destroy; override;
    function ReadInteger(const AName: string; ADefault: Integer): Integer;
    procedure WriteInteger(const AName: string; AValue: Integer); virtual;
    function ReadString(const AName, ADefault: string): string;
    procedure WriteString(const AName, AValue: string);
  end;

  /// <summary>
  ///   Einstellungsspeicher im Speicher, der wie die Registry alles als Text ablegt: Zahlen lassen sich auch als
  ///   Text lesen und umgekehrt.
  /// </summary>
  TTextStore = class(TInterfacedObject, IAtlasSettingsStore)
  private
    FValues: TDictionary<string, string>;
  public
    constructor Create;
    destructor Destroy; override;
    function ReadInteger(const AName: string; ADefault: Integer): Integer;
    procedure WriteInteger(const AName: string; AValue: Integer);
    function ReadString(const AName, ADefault: string): string;
    procedure WriteString(const AName, AValue: string);
  end;

  /// <summary>Prüfung einer Settings-Unit eines Moduls mit dem Record T.</summary>
  TModuleSettingsCheck<T: record> = class
  public
    /// <summary>Befunde zu ASettings, je Zeile einer; '' ohne Befund. Geprüft wird: Jeder Name steht im Schema,
    /// gehört einem Modul und kommt einmal vor; Normalize lässt die Vorgaben stehen. ASettings gibt die Prüfung
    /// frei.</summary>
    class function Faults(ASettings: TAtlasModuleSettings<T>): string; static;
  end;

/// <summary>Hilfe von TModuleSettingsCheck: Befunde aus den Zeilen vor und nach Normalize.</summary>
function CompareWritten(const ABefore, AAfter: TArray<string>): string;
/// <summary>Hilfe von TModuleSettingsCheck: Schreibzugang, der jeden Wert als Zeile „Name=Wert“ an ALines
/// hängt.</summary>
function LineWriter(ALines: TList<string>): TAtlasSettingsExchange;
/// <summary>Einstellung AName in ASettings setzen; für Einstellungen, die einem Modul gehören und in
/// TAtlasPluginSettings kein Feld haben.</summary>
procedure PutSetting(var ASettings: TAtlasPluginSettings; const AName: string; AValue: Boolean); overload;
procedure PutSetting(var ASettings: TAtlasPluginSettings; const AName: string; AValue: Integer); overload;
procedure PutSetting(var ASettings: TAtlasPluginSettings; const AName, AValue: string); overload;
/// <summary>Schalter AName aus ASettings.</summary>
function FlagSetting(const ASettings: TAtlasPluginSettings; const AName: string): Boolean;
/// <summary>Zahl AName aus ASettings.</summary>
function NumberSetting(const ASettings: TAtlasPluginSettings; const AName: string): Integer;
/// <summary>Text AName aus ASettings.</summary>
function TextSetting(const ASettings: TAtlasPluginSettings; const AName: string): string;

implementation

uses
  Atlas.Plugin.Settings.ModuleValues;

/// <summary>ACall schreibt in die Modulwerte von ASettings.</summary>
procedure WriteModuleValue(var ASettings: TAtlasPluginSettings; const ACall: TProc<TAtlasSettingsExchange>);
var
  mValues: TAtlasModuleValues;
begin
  mValues := ASettings.ModuleValues;
  mValues.Write(ACall);
  ASettings.ModuleValues := mValues;
end;

procedure PutSetting(var ASettings: TAtlasPluginSettings; const AName: string; AValue: Boolean);
var
  mName: string;
begin
  mName := AName;
  WriteModuleValue(ASettings,
    procedure(AIo: TAtlasSettingsExchange)
    var
      mValue: Boolean;
    begin
      mValue := AValue;
      AIo.Flag(mName, mValue);
    end);
end;

procedure PutSetting(var ASettings: TAtlasPluginSettings; const AName: string; AValue: Integer);
var
  mName: string;
begin
  mName := AName;
  WriteModuleValue(ASettings,
    procedure(AIo: TAtlasSettingsExchange)
    var
      mValue: Integer;
    begin
      mValue := AValue;
      AIo.Number(mName, mValue);
    end);
end;

procedure PutSetting(var ASettings: TAtlasPluginSettings; const AName, AValue: string);
var
  mName, mText: string;
begin
  mName := AName;
  mText := AValue;
  WriteModuleValue(ASettings,
    procedure(AIo: TAtlasSettingsExchange)
    var
      mValue: string;
    begin
      mValue := mText;
      AIo.Text(mName, mValue);
    end);
end;

function FlagSetting(const ASettings: TAtlasPluginSettings; const AName: string): Boolean;
begin
  Result := False;
  ASettings.ModuleValues.Reader.Flag(AName, Result);
end;

function NumberSetting(const ASettings: TAtlasPluginSettings; const AName: string): Integer;
begin
  Result := 0;
  ASettings.ModuleValues.Reader.Number(AName, Result);
end;

function TextSetting(const ASettings: TAtlasPluginSettings; const AName: string): string;
begin
  Result := '';
  ASettings.ModuleValues.Reader.Text(AName, Result);
end;

function CompareWritten(const ABefore, AAfter: TArray<string>): string;
var
  mOpen: TDictionary<string, Boolean>;
  mFaults: TArray<string>;
  mName: string;
  mIndex: Integer;
begin
  mFaults := nil;
  mOpen := TDictionary<string, Boolean>.Create;
  try
    for mName in TAtlasModuleValues.Names do
    begin
      mOpen.Add(mName, True);
    end;
    for mIndex := 0 to High(ABefore) do
    begin
      mName := ABefore[mIndex].Substring(0, ABefore[mIndex].IndexOf('='));
      if not mOpen.ContainsKey(mName) then
      begin
        mFaults := mFaults + [mName + ': unbekannt oder doppelt'];
      end;
      mOpen.Remove(mName);
      if ABefore[mIndex] <> AAfter[mIndex] then
      begin
        mFaults := mFaults + [ABefore[mIndex] + ' wird ' + AAfter[mIndex]];
      end;
    end;
  finally
    mOpen.Free;
  end;
  Result := string.Join(#10, mFaults);
end;

function LineWriter(ALines: TList<string>): TAtlasSettingsExchange;
var
  mIo: TAtlasSettingsIo;
begin
  mIo := Default(TAtlasSettingsIo);
  mIo.WriteInteger :=
    procedure(const AName: string; AValue: Integer)
    begin
      ALines.Add(AName + '=' + IntToStr(AValue));
    end;
  mIo.WriteString :=
    procedure(const AName, AValue: string)
    begin
      ALines.Add(AName + '=' + AValue);
    end;
  Result := TAtlasSettingsExchange.Writer(mIo);
end;

{ TModuleSettingsCheck<T> }

class function TModuleSettingsCheck<T>.Faults(ASettings: TAtlasModuleSettings<T>): string;
var
  mLines: TList<string>;
  mBefore: TArray<string>;
  mValues: T;
begin
  mLines := TList<string>.Create;
  try
    mValues := ASettings.Defaults;
    ASettings.Exchange(mValues, LineWriter(mLines));
    mBefore := mLines.ToArray;
    mLines.Clear;
    ASettings.Normalize(mValues);
    ASettings.Exchange(mValues, LineWriter(mLines));
    Result := CompareWritten(mBefore, mLines.ToArray);
  finally
    mLines.Free;
    ASettings.Free;
  end;
end;

{ TMemoryStore }

constructor TMemoryStore.Create;
begin
  inherited Create;
  FValues := TDictionary<string, Integer>.Create;
  FStrings := TDictionary<string, string>.Create;
end;

destructor TMemoryStore.Destroy;
begin
  FStrings.Free;
  FValues.Free;
  inherited Destroy;
end;

function TMemoryStore.ReadInteger(const AName: string; ADefault: Integer): Integer;
begin
  if not FValues.TryGetValue(AName, Result) then
  begin
    Result := ADefault;
  end;
end;

procedure TMemoryStore.WriteInteger(const AName: string; AValue: Integer);
begin
  FValues.AddOrSetValue(AName, AValue);
end;

function TMemoryStore.ReadString(const AName, ADefault: string): string;
begin
  if not FStrings.TryGetValue(AName, Result) then
  begin
    Result := ADefault;
  end;
end;

procedure TMemoryStore.WriteString(const AName, AValue: string);
begin
  FStrings.AddOrSetValue(AName, AValue);
end;

{ TTextStore }

constructor TTextStore.Create;
begin
  inherited Create;
  FValues := TDictionary<string, string>.Create;
end;

destructor TTextStore.Destroy;
begin
  FValues.Free;
  inherited Destroy;
end;

function TTextStore.ReadInteger(const AName: string; ADefault: Integer): Integer;
var
  mText: string;
begin
  Result := ADefault;
  if FValues.TryGetValue(AName, mText) then
  begin
    Result := StrToIntDef(mText, ADefault);
  end;
end;

procedure TTextStore.WriteInteger(const AName: string; AValue: Integer);
begin
  FValues.AddOrSetValue(AName, IntToStr(AValue));
end;

function TTextStore.ReadString(const AName, ADefault: string): string;
begin
  if not FValues.TryGetValue(AName, Result) then
  begin
    Result := ADefault;
  end;
end;

procedure TTextStore.WriteString(const AName, AValue: string);
begin
  FValues.AddOrSetValue(AName, AValue);
end;

end.
