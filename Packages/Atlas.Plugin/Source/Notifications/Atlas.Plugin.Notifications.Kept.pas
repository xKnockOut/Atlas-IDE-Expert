/// <summary>Dauerhafter Verlauf je Quelle in der Benachrichtigungszentrale, ohne VCL: Anmeldung, Einträge und
/// Rückmeldung an die Quelle.</summary>
/// <remarks>
/// Teil von TAtlasNotificationCenter (#3743); das Speichern macht die Quelle. Rückrufe laufen außerhalb jeder Sperre,
/// höchstens einer je Aufruf und Quelle, und vor den Beobachtern: Was die Oberfläche danach zeigt, hat die Quelle schon
/// gespeichert. Ein Fehler darin stört die Änderung nicht. Wird das Modul der Quelle entladen, nimmt RemoveOwned seine
/// Rückrufe heraus; der Verlauf bleibt angemeldet, damit ein neues Keep und Put die stehen gebliebenen Einträge
/// ersetzt.</remarks>
unit Atlas.Plugin.Notifications.Kept;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Contract.Kept,
  Atlas.Plugin.Notifications.Entries,
  Atlas.Plugin.Notifications.Listeners;

type
  /// <summary>Verlauf je Quelle, Teil einer Zentrale, die auch die Referenzen zählt.</summary>
  TAtlasNotificationHistory = class(TAggregatedObject, IAtlasNotificationHistory)
  private
    /// <summary>Einträge der Zentrale; gehören ihr.</summary>
    FEntries: TAtlasNotificationEntries;
    /// <summary>Beobachter der Zentrale; gehören ihr.</summary>
    FListeners: TAtlasNotificationListeners;
    /// <summary>Schützt FOwners.</summary>
    FLock: TCriticalSection;
    /// <summary>Angemeldete Quellen (kleingeschrieben).</summary>
    FOwners: TDictionary<string, TAtlasKeptNotificationOwner>;
    /// <summary>Jeder Quelle die Schlüssel ihrer Verlaufseinträge aus AEntries melden, mit ARemoved über Removed, sonst
    /// über MarkedRead.</summary>
    procedure Report(const AEntries: TArray<TAtlasNotificationData>; ARemoved: Boolean);
  public
    /// <summary>Teil der Zentrale AController mit deren Einträgen und Beobachtern.</summary>
    constructor Create(const AController: IInterface; AEntries: TAtlasNotificationEntries;
      AListeners: TAtlasNotificationListeners);
    /// <summary>Gibt Anmeldungen und Sperre frei.</summary>
    destructor Destroy; override;
    { IAtlasNotificationHistory }
    /// <inheritdoc/>
    procedure Keep(const ASource: string; const AOwner: TAtlasKeptNotificationOwner);
    /// <inheritdoc/>
    procedure Release(const ASource: string);
    /// <inheritdoc/>
    function Put(const ASource: string; const AEntries: TArray<TAtlasKeptNotification>): TAtlasNotificationMode;
    /// <inheritdoc/>
    procedure Drop(const ASource: string; const AKeys: TArray<string>);
    /// <inheritdoc/>
    procedure SetRead(const ASource: string; const AKeys: TArray<string>);
    /// <inheritdoc/>
    function DaysOf(const ASource: string): Integer;
    /// <inheritdoc/>
    procedure MarkSourceRead(const ASource: string);
    /// <inheritdoc/>
    procedure ClearSource(const ASource: string);
    { für die Zentrale }
    /// <summary>Einträge nach AMatch als gelesen markieren und den Quellen melden.</summary>
    procedure MarkRead(const AMatch: TAtlasNotificationMatch);
    /// <summary>Rückrufe, deren Code AOwned gehört, herausnehmen; Ergebnis: ihre Zahl. Freigegeben werden sie außerhalb
    /// der Sperre.</summary>
    function RemoveOwned(const AOwned: TAtlasOwnedCode): Integer;
  end;

implementation

uses
  Atlas.Text.Reporting;

/// <summary>Schlüssel der Einträge aus AEntries, die zum Verlauf der Quelle ASource gehören.</summary>
function KeysOf(const AEntries: TArray<TAtlasNotificationData>; const ASource: string): TArray<string>;
var
  mEntry: TAtlasNotificationData;
begin
  Result := nil;
  for mEntry in AEntries do
  begin
    if mEntry.Kept and mEntry.IsFrom(ASource) then
    begin
      Result := Result + TArray<string>.Create(mEntry.Key);
    end;
  end;
end;

/// <summary>Setzt ACallback auf nil und liefert 1, wenn sein Code AOwned gehört; sonst 0.</summary>
function DropCallback(var ACallback: TProc<TArray<string>>; const AOwned: TAtlasOwnedCode): Integer;
begin
  Result := 0;
  if Assigned(ACallback) and AOwned(PPointer(@ACallback)^) then
  begin
    ACallback := nil;
    Result := 1;
  end;
end;

{ TAtlasNotificationHistory }

constructor TAtlasNotificationHistory.Create(const AController: IInterface; AEntries: TAtlasNotificationEntries;
  AListeners: TAtlasNotificationListeners);
begin
  inherited Create(AController);
  FEntries := AEntries;
  FListeners := AListeners;
  FLock := TCriticalSection.Create;
  FOwners := TDictionary<string, TAtlasKeptNotificationOwner>.Create;
end;

destructor TAtlasNotificationHistory.Destroy;
begin
  FOwners.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TAtlasNotificationHistory.Keep(const ASource: string; const AOwner: TAtlasKeptNotificationOwner);
var
  mSource: string;
  mBefore: TAtlasKeptNotificationOwner;
begin
  if ASource = '' then
  begin
    Exit;
  end;
  mSource := LowerCase(ASource);
  FLock.Enter;
  try
    // mBefore hält die bisherigen Rückrufe, bis die Sperre frei ist.
    if not FOwners.TryGetValue(mSource, mBefore) then
    begin
      mBefore := Default(TAtlasKeptNotificationOwner);
    end;
    FOwners.AddOrSetValue(mSource, AOwner);
  finally
    FLock.Leave;
  end;
  FEntries.OpenHistory(ASource);
  if mBefore.Days <> AOwner.Days then
  begin
    FListeners.Changed;
  end;
end;

procedure TAtlasNotificationHistory.Release(const ASource: string);
var
  mSource: string;
  mOwner: TAtlasKeptNotificationOwner;
begin
  mSource := LowerCase(ASource);
  FLock.Enter;
  try
    // mOwner hält die Rückrufe, bis die Sperre frei ist.
    if FOwners.TryGetValue(mSource, mOwner) then
    begin
      FOwners.Remove(mSource);
    end;
  finally
    FLock.Leave;
  end;
  if FEntries.CloseHistory(ASource) then
  begin
    FListeners.Changed;
  end;
end;

function TAtlasNotificationHistory.Put(const ASource: string;
  const AEntries: TArray<TAtlasKeptNotification>): TAtlasNotificationMode;
begin
  if FEntries.Put(ASource, AEntries, Result) then
  begin
    FListeners.Changed;
  end;
end;

procedure TAtlasNotificationHistory.Drop(const ASource: string; const AKeys: TArray<string>);
begin
  if FEntries.Remove(TAtlasNotificationMatches.WithKeys(ASource, AKeys)) <> nil then
  begin
    FListeners.Changed;
  end;
end;

procedure TAtlasNotificationHistory.SetRead(const ASource: string; const AKeys: TArray<string>);
begin
  if FEntries.MarkRead(TAtlasNotificationMatches.WithKeys(ASource, AKeys)) <> nil then
  begin
    FListeners.Changed;
  end;
end;

function TAtlasNotificationHistory.DaysOf(const ASource: string): Integer;
var
  mOwner: TAtlasKeptNotificationOwner;
begin
  Result := 0;
  FLock.Enter;
  try
    if FOwners.TryGetValue(LowerCase(ASource), mOwner) then
    begin
      Result := mOwner.Days;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasNotificationHistory.MarkSourceRead(const ASource: string);
begin
  MarkRead(TAtlasNotificationMatches.OfSource(ASource));
end;

procedure TAtlasNotificationHistory.MarkRead(const AMatch: TAtlasNotificationMatch);
var
  mRead: TArray<TAtlasNotificationData>;
begin
  mRead := FEntries.MarkRead(AMatch);
  if mRead <> nil then
  begin
    Report(mRead, False);
    FListeners.Changed;
  end;
end;

procedure TAtlasNotificationHistory.ClearSource(const ASource: string);
begin
  Report(FEntries.Remove(TAtlasNotificationMatches.OfSource(ASource)), True);
  FListeners.Changed;
end;

procedure TAtlasNotificationHistory.Report(const AEntries: TArray<TAtlasNotificationData>; ARemoved: Boolean);
const
  cOrigin = 'Verlauf der Benachrichtigungen'; // german-ok: Protokoll
var
  mOwners: TArray<TPair<string, TAtlasKeptNotificationOwner>>;
  mOwner: TPair<string, TAtlasKeptNotificationOwner>;
  mCallback: TProc<TArray<string>>;
  mKeys: TArray<string>;
begin
  FLock.Enter;
  try
    mOwners := FOwners.ToArray;
  finally
    FLock.Leave;
  end;
  for mOwner in mOwners do
  begin
    mCallback := mOwner.Value.MarkedRead;
    if ARemoved then
    begin
      mCallback := mOwner.Value.Removed;
    end;
    mKeys := KeysOf(AEntries, mOwner.Key);
    if (mKeys <> nil) and Assigned(mCallback) then
      try
        mCallback(mKeys);
      except
        // Ein Fehler in der Quelle darf weder die Änderung noch die anderen Quellen stören.
        on E: Exception do
        begin
          TReporting.Failed(cOrigin, E);
        end;
      end;
  end;
end;

function TAtlasNotificationHistory.RemoveOwned(const AOwned: TAtlasOwnedCode): Integer;
var
  mOwners: TArray<TPair<string, TAtlasKeptNotificationOwner>>;
  mPair: TPair<string, TAtlasKeptNotificationOwner>;
  mOwner: TAtlasKeptNotificationOwner;
begin
  Result := 0;
  FLock.Enter;
  try
    // mOwners hält die Rückrufe, bis die Sperre frei ist.
    mOwners := FOwners.ToArray;
    for mPair in mOwners do
    begin
      mOwner := mPair.Value;
      Inc(Result, DropCallback(mOwner.MarkedRead, AOwned) + DropCallback(mOwner.Removed, AOwned));
      FOwners.AddOrSetValue(mPair.Key, mOwner);
    end;
  finally
    FLock.Leave;
  end;
end;

end.
