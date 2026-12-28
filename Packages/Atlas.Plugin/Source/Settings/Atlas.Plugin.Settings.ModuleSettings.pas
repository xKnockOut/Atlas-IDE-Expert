/// <summary>Grundlage für die Einstellungen eines Moduls: ein Record mit den Feldern, gelesen und geschrieben über
/// TAtlasPluginSettings.</summary>
/// <remarks>
/// Ein Modul leitet je Feature eine Klasse ab und überschreibt Exchange (Feld zu Registry-Name) und Normalize
/// (Grenzen). Die Vorgaben kommen aus dem Schema (TAtlasModuleValues.Defaults) und stehen nirgends ein zweites Mal.
/// Verwender rufen nur Klassenmethoden auf; ein Objekt legt allein AddRule an.
/// </remarks>
unit Atlas.Plugin.Settings.ModuleSettings;

interface

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleValues,
  Atlas.Plugin.Settings.Values;

type
  /// <summary>Prüfung eines Moduls hinter TAtlasModuleSettings.AddRule.</summary>
  IAtlasModuleSettingsRule = interface
    ['{6F248FED-D081-45EA-8A1E-589520752EC1}']
    /// <summary>Bringt die Werte des Moduls in AValues in ihre Grenzen.</summary>
    procedure NormalizeIn(var AValues: TAtlasModuleValues);
  end;

  /// <summary>Zugang zu den Einstellungen T eines Moduls.</summary>
  TAtlasModuleSettings<T: record> = class(TInterfacedObject, IAtlasModuleSettingsRule)
  private class var
    FCopy: T;
    FRevision: Cardinal;
    FGeneration: Cardinal;
    FCopied: Boolean;
  private
    /// <summary>Darf die Kopie benutzt werden? Ohne Revision ist eine Änderung nicht zu erkennen, und die Kopie
    /// gehört dem Hauptthread.</summary>
    class function CanUseCopy: Boolean; static;
    /// <summary>Werte aus AValues, in ihre Grenzen gebracht.</summary>
    class function ReadFrom(const AValues: TAtlasModuleValues): T;
    /// <summary>ASettings, in ihre Grenzen gebracht, in AValues ablegen; die übrigen Werte bleiben.</summary>
    class procedure WriteInto(const ASettings: T; var AValues: TAtlasModuleValues);
    /// <summary>Bringt die Werte in AValues in ihre Grenzen.</summary>
    procedure NormalizeIn(var AValues: TAtlasModuleValues);
  public
    /// <summary>Werte über AIo lesen bzw. schreiben, jeden unter seinem Registry-Namen.</summary>
    class procedure Exchange(var AValues: T; const AIo: TAtlasSettingsExchange); virtual; abstract;
    /// <summary>Werte in ihre Grenzen bringen; ohne Überschreiben bleiben sie, wie sie sind.</summary>
    class procedure Normalize(var AValues: T); virtual;
    /// <summary>Vorgaben aus dem Schema.</summary>
    class function Defaults: T;
    /// <summary>Werte aus ASettings, in ihre Grenzen gebracht. Für die wirksamen Einstellungen so billig wie Current.
    /// </summary>
    class function From(const ASettings: TAtlasPluginSettings): T;
    /// <summary>Wirksame Werte (TAtlasSettings.Current). Im Hauptthread ohne erneutes Lesen, solange sich die
    /// Revision der Quelle nicht ändert.</summary>
    class function Current: T;
    /// <summary>Wirksame Einstellungen des Plugins, die das Modul mitliest, weil sie nicht ihm allein gehören
    /// (TAtlasSettings.Current).</summary>
    class function Shared: TAtlasPluginSettings;
    /// <summary>Gespeicherte Werte ohne Sitzungswerte (TAtlasSettings.Stored).</summary>
    class function Stored: T;
    /// <summary>Legt AValues, in ihre Grenzen gebracht, in ASettings ab.</summary>
    class procedure StoreIn(const AValues: T; var ASettings: TAtlasPluginSettings);
    /// <summary>Speichert AValues über den gespeicherten Einstellungen (TAtlasSettings.Update).</summary>
    class procedure Update(const AValues: T);
    /// <summary>Meldet die Grenzen für alle an, die TAtlasPluginSettings normalisieren (TAtlasModuleValueRules);
    /// gehört in
    /// den Scope des Moduls.</summary>
    class function AddRule: IAtlasRegistration;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Settings.Access;

{ TAtlasModuleSettings<T> }

class function TAtlasModuleSettings<T>.CanUseCopy: Boolean;
begin
  Result := Assigned(TAtlasSettings.Source.Revision) and (TThread.CurrentThread.ThreadID = MainThreadID);
end;

class function TAtlasModuleSettings<T>.ReadFrom(const AValues: TAtlasModuleValues): T;
begin
  Result := Default(T);
  Exchange(Result, AValues.Reader);
  Normalize(Result);
end;

class procedure TAtlasModuleSettings<T>.WriteInto(const ASettings: T; var AValues: TAtlasModuleValues);
var
  mOwn: T;
begin
  mOwn := ASettings;
  Normalize(mOwn);
  AValues.Write(
    procedure(AIo: TAtlasSettingsExchange)
    begin
      Exchange(mOwn, AIo);
    end);
end;

procedure TAtlasModuleSettings<T>.NormalizeIn(var AValues: TAtlasModuleValues);
begin
  WriteInto(ReadFrom(AValues), AValues);
end;

class procedure TAtlasModuleSettings<T>.Normalize(var AValues: T);
begin
  // Ohne Grenzen nichts zu tun.
end;

class function TAtlasModuleSettings<T>.Defaults: T;
begin
  Result := ReadFrom(TAtlasModuleValues.Defaults);
end;

class function TAtlasModuleSettings<T>.From(const ASettings: TAtlasPluginSettings): T;
begin
  if CanUseCopy and ASettings.ModuleValues.SharesWith(TAtlasSettings.CurrentRef.ModuleValues) then
  begin
    Result := Current;
  end
  else
  begin
    Result := ReadFrom(ASettings.ModuleValues);
  end;
end;

class function TAtlasModuleSettings<T>.Current: T;
var
  mRevision: Cardinal;
begin
  if not CanUseCopy then
  begin
    Result := ReadFrom(TAtlasSettings.Current.ModuleValues);
    Exit;
  end;
  mRevision := TAtlasSettings.Revision;
  if not FCopied or (mRevision <> FRevision) or (TAtlasSettings.Generation <> FGeneration) then
  begin
    FCopy := ReadFrom(TAtlasSettings.CurrentRef.ModuleValues);
    FRevision := mRevision;
    FGeneration := TAtlasSettings.Generation;
    FCopied := True;
  end;
  Result := FCopy;
end;

class function TAtlasModuleSettings<T>.Shared: TAtlasPluginSettings;
begin
  Result := TAtlasSettings.Current;
end;

class function TAtlasModuleSettings<T>.Stored: T;
begin
  Result := From(TAtlasSettings.Stored);
end;

class procedure TAtlasModuleSettings<T>.StoreIn(const AValues: T; var ASettings: TAtlasPluginSettings);
var
  mValues: TAtlasModuleValues;
begin
  mValues := ASettings.ModuleValues;
  WriteInto(AValues, mValues);
  ASettings.ModuleValues := mValues;
end;

class procedure TAtlasModuleSettings<T>.Update(const AValues: T);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Stored;
  StoreIn(AValues, mSettings);
  TAtlasSettings.Update(mSettings);
end;

class function TAtlasModuleSettings<T>.AddRule: IAtlasRegistration;
var
  mRule: IAtlasModuleSettingsRule;
begin
  // Über ein Objekt, damit die Klasse des Moduls ohne Metaklasse in der Methodenreferenz bleibt.
  mRule := Create;
  Result := TAtlasModuleValueRules.Add(
    procedure(var AValues: TAtlasModuleValues)
    begin
      mRule.NormalizeIn(AValues);
    end);
end;

end.
