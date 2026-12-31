/// <summary>Zustimmung für selbst startende Projektaufgaben, Teil ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Zustimmung für selbst startende Projektaufgaben (F-13), Teil ohne VCL und Open Tools API:
/// - Selbst startend sind Aufgaben mit runOn "save" (#2299), Aufgaben vor dem Build (beforeBuild) und Aufgaben der
///   Startprofile vor dem Start bzw. nach dem Ende des Programms (#2300). Befehl, Argumente, cwd und env stehen in
///   der atlas.json des Repositorys; wer ein fremdes Projekt öffnet, soll sie nicht ungefragt ausführen.
/// - Der Fingerabdruck (SHA-256) umfasst Name, Befehl, Argumente, cwd, env und Auslöser der Aufgabe, wie sie in
///   der atlas.json stehen, ohne rechnerabhängige Pfade. Ändert sich einer davon, fragt Atlas erneut.
/// - Die Zustimmung gilt je Benutzer und Projekt (IAtlasTaskTrustStore); die Ablage liegt im Benutzerprofil
///   (%APPDATA%\Atlas\task-trust.json, TAtlasTaskTrustFileStore), nie im Projektordner.
/// - Check fragt über TAtlasTaskTrustAsk (die Shell zeigt die Frage) höchstens einmal je Stand und Sitzung:
///   „Erlauben“ merkt den Fingerabdruck, „Nicht jetzt“ nur für diese Sitzung, „Für dieses Projekt nie“ sperrt alle
///   selbst startenden Aufgaben des Projekts ohne weitere Frage.
/// - Von Hand gestartete Aufgaben laufen nie über Check.
/// - Unbeaufsichtigte Läufe (Selbsttest) setzen die Zustimmung vorab mit Grant oder schalten die Frage mit der
///   Umgebungsvariablen ATLAS_TASK_TRUST=allow ab (Unattended).</remarks>
unit Atlas.IDE.Build.Tasks.Trust;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Build.Tasks.Contract;

type
  /// <summary>Fragt den Benutzer, ob ATask (Auslöser AKind) von selbst starten darf.</summary>
  TAtlasTaskTrustAsk = reference to function(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind):
    TAtlasTaskTrustAnswer;

  /// <summary>Ablage der Zustimmungen je Benutzer. AProject ist der Schlüssel des Projekts (.dproj, '' ohne).
  /// </summary>
  IAtlasTaskTrustStore = interface
    /// <summary>Hat der Benutzer die Aufgabe mit dem Fingerabdruck AFingerprint im Projekt AProject erlaubt?</summary>
    ['{6E0B3C55-2B7F-4C63-9C0E-7A3F2D1B9E41}']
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

  TAtlasTaskTrust = class
  public const
    cFileName = 'task-trust.json';
    cUnattendedVariable = 'ATLAS_TASK_TRUST';
  private type
    /// <summary>Stand der Zustimmung; Open: noch nicht entschieden, Atlas darf fragen.</summary>
    TDecision = (Allowed, Refused, Open);
  private
    FStore: IAtlasTaskTrustStore;
    FAsk: TAtlasTaskTrustAsk;
    FUnattended: Boolean;
    /// <summary>In dieser Sitzung schon gefragt (Projekt|Fingerabdruck).</summary>
    FAsked: TDictionary<string, Boolean>;
    /// <summary>Der Stand für ATask, ohne zu fragen; die eine Stelle für Check, Known und WouldAsk (D-03). APrint:
    /// Fingerabdruck, '' wenn er nicht gebraucht wurde.</summary>
    function Decide(const AProject: string; const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind;
      out APrint: string): TDecision;
    /// <summary>Schlüssel von FAsked: Projekt ohne Groß-/Kleinschreibung und Fingerabdruck APrint.</summary>
    class function AskedKey(const AProject, APrint: string): string; static;
  public
    /// <summary>AStore: Ablage; AAsk: Frage der Shell (fehlt sie, startet ohne Zustimmung nichts).</summary>
    constructor Create(const AStore: IAtlasTaskTrustStore; const AAsk: TAtlasTaskTrustAsk);
    destructor Destroy; override;
    /// <summary>Datei der Ablage im Benutzerprofil (%APPDATA%\Atlas; ohne APPDATA der Rückfall von TAppData.Roaming),
    /// immer absolut.</summary>
    class function StoreFile: string; static;
    /// <summary>Ist die Umgebungsvariable ATLAS_TASK_TRUST=allow gesetzt (unbeaufsichtigter Lauf)?</summary>
    class function UnattendedFromEnvironment: Boolean; static;
    /// <summary>SHA-256 über Name, Befehl, Argumente, cwd, env und Auslöser, 64 kleine Hexziffern.</summary>
    class function Fingerprint(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): string; static;
    /// <summary>Darf ATask im Projekt AProject von selbst starten? Ohne gemerkte Zustimmung fragt es höchstens
    /// einmal je Stand und Sitzung und merkt die Antwort.</summary>
    function Check(const AProject: string; const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): Boolean;
    /// <summary>Wie Check, aber ohne zu fragen: nur die gemerkte Zustimmung zählt.</summary>
    function Known(const AProject: string; const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): Boolean;
    /// <summary>Würde Check für ATask jetzt fragen (keine gemerkte Antwort, in dieser Sitzung noch nicht gefragt,
    /// Projekt nicht abgelehnt, eine Frage vorhanden)? Fragt selbst nicht (F-16).</summary>
    function WouldAsk(const AProject: string; const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): Boolean;
    /// <summary>Die Aufgaben von ATasks, nach denen Check vor dem Build noch fragen würde; ohne ATrust
    /// keine.</summary>
    class function Pending(ATrust: TAtlasTaskTrust; const AProject: string;
      const ATasks: TAtlasTaskDefinitions): TAtlasTaskDefinitions; static;
    /// <summary>Check über ATrust; ohne ATrust (nil) startet nichts von selbst.</summary>
    class function Allows(ATrust: TAtlasTaskTrust; const AProject: string; const ATask: TAtlasTaskDefinition;
      AKind: TAtlasTaskTrustKind): Boolean; static;
    /// <summary>Die Aufgaben von ATasks, die im Projekt AProject vor dem Build von selbst starten dürfen; AAsk fragt
    /// (Check), sonst zählt nur die gemerkte Zustimmung (Known). ARefused nennt die übrigen.</summary>
    class function Filter(ATrust: TAtlasTaskTrust; const AProject: string; const ATasks: TAtlasTaskDefinitions;
      AAsk: Boolean; out ARefused: TArray<string>): TAtlasTaskDefinitions; static;
    /// <summary>Zustimmung vorab setzen (unbeaufsichtigte Läufe).</summary>
    procedure Grant(const AProject: string; const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind);
    /// <summary>Ohne Frage erlauben (ATLAS_TASK_TRUST=allow).</summary>
    property Unattended: Boolean read FUnattended write FUnattended;
  end;

implementation

uses
  System.Hash,
  System.IOUtils,
  System.JSON,
  Atlas.Plugin.Files.DataFile,
  Atlas.Text.AppData;

const
  cStoreWhat = 'Zustimmung zu Projektaufgaben';
  cKindNames: array[TAtlasTaskTrustKind] of string = ('manual', 'save', 'beforeBuild', 'startProfile');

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

{ TAtlasTaskTrust }

constructor TAtlasTaskTrust.Create(const AStore: IAtlasTaskTrustStore; const AAsk: TAtlasTaskTrustAsk);
begin
  inherited Create;
  FStore := AStore;
  FAsk := AAsk;
  FAsked := TDictionary<string, Boolean>.Create;
end;

destructor TAtlasTaskTrust.Destroy;
begin
  FreeAndNil(FAsked);
  FStore := nil;
  FAsk := nil;
  inherited Destroy;
end;

class function TAtlasTaskTrust.StoreFile: string;
begin
  // TAppData.Roaming ist immer absolut (#4068): ohne APPDATA läge die Ablage sonst im aktuellen Ordner, in der IDE
  // oft der Projektordner.
  Result := TPath.Combine(TPath.Combine(TAppData.Roaming, 'Atlas'), cFileName);
end;

class function TAtlasTaskTrust.UnattendedFromEnvironment: Boolean;
begin
  Result := SameText(GetEnvironmentVariable(cUnattendedVariable), 'allow');
end;

/// <summary>Feld für den Fingerabdruck: Länge, Doppelpunkt, Text; so verschiebt kein Trennzeichen im Text die
/// Grenzen zwischen den Feldern.</summary>
function Field(const AText: string): string;
begin
  Result := IntToStr(Length(AText)) + ':' + AText;
end;

/// <summary>Liste für den Fingerabdruck: Anzahl, dann jeder Eintrag als Field.</summary>
procedure AppendList(AText: TStringBuilder; const AItems: TArray<string>);
var
  mItem: string;
begin
  AText.Append(Field(IntToStr(Length(AItems))));
  for mItem in AItems do
  begin
    AText.Append(Field(mItem));
  end;
end;

class function TAtlasTaskTrust.Fingerprint(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): string;
var
  mText: TStringBuilder;
  mIndex: Integer;
  mHash: THashSHA2;
  mBytes: TBytes;
begin
  mText := TStringBuilder.Create;
  try
    // Version 2 (F-17): auch files-Masken und Zeitlimit; Zustimmungen zu Version 1 gelten nicht mehr.
    mText.Append(Field('atlas-task-trust-2'));
    mText.Append(Field(ATask.Name));
    mText.Append(Field(ATask.Command));
    AppendList(mText, ATask.Args);
    mText.Append(Field(ATask.Cwd));
    mText.Append(Field(IntToStr(Length(ATask.EnvNames))));
    for mIndex := 0 to High(ATask.EnvNames) do
    begin
      mText.Append(Field(ATask.EnvNames[mIndex]));
      if mIndex <= High(ATask.EnvValues) then
      begin
        mText.Append(Field(ATask.EnvValues[mIndex]));
      end
      else
      begin
        mText.Append(Field(''));
      end;
    end;
    mText.Append(Field(cKindNames[AKind]));
    AppendList(mText, ATask.Files);
    mText.Append(Field(IntToStr(ATask.TimeoutSec)));
    mBytes := TEncoding.UTF8.GetBytes(mText.ToString);
  finally
    mText.Free;
  end;
  mHash := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
  mHash.Update(mBytes);
  Result := LowerCase(mHash.HashAsString);
end;

function TAtlasTaskTrust.Decide(const AProject: string; const ATask: TAtlasTaskDefinition;
  AKind: TAtlasTaskTrustKind; out APrint: string): TDecision;
begin
  APrint := '';
  if FUnattended then
  begin
    Exit(TDecision.Allowed);
  end;
  Result := TDecision.Refused;
  if (FStore = nil) or FStore.Refused(AProject) then
  begin
    Exit;
  end;
  APrint := Fingerprint(ATask, AKind);
  if FStore.Allowed(AProject, APrint) then
  begin
    Result := TDecision.Allowed;
  end
  else if Assigned(FAsk) and not FAsked.ContainsKey(AskedKey(AProject, APrint)) then
  begin
    Result := TDecision.Open;
  end;
end;

class function TAtlasTaskTrust.AskedKey(const AProject, APrint: string): string;
begin
  Result := LowerCase(AProject) + '|' + APrint;
end;

function TAtlasTaskTrust.Check(const AProject: string; const ATask: TAtlasTaskDefinition;
  AKind: TAtlasTaskTrustKind): Boolean;
var
  mPrint: string;
  mDecision: TDecision;
begin
  mDecision := Decide(AProject, ATask, AKind, mPrint);
  Result := mDecision = TDecision.Allowed;
  if mDecision <> TDecision.Open then
  begin
    Exit;
  end;
  FAsked.AddOrSetValue(AskedKey(AProject, mPrint), True);
  case FAsk(ATask, AKind) of
    TAtlasTaskTrustAnswer.Allow:
      begin
        FStore.Allow(AProject, mPrint);
        Result := True;
      end;
    TAtlasTaskTrustAnswer.Never:
      FStore.Refuse(AProject);
    TAtlasTaskTrustAnswer.NotNow: ;
  end;
end;

function TAtlasTaskTrust.Known(const AProject: string; const ATask: TAtlasTaskDefinition;
  AKind: TAtlasTaskTrustKind): Boolean;
var
  mPrint: string;
begin
  Result := Decide(AProject, ATask, AKind, mPrint) = TDecision.Allowed;
end;

class function TAtlasTaskTrust.Allows(ATrust: TAtlasTaskTrust; const AProject: string;
  const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): Boolean;
begin
  Result := (ATrust <> nil) and ATrust.Check(AProject, ATask, AKind);
end;

function TAtlasTaskTrust.WouldAsk(const AProject: string; const ATask: TAtlasTaskDefinition;
  AKind: TAtlasTaskTrustKind): Boolean;
var
  mPrint: string;
begin
  Result := Decide(AProject, ATask, AKind, mPrint) = TDecision.Open;
end;

class function TAtlasTaskTrust.Pending(ATrust: TAtlasTaskTrust; const AProject: string;
  const ATasks: TAtlasTaskDefinitions): TAtlasTaskDefinitions;
var
  mTask: TAtlasTaskDefinition;
begin
  Result := nil;
  if ATrust = nil then
  begin
    Exit;
  end;
  for mTask in ATasks do
  begin
    if ATrust.WouldAsk(AProject, mTask, TAtlasTaskTrustKind.BeforeBuild) then
    begin
      Result := Result + [mTask];
    end;
  end;
end;

class function TAtlasTaskTrust.Filter(ATrust: TAtlasTaskTrust; const AProject: string;
  const ATasks: TAtlasTaskDefinitions; AAsk: Boolean; out ARefused: TArray<string>): TAtlasTaskDefinitions;
var
  mTask: TAtlasTaskDefinition;
  mAllowed: Boolean;
begin
  Result := nil;
  ARefused := nil;
  for mTask in ATasks do
  begin
    mAllowed := False;
    if (ATrust <> nil) and AAsk then
    begin
      mAllowed := ATrust.Check(AProject, mTask, TAtlasTaskTrustKind.BeforeBuild);
    end
    else if ATrust <> nil then
    begin
      mAllowed := ATrust.Known(AProject, mTask, TAtlasTaskTrustKind.BeforeBuild);
    end;
    if mAllowed then
    begin
      Result := Result + [mTask];
    end
    else
    begin
      ARefused := ARefused + [mTask.Name];
    end;
  end;
end;

procedure TAtlasTaskTrust.Grant(const AProject: string; const ATask: TAtlasTaskDefinition;
  AKind: TAtlasTaskTrustKind);
begin
  if FStore <> nil then
  begin
    FStore.Allow(AProject, Fingerprint(ATask, AKind));
  end;
end;

end.
