/// <summary>Zugang des Moduls Tracker zum Issue-Tracker und zum Build-Server: Anbieter, Token, Transport und
/// Dialog.</summary>
/// <remarks>
/// Zugang des Moduls Tracker zum Issue-Tracker (#765, #1260) und zum
/// Build-Server (#763).
/// - TAtlasTrackerAccess (IAtlasTrackerAccess): Anbieter, Token und Transport
///   des Issue-Trackers für „Meine Issues“ und den Abschnitt Issue-Tracker.
///   Token im Anmeldespeicher (Ziel "Atlas:tracker:&amp;lt;Server&amp;gt;", Benutzer =
///   Anbieter), verdeckter Dialog, „Authorization: Bearer“ nur über https an die
///   API des Trackers.
/// - TAtlasCiAccess (IAtlasCiAccess): Anbieter des Build-Servers nach Namen,
///   Transport mit dem Zugang aus dem Anmeldespeicher und „Zugang zum
///   Build-Server hinterlegen …“ für die Kachel „Testergebnisse“. Wie die
///   Anmeldung geht, sagt der Anbieter (IAtlasCiProvider.Login, #1435):
///   Benutzer und Token, nur ein Token oder beides zur Wahl. GitHub Actions
///   nimmt ohne eigenen Eintrag das Token des Issue-Trackers beim selben
///   Server.
/// Anmeldespeicher, Transporte und Anbieter kommen als Schnittstellen bzw.
/// Fabriken aus Atlas.IDE.Tracker.Shell.Composition (Rolle Adapters); diese Unit
/// kennt keinen Adapter. Meldungen anonym, ohne Server, Benutzer und Token.
/// Transport und Provider laufen auch im Hintergrund-Thread, die Dialoge nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Access;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Alle Anbieter des Issue-Trackers, je Aufruf neu (der Hintergrund bekommt eigene).</summary>
  TAtlasTrackerProvidersFactory = reference to function: TArray<IAtlasTrackerProvider>;
  /// <summary>CI-Anbieter zum Namen ("jenkins"), je Aufruf neu; nil, wenn es ihn nicht gibt.</summary>
  TAtlasCiProviderFactory = reference to function(const AName: string): IAtlasCiProvider;

  /// <summary>Was beide Zugänge brauchen: Anmeldespeicher, Transporte und die Meldungsansicht.</summary>
  TAtlasAccessParts = record
    Credentials: IAtlasCiCredentialStore;
    Transports: IAtlasCiTransports;
    /// <summary>Zeile in die Meldungsansicht, sichtbar gemacht (folgt immer auf eine Aktion des Benutzers).</summary>
    Notice: TProc<string>;
    /// <summary>Ein Token des Issue-Trackers wurde gespeichert, im Hauptthread; nil = niemand fragt danach.</summary>
    TokenSaved: TProc;
    /// <summary>AText an Notice, sofern gesetzt.</summary>
    procedure Say(const AText: string);
  end;

/// <summary>Leert ein Token und überschreibt die Kopie im Speicher.</summary>
procedure WipeToken(var AToken: string);

type
  /// <summary>Zugang zum Build-Server; die Kachel „Testergebnisse“ hält ihn, auch im Hintergrund-Thread.</summary>
  IAtlasCiAccess = interface
    /// <summary>CI-Anbieter mit dem Namen AName; nil, wenn es ihn nicht gibt.</summary>
    ['{7C1F4E9B-2A6D-4B83-9E50-D84A3C7B1F62}']
    function Provider(const AName: string): IAtlasCiProvider;
    /// <summary>Transport für AJob mit dem Zugang aus dem Anmeldespeicher (ohne Dialog); im Hintergrund.</summary>
    function Transport(const AJob: TAtlasCiJob): IAtlasCiTransport;
    /// <summary>Zugang für AJob abfragen (Felder je Anbieter) und speichern; leere Felder entfernen ihn. True, wenn
    /// sich etwas geändert hat. Hauptthread.</summary>
    function EnterCredentials(const AJob: TAtlasCiJob): Boolean;
  end;

  TAtlasCiAccess = class(TInterfacedObject, IAtlasCiAccess)
  public const
    /// <summary>Benutzer eines Eintrags im Anmeldespeicher, der nur ein Token trägt (#1435).</summary>
    cTokenOnly = '(Token)';
  private
    FProviders: TAtlasCiProviderFactory;
    FParts: TAtlasAccessParts;
    /// <summary>Anmeldung, die der Anbieter von AJob verlangt; ohne Anbieter Benutzer und Token.</summary>
    function LoginOf(const AJob: TAtlasCiJob): TAtlasCiLogin;
    /// <summary>Gespeicherter Zugang für AJob, AUser leer bei einem Eintrag nur mit Token. Bei AKind Token
    /// ersatzweise das Token des Issue-Trackers. Leer ohne Eintrag.</summary>
    procedure ReadLogin(const AJob: TAtlasCiJob; AKind: TAtlasCiLoginKind; out AUser, AToken: string);
    /// <summary>Gespeicherter Benutzer für AJob zum Vorbelegen; das Token wird nie angezeigt.</summary>
    function StoredUser(const AJob: TAtlasCiJob): string;
    /// <summary>Dialog mit den Feldern der Art AKind; False bei Abbruch. Ein Token ohne Benutzer bekommt cTokenOnly
    /// als Benutzer, wenn die Art es erlaubt.</summary>
    function Ask(const AJob: TAtlasCiJob; AKind: TAtlasCiLoginKind; out AUser, AToken: string): Boolean;
    /// <summary>Zugang für AJob aus dem Anmeldespeicher entfernen; True, wenn es ihn gab.</summary>
    function Remove(const AJob: TAtlasCiJob): Boolean;
  public
    /// <summary>Zugang über die Anbieter AProviders und die Teile AParts (Anmeldespeicher, Transporte,
    /// Dialog).</summary>
    constructor Create(const AProviders: TAtlasCiProviderFactory; const AParts: TAtlasAccessParts);
    /// <inheritdoc/>
    function Provider(const AName: string): IAtlasCiProvider;
    /// <inheritdoc/>
    function Transport(const AJob: TAtlasCiJob): IAtlasCiTransport;
    /// <inheritdoc/>
    function EnterCredentials(const AJob: TAtlasCiJob): Boolean;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.IDE.Tracker.Issues.Texts;

procedure WipeToken(var AToken: string);
begin
  // Die Kopie des Tokens nicht im Speicher liegen lassen.
  if AToken <> '' then
  begin
    UniqueString(AToken);
    FillChar(PChar(AToken)^, Length(AToken) * SizeOf(Char), 0);
  end;
  AToken := '';
end;

{ TAtlasAccessParts }

procedure TAtlasAccessParts.Say(const AText: string);
begin
  if Assigned(Notice) then
  begin
    Notice(AText);
  end;
end;

{ TAtlasCiAccess }

constructor TAtlasCiAccess.Create(const AProviders: TAtlasCiProviderFactory; const AParts: TAtlasAccessParts);
begin
  inherited Create;
  FProviders := AProviders;
  FParts := AParts;
end;

function TAtlasCiAccess.LoginOf(const AJob: TAtlasCiJob): TAtlasCiLogin;
var
  mProvider: IAtlasCiProvider;
begin
  mProvider := Provider(AJob.Provider);
  if mProvider = nil then
  begin
    Exit(TAtlasCiLogin.Create(TAtlasCiLoginKind.UserAndToken, AJob.Server));
  end;
  Result := mProvider.Login(AJob);
end;

procedure TAtlasCiAccess.ReadLogin(const AJob: TAtlasCiJob; AKind: TAtlasCiLoginKind; out AUser, AToken: string);
begin
  AUser := '';
  AToken := '';
  if FParts.Credentials = nil then
  begin
    Exit;
  end;
  FParts.Credentials.Read(AJob.CredentialTarget, AUser, AToken);
  if (AToken = '') and (AKind = TAtlasCiLoginKind.Token) then
  begin
    FParts.Credentials.Read(TAtlasTrackerTarget.Create(AJob.Provider, AJob.Server, '', '').CredentialTarget, AUser,
      AToken);
  end;
  if AUser = cTokenOnly then
  begin
    AUser := '';
  end;
end;

function TAtlasCiAccess.StoredUser(const AJob: TAtlasCiJob): string;
var
  mToken: string;
begin
  // Nur der Benutzer wird vorbelegt; das gespeicherte Token wird nie angezeigt.
  ReadLogin(AJob, TAtlasCiLoginKind.UserAndToken, Result, mToken);
  WipeToken(mToken);
end;

function TAtlasCiAccess.Ask(const AJob: TAtlasCiJob; AKind: TAtlasCiLoginKind; out AUser, AToken: string): Boolean;
begin
  AUser := '';
  AToken := '';
  if AKind in [TAtlasCiLoginKind.Token, TAtlasCiLoginKind.PrivateToken] then
  begin
    Result := TAtlasTrackerViews.Prompts.AskToken(
      TAtlasTestResultsMessages.Fmt(TAtlasTestResultsMessageId.CiTokenTitle, [AJob.Server]),
      TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.TrackerLoginToken), AToken);
  end
  else
  begin
    AUser := StoredUser(AJob);
    Result := TAtlasTrackerViews.Prompts.AskCiLogin(AJob.Server, AKind = TAtlasCiLoginKind.TokenOrUser, AUser,
      AToken);
  end;
  if (AKind <> TAtlasCiLoginKind.UserAndToken) and (AUser = '') and (AToken <> '') then
  begin
    AUser := cTokenOnly;
  end;
end;

function TAtlasCiAccess.Remove(const AJob: TAtlasCiJob): Boolean;
begin
  Result := FParts.Credentials.Delete(AJob.CredentialTarget);
  if Result then
  begin
    FParts.Say(TAtlasTestResultsMessages.Text(TAtlasTestResultsMessageId.CiLoginRemoved));
  end
  else
  begin
    FParts.Say(TAtlasTestResultsMessages.Text(TAtlasTestResultsMessageId.CiLoginFailed));
  end;
end;

function TAtlasCiAccess.Provider(const AName: string): IAtlasCiProvider;
begin
  Result := nil;
  if Assigned(FProviders) then
  begin
    Result := FProviders(AName);
  end;
end;

function TAtlasCiAccess.Transport(const AJob: TAtlasCiJob): IAtlasCiTransport;
var
  mLogin: TAtlasCiLogin;
  mUser, mToken: string;
begin
  Result := nil;
  if FParts.Transports = nil then
  begin
    Exit;
  end;
  mLogin := LoginOf(AJob);
  // Ohne Eintrag fragt Atlas ohne Anmeldung (offene Server, öffentliche Repositorys).
  ReadLogin(AJob, mLogin.Kind, mUser, mToken);
  if mLogin.Kind = TAtlasCiLoginKind.PrivateToken then
  begin
    Result := FParts.Transports.PrivateToken(mLogin.Server, mToken);
  end
  else if (mLogin.Kind = TAtlasCiLoginKind.Token) or
    ((mLogin.Kind = TAtlasCiLoginKind.TokenOrUser) and (mUser = '')) then
  begin
    Result := FParts.Transports.Bearer(mLogin.Server, mToken);
  end
  else
  begin
    Result := FParts.Transports.Basic(mLogin.Server, mUser, mToken);
  end;
  WipeToken(mToken);
end;

function TAtlasCiAccess.EnterCredentials(const AJob: TAtlasCiJob): Boolean;
var
  mUser, mToken: string;
begin
  Result := False;
  if (FParts.Credentials = nil) or not Ask(AJob, LoginOf(AJob).Kind, mUser, mToken) then
  begin
    Exit;
  end;
  if (mUser = '') and (mToken = '') then
  begin
    Exit(Remove(AJob));
  end;
  if (mUser = '') or (mToken = '') then
  begin
    FParts.Say(TAtlasTestResultsMessages.Text(TAtlasTestResultsMessageId.CiLoginIncomplete));
    Exit;
  end;
  Result := FParts.Credentials.Write(AJob.CredentialTarget, mUser, mToken, '');
  WipeToken(mToken);
  // Anonym: weder Server noch Benutzer.
  if Result then
  begin
    FParts.Say(TAtlasTestResultsMessages.Text(TAtlasTestResultsMessageId.CiLoginSaved));
  end
  else
  begin
    FParts.Say(TAtlasTestResultsMessages.Text(TAtlasTestResultsMessageId.CiLoginFailed));
  end;
end;

end.
