/// <summary>Code-Insight-Manager der IDE und Merker von Atlas in der Registry, mit ausdrücklichen Schlüsseln.</summary>
/// <remarks>
/// Code-Insight-Manager der IDE und Merker von Atlas in der Registry unter HKCU, mit ausdrücklichen Schlüsseln (ohne
/// die laufende IDE, damit es sich prüfen lässt): Wert Insight Manager im Optionsschlüssel der IDE, Merker im
/// Schlüssel von Atlas. Die Schlüssel der laufenden IDE setzt TAtlasIdeInsightManagerSwitch ein.
/// Der Merker folgt dem Manager: Er wird nur geschrieben, wenn der Manager danach wirklich so steht wie verlangt.
/// Fehlt der Optionsschlüssel der IDE oder lässt er sich nicht schreiben, bleibt auch der Merker, wie er war;
/// sonst hieße es „Atlas hat umgestellt“, obwohl nichts umgestellt ist.</remarks>
unit Atlas.IDE.Base.Platform.InsightManagerStore;

interface

type
  TAtlasInsightManagerStore = class
  public const
    /// <summary>Wert des gewählten Managers im Optionsschlüssel der IDE.</summary>
    cManagerValue = 'Insight Manager';
  public
    /// <summary>Gewählten Manager aus AOptionsKey und Merker AMarker aus AMarkerKey lesen; False ohne Wert oder
    /// ohne Zugriff.</summary>
    class function Read(const AOptionsKey, AMarkerKey, AMarker: string; out AManager: string;
      out ASwitchedByAtlas: Boolean): Boolean; static;
    /// <summary>Manager (nur bei Änderung) und Merker schreiben; True, wenn der Manager geschrieben wurde. Ohne
    /// AOptionsKey oder ohne Schreibrecht bleibt auch der Merker unverändert.</summary>
    class function Write(const AOptionsKey, AMarkerKey, AMarker, AManager: string;
      ASwitchedByAtlas: Boolean): Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Win.Registry;

{ TAtlasInsightManagerStore }

class function TAtlasInsightManagerStore.Read(const AOptionsKey, AMarkerKey, AMarker: string; out AManager: string;
  out ASwitchedByAtlas: Boolean): Boolean;
var
  mRegistry: TRegistry;
begin
  Result := False;
  AManager := '';
  ASwitchedByAtlas := False;
  mRegistry := TRegistry.Create(KEY_READ);
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    try
      // Ohne Wert gilt die Vorgabe der IDE; die kennt Atlas nicht.
      if mRegistry.OpenKey(AOptionsKey, False) and mRegistry.ValueExists(cManagerValue) then
      begin
        AManager := mRegistry.ReadString(cManagerValue);
        Result := True;
      end;
      mRegistry.CloseKey;
      ASwitchedByAtlas := mRegistry.OpenKey(AMarkerKey, False) and mRegistry.ValueExists(AMarker) and
        (mRegistry.ReadInteger(AMarker) <> 0);
      mRegistry.CloseKey;
    except
      on ERegistryException do
        Result := False;
    end;
  finally
    mRegistry.Free;
  end;
end;

class function TAtlasInsightManagerStore.Write(const AOptionsKey, AMarkerKey, AMarker, AManager: string;
  ASwitchedByAtlas: Boolean): Boolean;
var
  mRegistry: TRegistry;
  mManagerSet: Boolean;
begin
  Result := False;
  mManagerSet := False;
  mRegistry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    try
      if mRegistry.OpenKey(AOptionsKey, False) then
      begin
        if mRegistry.ReadString(cManagerValue) <> AManager then
        begin
          mRegistry.WriteString(cManagerValue, AManager);
          Result := True;
        end;
        mManagerSet := True;
      end;
      mRegistry.CloseKey;
      // Nur wenn der Manager jetzt so steht wie verlangt: Der Merker darf nichts behaupten, was nicht geschah.
      if mManagerSet and mRegistry.OpenKey(AMarkerKey, True) then
      begin
        mRegistry.WriteInteger(AMarker, Ord(ASwitchedByAtlas));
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
