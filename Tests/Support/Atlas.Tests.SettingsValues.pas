/// <summary>Einstellungen im Speicher für Tests (IAtlasSettingsValues), ohne Registry und Fenster.</summary>
unit Atlas.Tests.SettingsValues;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Settings.Contract.Store;

type
  /// <summary>Werte als Texte je Schlüssel; ohne Eintrag '' bzw. 0 und False.</summary>
  TFakeSettingsValues = class(TInterfacedObject, IAtlasSettingsValues)
  private
    FValues: TDictionary<string, string>;
  public
    constructor Create;
    destructor Destroy; override;
    { IAtlasSettingsValues }
    /// <inheritdoc/>
    function Contains(const AKey: string): Boolean;
    /// <inheritdoc/>
    function ReadBoolean(const AKey: string): Boolean;
    /// <inheritdoc/>
    function ReadInteger(const AKey: string): Integer;
    /// <inheritdoc/>
    function ReadString(const AKey: string): string;
    /// <inheritdoc/>
    procedure WriteBoolean(const AKey: string; AValue: Boolean);
    /// <inheritdoc/>
    procedure WriteInteger(const AKey: string; AValue: Integer);
    /// <inheritdoc/>
    procedure WriteString(const AKey, AValue: string);
    /// <inheritdoc/>
    procedure Reset(const AKey: string);
    /// <inheritdoc/>
    function StoredKeys: TArray<string>;
  end;

implementation

uses
  System.SysUtils;

{ TFakeSettingsValues }

constructor TFakeSettingsValues.Create;
begin
  inherited Create;
  FValues := TDictionary<string, string>.Create;
end;

destructor TFakeSettingsValues.Destroy;
begin
  FreeAndNil(FValues);
  inherited Destroy;
end;

function TFakeSettingsValues.Contains(const AKey: string): Boolean;
begin
  Result := FValues.ContainsKey(AKey);
end;

function TFakeSettingsValues.ReadBoolean(const AKey: string): Boolean;
begin
  Result := ReadInteger(AKey) <> 0;
end;

function TFakeSettingsValues.ReadInteger(const AKey: string): Integer;
begin
  Result := StrToIntDef(ReadString(AKey), 0);
end;

function TFakeSettingsValues.ReadString(const AKey: string): string;
begin
  if not FValues.TryGetValue(AKey, Result) then
  begin
    Result := '';
  end;
end;

procedure TFakeSettingsValues.WriteBoolean(const AKey: string; AValue: Boolean);
begin
  WriteInteger(AKey, Ord(AValue));
end;

procedure TFakeSettingsValues.WriteInteger(const AKey: string; AValue: Integer);
begin
  WriteString(AKey, IntToStr(AValue));
end;

procedure TFakeSettingsValues.WriteString(const AKey, AValue: string);
begin
  FValues.AddOrSetValue(AKey, AValue);
end;

procedure TFakeSettingsValues.Reset(const AKey: string);
begin
  FValues.Remove(AKey);
end;

function TFakeSettingsValues.StoredKeys: TArray<string>;
begin
  Result := FValues.Keys.ToArray;
end;

end.
