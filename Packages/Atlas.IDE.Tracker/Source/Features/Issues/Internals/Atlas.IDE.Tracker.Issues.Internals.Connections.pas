/// <summary>Tracker-Verbindungen ohne VCL: persönliche und aus der Teamdatei, Token-Zustand und Prüfung der
/// Adresse.</summary>
/// <remarks>
/// Tracker-Verbindungen (#1260), ohne VCL und Open Tools API.
/// - TAtlasTrackerConnection (Atlas.IDE.Tracker.Issues.Contract.Connections): Name, Anbieter und Adresse eines
///   Trackers. Persönliche Verbindungen stehen in %APPDATA%\Atlas\settings.json unter issues.connections
///   (Atlas.IDE.Tracker.Issues.Internals.Settings, JSON-Text); eine Verbindung aus dem Abschnitt tracker der .atlas
///   (#486) kommt schreibgeschützt dazu („aus .atlas“).
/// - TAtlasTrackerConnections: Liste lesen und schreiben (Read, ToJson),
///   Adresse prüfen (nur https, ohne Benutzer, wie TAtlasTrackerTarget),
///   eindeutige Namen.
/// - Token: liegt nur im Anmeldespeicher von Windows unter
///   TAtlasTrackerTarget.CredentialTarget ("Atlas:tracker:&lt;Server&gt;"), nie in
///   der Liste. Zustand je Server: fehlt, gespeichert, geprüft, abgelehnt,
///   nicht erreichbar oder unerwartete Antwort.
/// - Check: „Verbindung prüfen“ fragt den Tracker einmal (ProbeUrl des
///   Anbieters, Zeitgrenze cCheckTimeoutMs) und ordnet die Antwort einem
///   Zustand zu. Ohne Klick kein Netz; das Netz kommt über IAtlasCiTransport.
///   Bei geprüftem Token erkennt sie auch die Sprache der Oberfläche
///   (YouTrack, #1263); die Seite merkt sie an der Verbindung ("language"),
///   damit die Vorgabe „Mir zugewiesen“ in dieser Sprache gilt.
/// - Zustand beim Beginnen und Beenden (#1266): je Verbindung optional
///   stateField, assigneeField, startState, endStates und endFields (#2123),
///   dazu reviewStates (#2126, #2127) und für GitHub githubStateTarget,
///   githubProject (#2134), githubLinkBranch (#2138) und githubPrBase (#2136);
///   leer gelten die globalen Einstellungen issues.*
///   (TAtlasTrackerWorkflow.ForConnection).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.Connections;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Connections;

type
  TAtlasTrackerConnections = class
  public const
    /// <summary>Zeitgrenze von „Verbindung prüfen“.</summary>
    cCheckTimeoutMs = 5000;
  public
    /// <summary>Persönliche Verbindungen aus dem JSON-Text der Liste; Einträge ohne Name, Anbieter oder Adresse und
    /// doppelte Namen entfallen (der Server meldet sie in settings.json).</summary>
    class function Read(const AJson: string): TArray<TAtlasTrackerConnection>; static;
    /// <summary>Liest bei jedem Aufruf die Verbindungen aus dem Wert, den AJson dann liefert.</summary>
    class function Reader(const AJson: TFunc<string>): TFunc<TArray<TAtlasTrackerConnection>>; static;
    /// <summary>Persönliche Verbindungen als JSON-Liste; Verbindungen aus der .atlas entfallen.</summary>
    class function ToJson(const AItems: TArray<TAtlasTrackerConnection>): string; static;
    /// <summary>Prüft die Adresse AUrl einer Verbindung: nicht leer, nur https, ohne Benutzer in der Adresse.</summary>
    class function CheckUrl(const AUrl: string): TAtlasTrackerUrlCheck; static;
    /// <summary>Index des Namens (ohne Groß-/Kleinschreibung, ohne Leerraum außen); -1 ohne.</summary>
    class function IndexOfName(const AItems: TArray<TAtlasTrackerConnection>; const AName: string): Integer; static;
    /// <summary>Name leer oder schon bei einer anderen Verbindung als AExcept vergeben.</summary>
    class function NameTaken(const AItems: TArray<TAtlasTrackerConnection>; const AName: string;
      AExcept: Integer): Boolean; static;
    /// <summary>Erster freier Name: ABase, sonst "ABase 2", "ABase 3" …</summary>
    class function FreeName(const AItems: TArray<TAtlasTrackerConnection>; const ABase: string): string; static;
    /// <summary>Zustand zur Antwort der Prüfung: AAnswered = eine Antwort kam (AStatus, AText).
    /// 200 mit "login" = geprüft, 401/403 = abgelehnt, ohne Antwort = nicht erreichbar, sonst unerwartet.</summary>
    class function StateOf(AAnswered: Boolean; AStatus: Integer; const AText: string): TAtlasTrackerTokenState;
      static;
    /// <summary>Erkannte Sprache (#1263) für ATarget: die erste Verbindung mit gleichem Anbieter und Server, die
    /// eine nennt; so gilt sie auch für den Tracker aus der .atlas. '' ohne.</summary>
    class function LanguageOf(const AItems: TArray<TAtlasTrackerConnection>;
      const ATarget: TAtlasTrackerTarget): string; static;
    /// <summary>Verbindung prüfen: ohne Transport (kein Token) „fehlt“, sonst ein GET auf ProbeUrl. Im
    /// Hintergrund.</summary>
    class function Check(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const ATransport: IAtlasCiTransport; ANow: TDateTime): TAtlasTrackerTokenStatus; static;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  System.Generics.Collections,
  System.JSON,
  System.Diagnostics,
  Atlas.IDE.Tracker.Issues.Internals.Templates,
  Atlas.IDE.Tracker.Issues.Internals.QueryTest,
  Atlas.Text.Json;

const
  cHttps = 'https://';

{ TAtlasTrackerConnections }

/// <summary>Paar AName mit der Liste AStates (mit Komma davor); '' ohne Zustände.</summary>
function StatesJson(const AName: string; const AStates: TArray<string>): string;
var
  mParts: TArray<string>;
  mState: string;
begin
  Result := '';
  if Length(AStates) = 0 then
  begin
    Exit;
  end;
  mParts := nil;
  for mState in AStates do
  begin
    mParts := mParts + [TJsonText.Quote(mState)];
  end;
  Result := ', ' + TJsonText.Quote(AName) + ': [' + string.Join(', ', mParts) + ']';
end;

/// <summary>', "AName": "AValue"'; '' ohne Wert.</summary>
function TextJson(const AName, AValue: string): string;
begin
  Result := '';
  if AValue <> '' then
  begin
    Result := ', ' + TJsonText.Quote(AName) + ': ' + TJsonText.Quote(AValue);
  end;
end;

/// <summary>Die Felder aus #1266, #2123, #2126 und #2134, nur wenn gesetzt: ', "stateField": …' usw.</summary>
function StateJson(const AItem: TAtlasTrackerConnection): string;
begin
  Result := '';
  if AItem.StateField <> '' then
  begin
    Result := Result + ', "stateField": ' + TJsonText.Quote(AItem.StateField);
  end;
  if AItem.AssigneeField <> '' then
  begin
    Result := Result + ', "assigneeField": ' + TJsonText.Quote(AItem.AssigneeField);
  end;
  if AItem.StartState <> '' then
  begin
    Result := Result + ', "startState": ' + TJsonText.Quote(AItem.StartState);
  end;
  Result := Result + StatesJson('endStates', AItem.EndStates) + StatesJson('reviewStates', AItem.ReviewStates) +
    StatesJson('endFields', AItem.EndFields);
  Result := Result + TextJson('githubStateTarget', AItem.GitHubStateTarget) +
    TextJson('githubProject', AItem.GitHubProject) + TextJson('githubPrBase', AItem.GitHubPrBase);
  // JSON-Wahrheitswert, nicht Text (#2138).
  if AItem.GitHubLinkBranch <> '' then
  begin
    Result := Result + ', ' + TJsonText.Quote('githubLinkBranch') + ': ' + AItem.GitHubLinkBranch;
  end;
end;

/// <summary>Wahrheitswert AName: TAtlasTrackerConnection.cOn bzw. cOff; '' ohne bzw. bei anderem Typ.</summary>
function FlagText(AItem: TJSONObject; const AName: string): string;
var
  mValue: TJSONValue;
begin
  Result := '';
  mValue := TJsonRead.Value(AItem, AName);
  if mValue is TJSONBool then
  begin
    Result := TAtlasTrackerConnection.cOff;
    if TJSONBool(mValue).AsBoolean then
    begin
      Result := TAtlasTrackerConnection.cOn;
    end;
  end;
end;

{ TAtlasTrackerConnections }

class function TAtlasTrackerConnections.Read(const AJson: string): TArray<TAtlasTrackerConnection>;
var
  mRoot: TJSONValue;
  mItem: TJSONValue;
  mConnection: TAtlasTrackerConnection;
begin
  Result := nil;
  if Trim(AJson) = '' then
  begin
    Exit;
  end;
  mRoot := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mRoot is TJSONArray) then
    begin
      Exit;
    end;
    for mItem in TJSONArray(mRoot) do
    begin
      if not (mItem is TJSONObject) then
      begin
        Continue;
      end;
      mConnection := TAtlasTrackerConnection.Create(TJsonRead.Text(TJSONObject(mItem), 'name'),
        TJsonRead.Text(TJSONObject(mItem), 'provider'), TJsonRead.Text(TJSONObject(mItem), 'url'));
      if (mConnection.Name = '') or (mConnection.Provider = '') or (mConnection.Url = '') or
        (IndexOfName(Result, mConnection.Name) >= 0) then
      begin
        Continue;
      end;
      mConnection.Language := TAtlasTrackerTemplates.NormalLanguage(TJsonRead.Text(TJSONObject(mItem), 'language'));
      mConnection.StateField := Trim(TJsonRead.Text(TJSONObject(mItem), 'stateField'));
      mConnection.AssigneeField := Trim(TJsonRead.Text(TJSONObject(mItem), 'assigneeField'));
      mConnection.StartState := Trim(TJsonRead.Text(TJSONObject(mItem), 'startState'));
      mConnection.EndStates := TJsonRead.TrimmedStrings(TJSONObject(mItem), 'endStates');
      mConnection.EndFields := TJsonRead.TrimmedStrings(TJSONObject(mItem), 'endFields');
      mConnection.ReviewStates := TJsonRead.TrimmedStrings(TJSONObject(mItem), 'reviewStates');
      mConnection.GitHubStateTarget := LowerCase(Trim(TJsonRead.Text(TJSONObject(mItem), 'githubStateTarget')));
      mConnection.GitHubProject := Trim(TJsonRead.Text(TJSONObject(mItem), 'githubProject'));
      mConnection.GitHubLinkBranch := FlagText(TJSONObject(mItem), 'githubLinkBranch');
      mConnection.GitHubPrBase := Trim(TJsonRead.Text(TJSONObject(mItem), 'githubPrBase'));
      Result := Result + [mConnection];
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasTrackerConnections.Reader(const AJson: TFunc<string>): TFunc<TArray<TAtlasTrackerConnection>>;
begin
  Result :=
    function: TArray<TAtlasTrackerConnection>
    begin
      Result := TAtlasTrackerConnections.Read(AJson());
    end;
end;

class function TAtlasTrackerConnections.ToJson(const AItems: TArray<TAtlasTrackerConnection>): string;
var
  mItem: TAtlasTrackerConnection;
  mParts: TArray<string>;
  mPart: string;
begin
  mParts := nil;
  for mItem in AItems do
  begin
    if not mItem.ReadOnly then
    begin
      mPart := '{"name": ' + TJsonText.Quote(mItem.Name) + ', "provider": ' + TJsonText.Quote(mItem.Provider) +
        ', "url": ' + TJsonText.Quote(mItem.Url);
      if mItem.Language <> '' then
      begin
        mPart := mPart + ', "language": ' + TJsonText.Quote(mItem.Language);
      end;
      mParts := mParts + [mPart + StateJson(mItem) + '}'];
    end;
  end;
  Result := '[' + string.Join(', ', mParts) + ']';
end;

class function TAtlasTrackerConnections.CheckUrl(const AUrl: string): TAtlasTrackerUrlCheck;
var
  mUrl, mHost: string;
  mSlash: Integer;
begin
  mUrl := Trim(AUrl);
  if mUrl = '' then
  begin
    Exit(TAtlasTrackerUrlCheck.Empty);
  end;
  if not SameText(Copy(mUrl, 1, Length(cHttps)), cHttps) then
  begin
    Exit(TAtlasTrackerUrlCheck.NotHttps);
  end;
  mHost := Copy(mUrl, Length(cHttps) + 1, MaxInt);
  mSlash := Pos('/', mHost);
  if mSlash > 0 then
  begin
    mHost := Copy(mHost, 1, mSlash - 1);
  end;
  // Benutzer oder Token in der Adresse („user:token@host“) nie: das Token gehört in den Anmeldespeicher.
  if Pos('@', mHost) > 0 then
  begin
    Exit(TAtlasTrackerUrlCheck.WithUser);
  end;
  if (mHost = '') or (Pos(' ', mUrl) > 0) or (TAtlasTrackerTarget.Create('', mUrl, '', '').Server = '') then
  begin
    Exit(TAtlasTrackerUrlCheck.Invalid);
  end;
  Result := TAtlasTrackerUrlCheck.Valid;
end;

class function TAtlasTrackerConnections.IndexOfName(const AItems: TArray<TAtlasTrackerConnection>;
  const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AItems) do
  begin
    if SameText(AItems[mIndex].Name, Trim(AName)) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

class function TAtlasTrackerConnections.NameTaken(const AItems: TArray<TAtlasTrackerConnection>;
  const AName: string; AExcept: Integer): Boolean;
var
  mIndex: Integer;
begin
  if Trim(AName) = '' then
  begin
    Exit(True);
  end;
  for mIndex := 0 to High(AItems) do
  begin
    if (mIndex <> AExcept) and SameText(AItems[mIndex].Name, Trim(AName)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasTrackerConnections.FreeName(const AItems: TArray<TAtlasTrackerConnection>;
  const ABase: string): string;
var
  mNumber: Integer;
begin
  Result := ABase;
  mNumber := 1;
  while IndexOfName(AItems, Result) >= 0 do
  begin
    Inc(mNumber);
    Result := ABase + ' ' + IntToStr(mNumber);
  end;
end;

class function TAtlasTrackerConnections.LanguageOf(const AItems: TArray<TAtlasTrackerConnection>;
  const ATarget: TAtlasTrackerTarget): string;
var
  mItem: TAtlasTrackerConnection;
begin
  Result := '';
  if ATarget.Server = '' then
  begin
    Exit;
  end;
  for mItem in AItems do
  begin
    if (mItem.Language <> '') and SameText(mItem.Provider, ATarget.Provider) and
      (mItem.Target.Server = ATarget.Server) then
    begin
      Exit(mItem.Language);
    end;
  end;
end;

/// <summary>Antwort ist ein JSON-Objekt mit einem nicht leeren "login" (YouTrack und GitHub).</summary>
function HasLogin(const AText: string): Boolean;
var
  mRoot: TJSONValue;
begin
  Result := False;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    if mRoot is TJSONObject then
    begin
      Result := TJsonRead.Text(TJSONObject(mRoot), 'login') <> '';
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasTrackerConnections.StateOf(AAnswered: Boolean; AStatus: Integer;
  const AText: string): TAtlasTrackerTokenState;
begin
  if not AAnswered then
  begin
    Exit(TAtlasTrackerTokenState.Unreachable);
  end;
  case AStatus of
    TAtlasHttpStatus.cOk:
      // Eine Anmeldeseite oder ein Proxy antwortet auch mit 200; geprüft ist nur, wer den Benutzer nennt.
      if HasLogin(AText) then
      begin
        Result := TAtlasTrackerTokenState.Verified;
      end
      else
      begin
        Result := TAtlasTrackerTokenState.Unexpected;
      end;
    TAtlasHttpStatus.cUnauthorized, TAtlasHttpStatus.cForbidden:
      Result := TAtlasTrackerTokenState.Rejected;
  else
    Result := TAtlasTrackerTokenState.Unexpected;
  end;
end;

class function TAtlasTrackerConnections.Check(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport; ANow: TDateTime): TAtlasTrackerTokenStatus;
var
  mUrl, mText: string;
  mStatus: Integer;
  mError: TAtlasCiFetchError;
  mAnswered: Boolean;
  mWatch: TStopwatch;
  mRest: Int64;
begin
  if ATransport = nil then
  begin
    Exit(TAtlasTrackerTokenStatus.Create(TAtlasTrackerTokenState.Missing, ANow, 0));
  end;
  mUrl := '';
  if AProvider <> nil then
  begin
    mUrl := AProvider.ProbeUrl(ATarget);
  end;
  if mUrl = '' then
  begin
    Exit(TAtlasTrackerTokenStatus.Create(TAtlasTrackerTokenState.Unexpected, ANow, 0));
  end;
  mWatch := TStopwatch.StartNew;
  mAnswered := ATransport.Get(mUrl, cCheckTimeoutMs, mStatus, mText, mError);
  if not mAnswered then
  begin
    mStatus := 0;
  end;
  Result := TAtlasTrackerTokenStatus.Create(StateOf(mAnswered, mStatus, mText), ANow, mStatus);
  if Result.State <> TAtlasTrackerTokenState.Verified then
  begin
    Exit;
  end;
  // In der restlichen Zeit: Sprache der Oberfläche für die Vorgabe der Abfrage (#1263).
  mRest := cCheckTimeoutMs - mWatch.ElapsedMilliseconds;
  if mRest > 0 then
  begin
    Result.Language := TAtlasTrackerQueryTest.DetectLanguage(AProvider, ATarget, ATransport, Integer(mRest));
  end;
end;

end.
