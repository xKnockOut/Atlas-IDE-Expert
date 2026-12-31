/// <summary>Zustimmung für selbst startende Projektaufgaben, Teil ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Zustimmung für selbst startende Projektaufgaben (F-13), Teil ohne VCL und Open Tools API:
/// - Selbst startend sind Aufgaben mit runOn "save" (#2299), Aufgaben vor dem Build (beforeBuild) und Aufgaben der
///   Startprofile vor dem Start bzw. nach dem Ende des Programms (#2300). Befehl, Argumente, cwd und env stehen in
///   der atlas.json des Repositorys; wer ein fremdes Projekt öffnet, soll sie nicht ungefragt ausführen.
/// - Der Fingerabdruck (SHA-256) umfasst Name, Befehl, Argumente, cwd, env, files, timeoutSec und Auslöser der
///   Aufgabe, wie sie in der atlas.json stehen, ohne rechnerabhängige Pfade. Ändert sich einer davon,
///   fragt Atlas erneut.
/// - Die Zustimmung gilt je Benutzer und Projekt (IAtlasTaskTrustStore); die Ablage liegt im Benutzerprofil
///   (%APPDATA%\Atlas\task-trust.json, TAtlasTaskTrustFileStore), nie im Projektordner.
/// - Check fragt über TAtlasTaskTrustAsk (die Shell zeigt die Frage) höchstens einmal je Stand und Sitzung:
///   „Erlauben“ merkt den Fingerabdruck, „Nicht jetzt“ nur für diese Sitzung, „Für dieses Projekt nie“ sperrt alle
///   selbst startenden Aufgaben des Projekts ohne weitere Frage.
/// - Von Hand gestartete Aufgaben laufen nie über Check.
/// - Unbeaufsichtigte Läufe (Selbsttest) setzen die Zustimmung vorab mit Grant oder schalten die Frage mit der
///   Umgebungsvariablen ATLAS_TASK_TRUST=allow ab (Unattended).</remarks>
unit Atlas.IDE.Build.Tasks.Providers.Trust;

interface

{$SCOPEDENUMS ON}

uses
  System.Generics.Collections,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Contract.Trust,
  Atlas.IDE.Build.Tasks.Internals.TrustStore;

type
  TAtlasTaskTrust = class(TInterfacedObject, IAtlasTaskTrust)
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
    constructor Create(const AStore: IAtlasTaskTrustStore; const AAsk: TAtlasTaskTrustAsk); overload;
    /// <summary>Zustimmungen des angemeldeten Benutzers: Ablage in StoreFile, AAsk fragt; ohne Frage im
    /// unbeaufsichtigten Lauf (UnattendedFromEnvironment).</summary>
    constructor Create(const AAsk: TAtlasTaskTrustAsk); overload;
    destructor Destroy; override;
    /// <summary>Datei der Ablage im Benutzerprofil (%APPDATA%\Atlas; ohne APPDATA der Rückfall von TAppData.Roaming),
    /// immer absolut.</summary>
    class function StoreFile: string; static;
    /// <summary>Ist die Umgebungsvariable ATLAS_TASK_TRUST=allow gesetzt (unbeaufsichtigter Lauf)?</summary>
    class function UnattendedFromEnvironment: Boolean; static;
    /// <summary>SHA-256 über Name, Befehl, Argumente, cwd, env, files, timeoutSec und Auslöser, 64 kleine Hexziffern.
    /// </summary>
    class function Fingerprint(const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): string; static;
    /// <inheritdoc/>
    function Check(const AProject: string; const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): Boolean;
    /// <inheritdoc/>
    function Known(const AProject: string; const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): Boolean;
    /// <inheritdoc/>
    function WouldAsk(const AProject: string; const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind): Boolean;
    /// <summary>Zustimmung vorab setzen (unbeaufsichtigte Läufe).</summary>
    procedure Grant(const AProject: string; const ATask: TAtlasTaskDefinition; AKind: TAtlasTaskTrustKind);
    /// <summary>Ohne Frage erlauben (ATLAS_TASK_TRUST=allow).</summary>
    property Unattended: Boolean read FUnattended write FUnattended;
  end;

implementation

uses
  System.SysUtils,
  System.Hash,
  System.IOUtils,
  Atlas.Text.AppData;

const
  cKindNames: array[TAtlasTaskTrustKind] of string = ('manual', 'save', 'beforeBuild', 'startProfile');

{ TAtlasTaskTrust }

constructor TAtlasTaskTrust.Create(const AStore: IAtlasTaskTrustStore; const AAsk: TAtlasTaskTrustAsk);
begin
  inherited Create;
  FStore := AStore;
  FAsk := AAsk;
  FAsked := TDictionary<string, Boolean>.Create;
end;

constructor TAtlasTaskTrust.Create(const AAsk: TAtlasTaskTrustAsk);
var
  mStore: IAtlasTaskTrustStore;
begin
  // Über eine Variable: direkt an den const-Parameter übergeben würde die Ablage nie freigegeben.
  mStore := TAtlasTaskTrustFileStore.Create(StoreFile);
  Create(mStore, AAsk);
  FUnattended := UnattendedFromEnvironment;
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

function TAtlasTaskTrust.WouldAsk(const AProject: string; const ATask: TAtlasTaskDefinition;
  AKind: TAtlasTaskTrustKind): Boolean;
var
  mPrint: string;
begin
  Result := Decide(AProject, ATask, AKind, mPrint) = TDecision.Open;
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
