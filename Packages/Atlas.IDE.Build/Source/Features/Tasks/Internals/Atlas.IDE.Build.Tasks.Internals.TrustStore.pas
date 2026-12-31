/// <summary>Ablage der Zustimmungen zu selbst startenden Projektaufgaben, im Speicher und in einer Datei.</summary>
/// <remarks>
/// Die Zustimmung gilt je Benutzer und Projekt (F-13); die Datei liegt im Benutzerprofil
/// (TAtlasTaskTrust.StoreFile, Atlas.IDE.Build.Tasks.Providers.Trust), nie im Projektordner.</remarks>
unit Atlas.IDE.Build.Tasks.Internals.TrustStore;

interface

uses
  System.Generics.Collections;

type
  /// <summary>Ablage der Zustimmungen je Benutzer. AProject ist der Schlüssel des Projekts (.dproj, '' ohne).
  /// </summary>
  IAtlasTaskTrustStore = interface
    ['{6E0B3C55-2B7F-4C63-9C0E-7A3F2D1B9E41}']
    /// <summary>Hat der Benutzer die Aufgabe mit dem Fingerabdruck AFingerprint im Projekt AProject erlaubt?</summary>
    function Allowed(const AProject, AFingerprint: string): Boolean;
    /// <summary>Hat der Benutzer selbst startende Aufgaben im Projekt AProject abgelehnt?</summary>
    function Refused(const AProject: string): Boolean;
    /// <summary>Erlaubt die Aufgabe mit dem Fingerabdruck AFingerprint im Projekt AProject.</summary>
    procedure Allow(const AProject, AFingerprint: string);
    /// <summary>Lehnt selbst startende Aufgaben im Projekt AProject ab.</summary>
    procedure Refuse(const AProject: string);
  end;

  /// <summary>Ablage im Speicher; Grundlage der Dateiablage und für Tests.</summary>
  TAtlasTaskTrustMemoryStore = class(TInterfacedObject, IAtlasTaskTrustStore)
  private
    FAllowed: TDictionary<string, Boolean>;
    FRefused: TDictionary<string, Boolean>;
  protected
    /// <summary>Nach jeder Änderung; die Dateiablage schreibt hier.</summary>
    procedure Changed; virtual;
    /// <summary>Schlüssel des Projekts AProject (klein geschrieben).</summary>
    class function KeyOf(const AProject: string): string; static;
  public
    /// <summary>Legt eine leere Ablage an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function Allowed(const AProject, AFingerprint: string): Boolean;
    /// <inheritdoc/>
    function Refused(const AProject: string): Boolean;
    /// <inheritdoc/>
    procedure Allow(const AProject, AFingerprint: string);
    /// <inheritdoc/>
    procedure Refuse(const AProject: string);
    /// <summary>Als JSON: {"allowed": ["projekt|fingerabdruck", ...], "refused": ["projekt", ...]}.</summary>
    function ToJson: string;
    /// <summary>Aus JSON übernehmen; False, wenn der Text unbrauchbar ist.</summary>
    function FromJson(const AText: string): Boolean;
  end;

  /// <summary>Ablage in einer Datei im Benutzerprofil (TAtlasTaskTrust.StoreFile).</summary>
  TAtlasTaskTrustFileStore = class(TAtlasTaskTrustMemoryStore)
  private
    FFileName: string;
    FKept: string;
  protected
    procedure Changed; override;
  public
    /// <summary>Ablage in der Datei AFileName; lädt sie, wenn es sie gibt.</summary>
    constructor Create(const AFileName: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Files.DataFile;

const
  cStoreWhat = 'Zustimmung zu Projektaufgaben';

{ TAtlasTaskTrustMemoryStore }

constructor TAtlasTaskTrustMemoryStore.Create;
begin
  inherited Create;
  FAllowed := TDictionary<string, Boolean>.Create;
  FRefused := TDictionary<string, Boolean>.Create;
end;

destructor TAtlasTaskTrustMemoryStore.Destroy;
begin
  FreeAndNil(FRefused);
  FreeAndNil(FAllowed);
  inherited Destroy;
end;

procedure TAtlasTaskTrustMemoryStore.Changed;
begin
end;

class function TAtlasTaskTrustMemoryStore.KeyOf(const AProject: string): string;
begin
  Result := LowerCase(AProject);
end;

function TAtlasTaskTrustMemoryStore.Allowed(const AProject, AFingerprint: string): Boolean;
begin
  Result := FAllowed.ContainsKey(KeyOf(AProject) + '|' + AFingerprint);
end;

function TAtlasTaskTrustMemoryStore.Refused(const AProject: string): Boolean;
begin
  Result := FRefused.ContainsKey(KeyOf(AProject));
end;

procedure TAtlasTaskTrustMemoryStore.Allow(const AProject, AFingerprint: string);
begin
  FAllowed.AddOrSetValue(KeyOf(AProject) + '|' + AFingerprint, True);
  Changed;
end;

procedure TAtlasTaskTrustMemoryStore.Refuse(const AProject: string);
begin
  FRefused.AddOrSetValue(KeyOf(AProject), True);
  Changed;
end;

/// <summary>Schlüssel von ADictionary sortiert (stabile Datei).</summary>
function SortedKeys(ADictionary: TDictionary<string, Boolean>): TArray<string>;
begin
  Result := ADictionary.Keys.ToArray;
  TArray.Sort<string>(Result);
end;

function TAtlasTaskTrustMemoryStore.ToJson: string;
var
  mRoot: TJSONObject;
  mList: TJSONArray;
  mKey: string;
begin
  mRoot := TJSONObject.Create;
  try
    mList := TJSONArray.Create;
    mRoot.AddPair('allowed', mList);
    for mKey in SortedKeys(FAllowed) do
    begin
      mList.Add(mKey);
    end;
    mList := TJSONArray.Create;
    mRoot.AddPair('refused', mList);
    for mKey in SortedKeys(FRefused) do
    begin
      mList.Add(mKey);
    end;
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

/// <summary>Texte der Liste AName von ARoot in ATarget; Einträge, die kein Text sind, übersprungen.</summary>
procedure ReadList(ARoot: TJSONObject; const AName: string; ATarget: TDictionary<string, Boolean>);
var
  mValue: TJSONValue;
  mItem: TJSONValue;
begin
  mValue := ARoot.GetValue(AName);
  if not (mValue is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mValue) do
  begin
    if (mItem is TJSONString) and not (mItem is TJSONNumber) and (TJSONString(mItem).Value <> '') then
    begin
      ATarget.AddOrSetValue(LowerCase(TJSONString(mItem).Value), True);
    end;
  end;
end;

function TAtlasTaskTrustMemoryStore.FromJson(const AText: string): Boolean;
var
  mRoot: TJSONValue;
begin
  FAllowed.Clear;
  FRefused.Clear;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    Result := mRoot is TJSONObject;
    if Result then
    begin
      ReadList(TJSONObject(mRoot), 'allowed', FAllowed);
      ReadList(TJSONObject(mRoot), 'refused', FRefused);
    end;
  finally
    mRoot.Free;
  end;
end;

{ TAtlasTaskTrustFileStore }

constructor TAtlasTaskTrustFileStore.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
  TAtlasDataFile.LoadInto(FFileName, cStoreWhat,
    function(const AText: string): Boolean
    begin
      Result := FromJson(AText);
    end,
    procedure
    begin
      FAllowed.Clear;
      FRefused.Clear;
    end, FKept);
end;

procedure TAtlasTaskTrustFileStore.Changed;
begin
  try
    TAtlasDataFile.WriteUnlessKept(FFileName, FKept, ToJson);
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cStoreWhat, E);
  end;
end;

end.
