/// <summary>Zugang des Moduls Tracker zum Issue-Tracker: Anbieter, Token und Transport.</summary>
/// <remarks>
/// Zugang des Moduls Tracker zum Issue-Tracker (#765, #1260): TAtlasTrackerAccess erfüllt IAtlasTrackerAccess aus
/// Atlas.IDE.Tracker.Issues.Contract mit Anbietern, Token und Transport für „Meine Issues“ und den Abschnitt
/// Issue-Tracker; der Dialog kommt über TAtlasTrackerViews.Prompts. Token im Anmeldespeicher (Ziel
/// "Atlas:tracker:&lt;Server&gt;", Benutzer = Anbieter), verdeckter Dialog, „Authorization: Bearer“ nur über https an
/// die API des Trackers. Meldungen anonym, ohne Server und Token. Anlegen nur in Atlas.IDE.Tracker.Shell.Composition.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Providers.TrackerAccess;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Access;

type
  TAtlasTrackerAccess = class(TInterfacedObject, IAtlasTrackerAccess)
  public const
    cComment = 'Atlas: Issue-Tracker';
  private
    FProviders: TAtlasTrackerProvidersFactory;
    FParts: TAtlasAccessParts;
    /// <summary>Meldung nach dem Speichern der Anmeldung; AOk sagt, ob es gelang.</summary>
    procedure SavedOrFailed(AOk: Boolean);
  public
    /// <summary>Zugang mit den Anbietern aus AProviders und den Teilen AParts.</summary>
    constructor Create(const AProviders: TAtlasTrackerProvidersFactory; const AParts: TAtlasAccessParts);
    /// <inheritdoc/>
    function Providers: TArray<IAtlasTrackerProvider>;
    /// <inheritdoc/>
    function Provider(const AName: string): IAtlasTrackerProvider;
    /// <inheritdoc/>
    function HasToken(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    function EnterToken(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    function RemoveToken(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    function Transport(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
    /// <summary>Transport über AAccess ohne Dialog, auch im Hintergrund; nil ohne Zugang oder Token (kein Netz).
    /// </summary>
    /// <remarks>AAccess als Wert: Der Aufrufer reicht seine Variable herein, die der Hauptthread beim Entladen
    /// leert; die eigene Kopie hält den Zugang bis zum Ende.</remarks>
    class function TransportOver(AAccess: IAtlasTrackerAccess; const AProvider: IAtlasTrackerProvider;
      const ATarget: TAtlasTrackerTarget): IAtlasCiTransport; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.Views,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.TokenWipe;

{ TAtlasTrackerAccess }

constructor TAtlasTrackerAccess.Create(const AProviders: TAtlasTrackerProvidersFactory;
  const AParts: TAtlasAccessParts);
begin
  inherited Create;
  FProviders := AProviders;
  FParts := AParts;
end;

procedure TAtlasTrackerAccess.SavedOrFailed(AOk: Boolean);
begin
  if AOk then
  begin
    FParts.Say(TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.TrackerLoginSaved));
  end
  else
  begin
    FParts.Say(TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.TrackerLoginFailed));
  end;
end;

function TAtlasTrackerAccess.Providers: TArray<IAtlasTrackerProvider>;
begin
  Result := nil;
  if Assigned(FProviders) then
  begin
    Result := FProviders();
  end;
end;

function TAtlasTrackerAccess.Provider(const AName: string): IAtlasTrackerProvider;
var
  mProvider: IAtlasTrackerProvider;
begin
  Result := nil;
  for mProvider in Providers do
  begin
    if SameText(mProvider.Name, Trim(AName)) then
    begin
      Exit(mProvider);
    end;
  end;
end;

function TAtlasTrackerAccess.HasToken(const ATarget: TAtlasTrackerTarget): Boolean;
var
  mUser, mToken: string;
begin
  Result := False;
  if (ATarget.CredentialTarget = '') or (FParts.Credentials = nil) then
  begin
    Exit;
  end;
  Result := FParts.Credentials.Read(ATarget.CredentialTarget, mUser, mToken) and (mToken <> '');
  WipeToken(mToken);
end;

function TAtlasTrackerAccess.EnterToken(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): Boolean;
var
  mToken: string;
begin
  Result := False;
  // Das Token geht nur über https an den eingetragenen Server; ohne https gar nicht erst speichern.
  if not ATarget.Secure then
  begin
    FParts.Say(TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.TrackerLoginInsecure));
    Exit;
  end;
  mToken := '';
  if (FParts.Credentials = nil) or not TAtlasTrackerViews.Prompts.AskToken(
    TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.TrackerLoginTitle, [AProvider.Caption, ATarget.Server]),
    TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.TrackerLoginToken), mToken) then
  begin
    Exit;
  end;
  if mToken = '' then
  begin
    Exit(RemoveToken(ATarget));
  end;
  Result := FParts.Credentials.Write(ATarget.CredentialTarget, AProvider.Name, mToken, cComment);
  WipeToken(mToken);
  // Anonym: weder Server noch Projekt.
  SavedOrFailed(Result);
  if Result and Assigned(FParts.TokenSaved) then
  begin
    FParts.TokenSaved();
  end;
end;

function TAtlasTrackerAccess.RemoveToken(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := True;
  if (ATarget.CredentialTarget = '') or (FParts.Credentials = nil) then
  begin
    Exit;
  end;
  Result := FParts.Credentials.Delete(ATarget.CredentialTarget);
  if Result then
  begin
    FParts.Say(TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.TrackerLoginRemoved));
  end
  else
  begin
    FParts.Say(TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.TrackerLoginFailed));
  end;
end;

function TAtlasTrackerAccess.Transport(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
var
  mUser, mToken: string;
begin
  Result := nil;
  if (AProvider = nil) or not ATarget.Secure or (FParts.Credentials = nil) or (FParts.Transports = nil) then
  begin
    Exit;
  end;
  // Ohne Token kein Transport (kein Netz). „Authorization: Bearer“ nur über https an die API des Trackers.
  if FParts.Credentials.Read(ATarget.CredentialTarget, mUser, mToken) and (mToken <> '') then
  begin
    Result := FParts.Transports.Bearer(AProvider.ApiServer(ATarget), mToken);
  end;
  WipeToken(mToken);
end;

class function TAtlasTrackerAccess.TransportOver(AAccess: IAtlasTrackerAccess;
  const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
begin
  Result := nil;
  if AAccess <> nil then
  begin
    Result := AAccess.Transport(AProvider, ATarget);
  end;
end;

end.
