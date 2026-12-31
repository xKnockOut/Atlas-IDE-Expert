unit Atlas.IDE.Tracker.Issues.TestSupport;

// Gemeinsames der Tracker-Tests: Transporte mit festen Antworten (lesen und schreiben), Beispieldateien aus
// Tests\Data und Ziele für GitHub und YouTrack.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Transitions;

type
  /// <summary>Transport ohne Inhalte: jede Leseanfrage endet mit Status 404.</summary>
  TNotFoundTransport = class(TInterfacedObject, IAtlasCiTransport)
  public
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Transport ohne Verbindung: jede Leseanfrage endet als Netzfehler. Grundlage für Transporte, deren Tests
  /// keinen Text lesen.</summary>
  TNoReadTransport = class(TInterfacedObject, IAtlasCiTransport)
  public
    /// <inheritdoc/>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Transport mit einer festen Antwort; merkt die gefragten Adressen.</summary>
  TFixedTransport = class(TInterfacedObject, IAtlasCiTransport)
  private
    FStatus: Integer;
    FText: string;
  public
    /// <summary>Gefragte Adressen.</summary>
    Calls: TArray<string>;
    /// <summary>Antwortet immer mit AStatus und AText.</summary>
    constructor Create(AStatus: Integer; const AText: string);
    /// <inheritdoc/>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Transport mit festen Antworten je Adressanfang; zählt die Aufrufe.</summary>
  TFakeTransport = class(TInterfacedObject, IAtlasCiTransport)
  private
    FPrefixes: TArray<string>;
    FStatus: TArray<Integer>;
    FTexts: TArray<string>;
    FFail: TAtlasCiFetchError;
  public
    Calls: TArray<string>;
    procedure Answer(const APrefix: string; AStatus: Integer; const AText: string);
    procedure FailWith(AError: TAtlasCiFetchError);
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Transport, der auch Artefakte lädt (#1435): Inhalte je Adressanfang, sonst Status 404.</summary>
  TFakeArtifactTransport = class(TFakeTransport, IAtlasCiArtifacts)
  private
    FArtifactPrefixes: TArray<string>;
    FArtifactStatus: TArray<Integer>;
    FArtifactBytes: TArray<TBytes>;
  public
    /// <summary>Geladene Adressen.</summary>
    Downloads: TArray<string>;
    /// <summary>Ohne Anmeldung (SignedIn = False).</summary>
    Anonymous: Boolean;
    /// <summary>Antwortet auf Artefakte, deren Adresse mit APrefix beginnt, mit AStatus und ABytes.</summary>
    procedure AnswerArtifact(const APrefix: string; AStatus: Integer; const ABytes: TBytes);
    /// <inheritdoc/>
    function SignedIn: Boolean;
    /// <inheritdoc/>
    function GetArtifact(const AUrl: string; ATimeoutMs, AMaxBytes: Integer; out AStatus: Integer;
      out ABytes: TBytes; out AError: TAtlasCiFetchError): Boolean;
  end;

  /// <summary>Transport, der auch schreibt (#1279): merkt sich Methoden, Adressen und Inhalte, Antworten je
  /// Adressanfang.</summary>
  TFakePostTransport = class(TFakeTransport, IAtlasCiSend)
  private
    FPostPrefixes: TArray<string>;
    FPostStatus: TArray<Integer>;
    FPostTexts: TArray<string>;
  public
    Methods: TArray<string>;
    Posts: TArray<string>;
    Bodies: TArray<string>;
    procedure AnswerPost(const APrefix: string; AStatus: Integer; const AText: string);
    function Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer; out AResponse: TAtlasCiResponse):
      Boolean;
  end;

  /// <summary>
  ///   Transport, der liest und schreibt, mit festen Antworten je Methode und Adressanfang; merkt sich Aufrufe
  ///   ("GET https://…") und Inhalte. Ohne passende Antwort Status 404.
  /// </summary>
  TFakeMethodTransport = class(TInterfacedObject, IAtlasCiTransport, IAtlasCiSend)
  private
    FMethods: TArray<string>;
    FPrefixes: TArray<string>;
    FStatus: TArray<Integer>;
    FTexts: TArray<string>;
    /// <summary>Antwort gilt nur für den nächsten passenden Aufruf.</summary>
    FOnce: TArray<Boolean>;
    function Reply(const AMethod, AUrl: string; out AStatus: Integer; out AText: string): Boolean;
  public
    Calls: TArray<string>;
    Bodies: TArray<string>;
    destructor Destroy; override;
    procedure Answer(const AMethod, APrefix: string; AStatus: Integer; const AText: string);
    /// <summary>Wie Answer, aber nur für den nächsten passenden Aufruf; danach gilt die nächste passende.</summary>
    procedure AnswerOnce(const AMethod, APrefix: string; AStatus: Integer; const AText: string);
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    function Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer; out AResponse: TAtlasCiResponse):
      Boolean;
  end;

  /// <summary>Hintergrundarbeit der Dienste ohne Thread: Die Arbeit läuft sofort, das Ergebnis kommt sofort oder mit
  /// Delayed erst auf Abruf.</summary>
  TFakeJobs = class
  strict private
    /// <summary>Ergebnisse, die auf Abruf warten.</summary>
    FWaiting: TList<TProc>;
    /// <summary>Ergebnisse sammeln statt sofort zustellen.</summary>
    FDelayed: Boolean;
    /// <summary>Arbeit ablehnen.</summary>
    FRefuse: Boolean;
  public
    /// <summary>Beginnt ohne wartende Ergebnisse, stellt sofort zu.</summary>
    constructor Create;
    /// <summary>Verwirft wartende Ergebnisse.</summary>
    destructor Destroy; override;
    /// <summary>AWork ausführen, ADone zustellen oder sammeln; mit Refuse geschieht nichts, Ergebnis False.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <summary>Wartendes Ergebnis AIndex (0 = ältestes) zustellen; es bleibt in der Zählung.</summary>
    procedure Deliver(AIndex: Integer);
    /// <summary>Anzahl der gesammelten Ergebnisse.</summary>
    function Waiting: Integer;
    /// <summary>Ergebnisse sammeln statt sofort zustellen.</summary>
    property Delayed: Boolean read FDelayed write FDelayed;
    /// <summary>Arbeit ablehnen, wie nach dem Anhalten.</summary>
    property Refuse: Boolean read FRefuse write FRefuse;
  end;

  /// <summary>Rechte (#2437), von denen die in Denied fehlen; der Grund nennt Recht und Projekt („Comment@ATL“).
  /// </summary>
  TDeniedRights = class(TInterfacedObject, IAtlasTrackerRights)
  private
    /// <summary>Fehlende Rechte.</summary>
    FDenied: TArray<TAtlasTrackerRight>;
  public
    /// <summary>Es fehlen ADenied.</summary>
    constructor Create(const ADenied: TArray<TAtlasTrackerRight>);
    /// <inheritdoc/>
    function Can(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): Boolean;
    /// <inheritdoc/>
    function Hint(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): string;
    /// <inheritdoc/>
    procedure Reload(const ATarget: TAtlasTrackerTarget);
    /// <summary>Fehlende Rechte.</summary>
    property Denied: TArray<TAtlasTrackerRight> read FDenied write FDenied;
  end;

  /// <summary>Auskunft über Rechte aus einem festen Stand statt vom Tracker (#2437).</summary>
  TFixedRights = class(TInterfacedObject, IAtlasTrackerRights)
  strict private
    /// <summary>Stand der Rechte.</summary>
    FRights: TAtlasTrackerRights;
    /// <summary>Verbindung des letzten Reload; Server '' ohne.</summary>
    FReloaded: TAtlasTrackerTarget;
  public
    /// <summary>Beginnt mit dem Stand ARights.</summary>
    constructor Create(const ARights: TAtlasTrackerRights);
    /// <inheritdoc/>
    function Can(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): Boolean;
    /// <inheritdoc/>
    function Hint(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): string;
    /// <inheritdoc/>
    procedure Reload(const ATarget: TAtlasTrackerTarget);
    /// <summary>Stand der Rechte; ändern wie im Tracker.</summary>
    property Rights: TAtlasTrackerRights read FRights write FRights;
    /// <summary>Verbindung des letzten Reload; Server '' ohne.</summary>
    property Reloaded: TAtlasTrackerTarget read FReloaded;
  end;

  /// <summary>Rechte (#2437), von denen die in Denied fehlen; der Grund nennt Recht, Kennung und Autor der Frage
  /// („Comment ATL-12 anna“).</summary>
  TAskedRights = class(TInterfacedObject, IAtlasTrackerRights)
  strict private
    /// <summary>Fehlende Rechte.</summary>
    FDenied: TAtlasTrackerRightSet;
  public
    /// <summary>Es fehlen ADenied.</summary>
    constructor Create(ADenied: TAtlasTrackerRightSet);
    /// <inheritdoc/>
    function Can(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): Boolean;
    /// <inheritdoc/>
    function Hint(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): string;
    /// <inheritdoc/>
    procedure Reload(const ATarget: TAtlasTrackerTarget);
    /// <summary>Fehlende Rechte.</summary>
    property Denied: TAtlasTrackerRightSet read FDenied write FDenied;
  end;

/// <summary>Stand der Rechte (#2437): In ATL fehlen AMissing, sonst ist nichts bekannt.</summary>
function RightsWithout(AMissing: TAtlasTrackerRightSet): TAtlasTrackerRights;
/// <summary>Datei aus Tests\Data\&lt;AFolder&gt;, gesucht ab dem Ordner des Testprogramms aufwärts.</summary>
function Fixture(const AFolder, AName: string): string;
/// <summary>Build ANumber mit der Kennung ARunId des Laufs (0 = ohne), sonst leer.</summary>
function BuildOf(ANumber: Integer; ARunId: Int64 = 0): TAtlasCiBuild;
/// <summary>GitHub-Ziel beispiel/atlas auf github.com.</summary>
function GitHubTarget: TAtlasTrackerTarget;
/// <summary>YouTrack-Ziel ATL auf beispiel.youtrack.cloud.</summary>
function YouTrackTarget: TAtlasTrackerTarget;
/// <summary>Vorgabe der Sichtbarkeit (#2436), die sich nicht ändert: Gruppe AGroup, '' = für alle.</summary>
function FixedDefault(const AGroup: string): TFunc<string>;
/// <summary>Leeres Issue mit Schlüssel, Nummer und Titel.</summary>
function Issue(const AKey: string; ANumber: Integer; const ATitle: string): TAtlasTrackerIssue;

/// <summary>Namen der Abfragen, je mit Semikolon abgeschlossen.</summary>
function QueryNames(const AQueries: TArray<TAtlasTrackerQuery>): string;
/// <summary>Zustandsmaschine ab „In Bearbeitung“ (Feld 82-11) mit den benannten Ereignissen „Zur Prüfung geben“,
/// „Zurückstellen“ und „Abbrechen“; ACancelId ist die Kennung von „Abbrechen“.</summary>
function NamedRules(const ACancelId: string): TAtlasTrackerStateRules;

/// <summary>Anbieter zum Namen (YouTrack bzw. GitHub), wie ihn der Kontext der Issues liefert; sonst nil.</summary>
function ProviderNamed(const AName: string): IAtlasTrackerProvider;

implementation

uses
  System.IOUtils,
  System.TypInfo,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.Rights,
  Atlas.Tests.Files;

{ TNotFoundTransport }

function TNotFoundTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  AStatus := 404;
  AText := '';
  AError := TAtlasCiFetchError.None;
  Result := True;
end;

{ TNoReadTransport }

function TNoReadTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  AStatus := 0;
  AText := '';
  AError := TAtlasCiFetchError.Network;
  Result := False;
end;

{ TFixedTransport }

constructor TFixedTransport.Create(AStatus: Integer; const AText: string);
begin
  inherited Create;
  FStatus := AStatus;
  FText := AText;
end;

function TFixedTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Calls := Calls + [AUrl];
  AStatus := FStatus;
  AText := FText;
  AError := TAtlasCiFetchError.None;
  Result := True;
end;

{ TFakeTransport }

procedure TFakeTransport.Answer(const APrefix: string; AStatus: Integer; const AText: string);
begin
  FPrefixes := FPrefixes + [APrefix];
  FStatus := FStatus + [AStatus];
  FTexts := FTexts + [AText];
end;

procedure TFakeTransport.FailWith(AError: TAtlasCiFetchError);
begin
  FFail := AError;
end;

function TFakeTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
var
  mIndex: Integer;
begin
  Calls := Calls + [AUrl];
  AStatus := 0;
  AText := '';
  AError := FFail;
  if FFail <> TAtlasCiFetchError.None then
  begin
    Exit(False);
  end;
  for mIndex := 0 to High(FPrefixes) do
  begin
    if Copy(AUrl, 1, Length(FPrefixes[mIndex])) = FPrefixes[mIndex] then
    begin
      AStatus := FStatus[mIndex];
      AText := FTexts[mIndex];
      Exit(True);
    end;
  end;
  AStatus := 404;
  Result := True;
end;

{ TFakeArtifactTransport }

procedure TFakeArtifactTransport.AnswerArtifact(const APrefix: string; AStatus: Integer; const ABytes: TBytes);
begin
  FArtifactPrefixes := FArtifactPrefixes + [APrefix];
  FArtifactStatus := FArtifactStatus + [AStatus];
  FArtifactBytes := FArtifactBytes + [ABytes];
end;

function TFakeArtifactTransport.SignedIn: Boolean;
begin
  Result := not Anonymous;
end;

function TFakeArtifactTransport.GetArtifact(const AUrl: string; ATimeoutMs, AMaxBytes: Integer; out AStatus: Integer;
  out ABytes: TBytes; out AError: TAtlasCiFetchError): Boolean;
var
  mIndex: Integer;
begin
  Downloads := Downloads + [AUrl];
  AStatus := 404;
  ABytes := nil;
  AError := TAtlasCiFetchError.None;
  Result := True;
  for mIndex := 0 to High(FArtifactPrefixes) do
  begin
    if AUrl.StartsWith(FArtifactPrefixes[mIndex]) then
    begin
      AStatus := FArtifactStatus[mIndex];
      ABytes := FArtifactBytes[mIndex];
      Break;
    end;
  end;
end;

{ TFakePostTransport }

procedure TFakePostTransport.AnswerPost(const APrefix: string; AStatus: Integer; const AText: string);
begin
  FPostPrefixes := FPostPrefixes + [APrefix];
  FPostStatus := FPostStatus + [AStatus];
  FPostTexts := FPostTexts + [AText];
end;

function TFakePostTransport.Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer;
  out AResponse: TAtlasCiResponse): Boolean;
var
  mIndex: Integer;
begin
  Methods := Methods + [AMethod];
  Posts := Posts + [AUrl];
  Bodies := Bodies + [ABody];
  AResponse := TAtlasCiResponse.Failed(TAtlasCiFetchError.None);
  AResponse.Status := 404;
  Result := True;
  for mIndex := 0 to High(FPostPrefixes) do
  begin
    if Copy(AUrl, 1, Length(FPostPrefixes[mIndex])) = FPostPrefixes[mIndex] then
    begin
      AResponse.Status := FPostStatus[mIndex];
      AResponse.Text := FPostTexts[mIndex];
      Exit;
    end;
  end;
end;

{ TFakeMethodTransport }

destructor TFakeMethodTransport.Destroy;
begin
  FMethods := nil;
  FPrefixes := nil;
  FStatus := nil;
  FTexts := nil;
  FOnce := nil;
  Calls := nil;
  Bodies := nil;
  inherited Destroy;
end;

function TFakeMethodTransport.Reply(const AMethod, AUrl: string; out AStatus: Integer; out AText: string): Boolean;
var
  mIndex: Integer;
begin
  Calls := Calls + [AMethod + ' ' + AUrl];
  AStatus := 404;
  AText := '';
  Result := True;
  for mIndex := 0 to High(FPrefixes) do
  begin
    if (FMethods[mIndex] = AMethod) and AUrl.StartsWith(FPrefixes[mIndex]) then
    begin
      AStatus := FStatus[mIndex];
      AText := FTexts[mIndex];
      if FOnce[mIndex] then
      begin
        FMethods[mIndex] := '';
      end;
      Exit;
    end;
  end;
end;

procedure TFakeMethodTransport.Answer(const AMethod, APrefix: string; AStatus: Integer; const AText: string);
begin
  FMethods := FMethods + [AMethod];
  FPrefixes := FPrefixes + [APrefix];
  FStatus := FStatus + [AStatus];
  FTexts := FTexts + [AText];
  FOnce := FOnce + [False];
end;

procedure TFakeMethodTransport.AnswerOnce(const AMethod, APrefix: string; AStatus: Integer; const AText: string);
begin
  Answer(AMethod, APrefix, AStatus, AText);
  FOnce[High(FOnce)] := True;
end;

function TFakeMethodTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  AError := TAtlasCiFetchError.None;
  Result := Reply('GET', AUrl, AStatus, AText);
end;

function TFakeMethodTransport.Send(const AMethod, AUrl, ABody: string; ATimeoutMs: Integer;
  out AResponse: TAtlasCiResponse): Boolean;
begin
  AResponse := TAtlasCiResponse.Failed(TAtlasCiFetchError.None);
  Bodies := Bodies + [ABody];
  Result := Reply(AMethod, AUrl, AResponse.Status, AResponse.Text);
end;

{ TFakeJobs }

constructor TFakeJobs.Create;
begin
  inherited Create;
  FWaiting := TList<TProc>.Create;
end;

destructor TFakeJobs.Destroy;
begin
  FWaiting.Free;
  inherited Destroy;
end;

function TFakeJobs.Run(const AWork, ADone: TProc): Boolean;
begin
  Result := not FRefuse;
  if FRefuse then
  begin
    Exit;
  end;
  AWork();
  if FDelayed then
  begin
    FWaiting.Add(ADone);
  end
  else
  begin
    ADone();
  end;
end;

procedure TFakeJobs.Deliver(AIndex: Integer);
begin
  FWaiting[AIndex]();
end;

function TFakeJobs.Waiting: Integer;
begin
  Result := FWaiting.Count;
end;

{ TDeniedRights }

constructor TDeniedRights.Create(const ADenied: TArray<TAtlasTrackerRight>);
begin
  inherited Create;
  FDenied := ADenied;
end;

function TDeniedRights.Can(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): Boolean;
begin
  Result := Hint(AAsk, ARight) = '';
end;

function TDeniedRights.Hint(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): string;
var
  mRight: TAtlasTrackerRight;
begin
  Result := '';
  for mRight in FDenied do
  begin
    if mRight = ARight then
    begin
      Result := GetEnumName(TypeInfo(TAtlasTrackerRight), Ord(ARight)) + '@' + AAsk.Project;
    end;
  end;
end;

procedure TDeniedRights.Reload(const ATarget: TAtlasTrackerTarget);
begin
  // Die Tests ändern Denied selbst.
end;

{ TFixedRights }

constructor TFixedRights.Create(const ARights: TAtlasTrackerRights);
begin
  inherited Create;
  FRights := ARights;
end;

function TFixedRights.Can(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): Boolean;
begin
  Result := TAtlasTrackerRightsPlan.Can(FRights, AAsk, ARight);
end;

function TFixedRights.Hint(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): string;
begin
  Result := TAtlasTrackerRightsPlan.Hint(FRights, AAsk, ARight);
end;

procedure TFixedRights.Reload(const ATarget: TAtlasTrackerTarget);
begin
  FReloaded := ATarget;
end;

{ TAskedRights }

constructor TAskedRights.Create(ADenied: TAtlasTrackerRightSet);
begin
  inherited Create;
  FDenied := ADenied;
end;

function TAskedRights.Can(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): Boolean;
begin
  Result := not (ARight in FDenied);
end;

function TAskedRights.Hint(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): string;
begin
  Result := '';
  if not Can(AAsk, ARight) then
  begin
    Result := Trim(GetEnumName(TypeInfo(TAtlasTrackerRight), Ord(ARight)) + ' ' + AAsk.Key + ' ' + AAsk.Author);
  end;
end;

procedure TAskedRights.Reload(const ATarget: TAtlasTrackerTarget);
begin
  // Die Tests ändern Denied selbst.
end;

function RightsWithout(AMissing: TAtlasTrackerRightSet): TAtlasTrackerRights;
begin
  Result := TAtlasTrackerRights.Unknown;
  Result.Reported := AMissing;
  Result.Projects := TArray<string>.Create('ATL');
end;

/// <summary>Datei aus Tests\Data\&lt;AFolder&gt;, gesucht ab dem Ordner des Testprogramms aufwärts.</summary>
function Fixture(const AFolder, AName: string): string;
begin
  Result := TTestData.Fixture(AFolder, AName);
end;

function BuildOf(ANumber: Integer; ARunId: Int64): TAtlasCiBuild;
begin
  Result := TAtlasCiBuild.Empty;
  Result.Number := ANumber;
  Result.RunId := ARunId;
end;

function GitHubTarget: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('github', '', 'beispiel/atlas', '');
end;

function YouTrackTarget: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('youtrack', 'https://beispiel.youtrack.cloud/', 'ATL', '');
end;

function FixedDefault(const AGroup: string): TFunc<string>;
var
  mGroup: string;
begin
  mGroup := AGroup;
  Result :=
    function: string
    begin
      Result := mGroup;
    end;
end;

function Issue(const AKey: string; ANumber: Integer; const ATitle: string): TAtlasTrackerIssue;
begin
  Result := TAtlasTrackerIssue.Empty;
  Result.Key := AKey;
  Result.Number := ANumber;
  Result.Title := ATitle;
end;

function QueryNames(const AQueries: TArray<TAtlasTrackerQuery>): string;
var
  mQuery: TAtlasTrackerQuery;
begin
  Result := '';
  for mQuery in AQueries do
  begin
    Result := Result + mQuery.Name + ';';
  end;
end;

function ProviderNamed(const AName: string): IAtlasTrackerProvider;
begin
  Result := nil;
  if AName = TAtlasTrackerTarget.cYouTrack then
  begin
    Result := TAtlasYouTrackTracker.Create;
  end
  else if AName = TAtlasTrackerTarget.cGitHub then
  begin
    Result := TAtlasGitHubTracker.Create;
  end;
end;

function NamedRules(const ACancelId: string): TAtlasTrackerStateRules;
begin
  Result := Default(TAtlasTrackerStateRules);
  Result.StateMachine := True;
  Result.FieldId := '82-11';
  Result.Current := 'In Bearbeitung';
  Result.Transitions := [TAtlasTrackerTransition.Create('review', 'Zur Prüfung geben'),
    TAtlasTrackerTransition.Create('zurueckgestellt', 'Zurückstellen'),
    TAtlasTrackerTransition.Create(ACancelId, 'Abbrechen')];
end;

end.
