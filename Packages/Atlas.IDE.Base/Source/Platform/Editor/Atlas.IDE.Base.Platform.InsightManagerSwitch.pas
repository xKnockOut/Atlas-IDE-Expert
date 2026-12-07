unit Atlas.IDE.Base.Platform.InsightManagerSwitch;

// Code-Insight-Manager der IDE für Pascal in der Registry: Wert Insight Manager unter
// <Basisschlüssel>\Editor\Source Options\Borland.EditOptions.Pascal. Der Merker IdeInsightManagerSwitched <Version>
// unter HKCU\Software\Atlas\IdePlugin hält fest, dass Atlas umgestellt hat. Was umgestellt wird, entscheidet
// TAtlasInsightManagerChoice. Die IDE liest den Wert beim Start, eine Änderung wirkt ab dem nächsten Start.

interface

type
  TAtlasIdeInsightManagerSwitch = class
  public
    /// <summary>Gewählten Manager und Merker lesen; False ohne IDE, ohne Wert oder ohne Zugriff.</summary>
    class function Read(out AManager: string; out ASwitchedByAtlas: Boolean): Boolean; static;
    /// <summary>Manager (nur bei Änderung) und Merker schreiben; True, wenn der Manager geschrieben wurde.</summary>
    class function Write(const AManager: string; ASwitchedByAtlas: Boolean): Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Win.Registry,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.ToolsApi.Environment.Registry;

const
  cOptionsKey = '\Editor\Source Options\Borland.EditOptions.Pascal';
  cManagerValue = 'Insight Manager';
  cMarker = 'IdeInsightManagerSwitched ';

/// <summary>Merker je Version: Eine zweite installierte IDE soll nicht zurückstellen, was Atlas in dieser
/// umgestellt hat.</summary>
function MarkerName(const ABaseKey: string): string;
begin
  Result := cMarker + ExtractFileName(ExcludeTrailingPathDelimiter(ABaseKey));
end;

{ TAtlasIdeInsightManagerSwitch }

class function TAtlasIdeInsightManagerSwitch.Read(out AManager: string; out ASwitchedByAtlas: Boolean): Boolean;
var
  mBaseKey, mMarker: string;
  mRegistry: TRegistry;
begin
  Result := False;
  AManager := '';
  ASwitchedByAtlas := False;
  mBaseKey := TAtlasIdeRegistry.BaseKey;
  if mBaseKey = '' then
  begin
    Exit;
  end;
  mMarker := MarkerName(mBaseKey);
  mRegistry := TRegistry.Create(KEY_READ);
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    try
      // Ohne Wert gilt die Vorgabe der IDE; die kennt Atlas nicht.
      if mRegistry.OpenKey(mBaseKey + cOptionsKey, False) and mRegistry.ValueExists(cManagerValue) then
      begin
        AManager := mRegistry.ReadString(cManagerValue);
        Result := True;
      end;
      mRegistry.CloseKey;
      ASwitchedByAtlas := mRegistry.OpenKey(cAtlasRegistryKey, False) and mRegistry.ValueExists(mMarker) and
        (mRegistry.ReadInteger(mMarker) <> 0);
      mRegistry.CloseKey;
    except
      on ERegistryException do
        Result := False;
    end;
  finally
    mRegistry.Free;
  end;
end;

class function TAtlasIdeInsightManagerSwitch.Write(const AManager: string; ASwitchedByAtlas: Boolean): Boolean;
var
  mBaseKey: string;
  mRegistry: TRegistry;
begin
  Result := False;
  mBaseKey := TAtlasIdeRegistry.BaseKey;
  if mBaseKey = '' then
  begin
    Exit;
  end;
  mRegistry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    try
      if mRegistry.OpenKey(mBaseKey + cOptionsKey, False) then
      begin
        if mRegistry.ReadString(cManagerValue) <> AManager then
        begin
          mRegistry.WriteString(cManagerValue, AManager);
          Result := True;
        end;
      end;
      mRegistry.CloseKey;
      if mRegistry.OpenKey(cAtlasRegistryKey, True) then
      begin
        mRegistry.WriteInteger(MarkerName(mBaseKey), Ord(ASwitchedByAtlas));
      end;
      mRegistry.CloseKey;
    except
      // Ohne Schreibrecht bleibt die IDE, wie sie ist.
      on ERegistryException do
        Result := False;
    end;
  finally
    mRegistry.Free;
  end;
end;

end.
