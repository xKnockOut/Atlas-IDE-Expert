/// <summary>Einträge der Benachrichtigungszentrale unter einer Sperre, ohne VCL: Liste, Verhalten je Quelle und
/// Eintragsklasse.</summary>
/// <remarks>
/// Stand der Benachrichtigungszentrale (#601, Verlauf #3743), aus TAtlasNotificationCenter ausgelagert:
/// - TAtlasNotificationEntries hält Einträge, Verhalten je Quelle und ob die Zentrale an ist unter derselben Sperre;
///   sonst entstünde beim Ausschalten noch ein Eintrag. Neueste zuerst. Die Liste sagt nur, was sich geändert hat;
///   Beobachter und Quellen rufen TAtlasNotificationCenter und TAtlasNotificationHistory außerhalb der Sperre.
/// - Zwei Arten von Einträgen: Sitzungseinträge (Key leer) werden zusammengefasst und gekürzt; Einträge eines Verlaufs
///   haben einen Schlüssel und behalten Zeit und Gelesen-Stand ihrer Quelle.
/// - Einträge sind nach außen unveränderlich, Änderungen ersetzen sie durch Kopien. Alle Kopien teilen dieselben
///   Aktionen und dasselbe Bild, auch über Zusammenfassen und Ersetzen hinweg. Was die Liste verlässt, verliert beides:
///   Eine Kopie im offenen Fenster ruft so später keinen Code eines inzwischen entladenen Moduls und gibt keinen frei,
///   denn DropOwned erreicht nur Einträge der Liste.
/// </remarks>
unit Atlas.Plugin.Notifications.Entries;

interface

uses
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Contract.Kept,
  Atlas.Plugin.Notifications.Listeners;

type
  /// <summary>Was ein Eintrag aufruft.</summary>
  TAtlasNotificationCode = record
    /// <summary>Aktionen des Eintrags.</summary>
    Actions: TArray<TAtlasNotificationAction>;
    /// <summary>Bild des Eintrags; nil = keins.</summary>
    Picture: TAtlasNotificationPicture;
  end;

  /// <summary>Aktionen und Bild eines Eintrags, geteilt von allen seinen Kopien; nur für die Zentrale.</summary>
  IAtlasNotificationShared = interface
    ['{8B1F4C3E-6A2D-4E97-B05C-3D9E1A7F2C68}']
    /// <summary>Aktionen des Eintrags.</summary>
    function Actions: TArray<TAtlasNotificationAction>;
    /// <summary>Bild des Eintrags; nil = keins.</summary>
    function Picture: TAtlasNotificationPicture;
    /// <summary>Aktionen und Bild für alle Kopien durch ACode ersetzen; die bisherigen kommen hinten an AReleased,
    /// damit der Aufrufer sie außerhalb seiner Sperre freigibt.</summary>
    procedure Exchange(const ACode: TAtlasNotificationCode; var AReleased: TArray<TAtlasNotificationCode>);
    /// <summary>Aktionen und Bild mit Code von AOwned verwerfen; Ergebnis: Zahl der verworfenen.</summary>
    function DropOwned(const AOwned: TAtlasOwnedCode): Integer;
  end;

  /// <summary>Werte eines Eintrags.</summary>
  TAtlasNotificationData = record
    /// <summary>Kennung in der Zentrale; bleibt beim Zusammenfassen und Ersetzen gleich.</summary>
    Id: Integer;
    /// <summary>Quelle, z. B. "build" (TAtlasNotificationSources).</summary>
    Source: string;
    /// <summary>Schwere des Hinweises.</summary>
    Severity: TAtlasNotificationSeverity;
    /// <summary>Titel ohne Zähler.</summary>
    Title: string;
    /// <summary>Text unter dem Titel.</summary>
    Text: string;
    /// <summary>Zeitpunkt (Ortszeit).</summary>
    Time: TDateTime;
    /// <summary>Wie oft der Hinweis kam; im Verlauf immer 1.</summary>
    Count: Integer;
    /// <summary>Gelesen?</summary>
    Read: Boolean;
    /// <summary>Schlüssel im Verlauf der Quelle; leer bei Einträgen der Sitzung.</summary>
    Key: string;
    /// <summary>Aktionen und Bild, geteilt mit allen Kopien.</summary>
    Shared: IAtlasNotificationShared;
    /// <summary>Hinweis der Sitzung für TAtlasNotificationEntries.Add, noch ohne Kennung und Aktionen.</summary>
    class function Notice(const ASource: string; ASeverity: TAtlasNotificationSeverity; const ATitle, AText: string;
      ATime: TDateTime): TAtlasNotificationData; static;
    /// <summary>Gehört der Eintrag zum Verlauf seiner Quelle?</summary>
    function Kept: Boolean;
    /// <summary>Stammt der Eintrag aus ASource (ohne Groß-/Kleinschreibung)? '' = jede Quelle.</summary>
    function IsFrom(const ASource: string): Boolean;
  end;

  /// <summary>Eintrag mit Zugang zu seinen Werten; nur für die Zentrale.</summary>
  IAtlasNotificationEntry = interface(IAtlasNotification)
    ['{2E7A9D41-C85B-4F13-9A6E-0B4D7C2F81A5}']
    /// <summary>Schlüssel wie in Data, ohne die übrigen Werte zu kopieren (Suche in langen Verläufen).</summary>
    function Key: string;
    /// <summary>Alle Werte des Eintrags samt Schlüssel, geteilten Aktionen und Bild.</summary>
    function Data: TAtlasNotificationData;
  end;

  /// <summary>Welche Einträge eine Änderung trifft. Läuft unter der Sperre der Liste.</summary>
  TAtlasNotificationMatch = reference to function(const AEntry: TAtlasNotificationData): Boolean;

  /// <summary>Auswahlen für TAtlasNotificationEntries.MarkRead und Remove.</summary>
  TAtlasNotificationMatches = class
  public
    /// <summary>Alle Einträge.</summary>
    class function All: TAtlasNotificationMatch; static;
    /// <summary>Der Eintrag mit der Kennung AId.</summary>
    class function ById(AId: Integer): TAtlasNotificationMatch; static;
    /// <summary>Alle Einträge der Quelle ASource; '' = alle Quellen.</summary>
    class function OfSource(const ASource: string): TAtlasNotificationMatch; static;
    /// <summary>Einträge im Verlauf der Quelle ASource mit einem Schlüssel aus AKeys.</summary>
    class function WithKeys(const ASource: string; const AKeys: TArray<string>): TAtlasNotificationMatch; static;
  end;

  /// <summary>Threadsichere Einträge der Zentrale, neueste zuerst.</summary>
  TAtlasNotificationEntries = class
  public const
    /// <summary>Gleichartige Hinweise der Sitzung innerhalb dieser Sekunden werden zusammengefasst.</summary>
    cMergeSeconds = 10;
  private
    /// <summary>Schützt alle Felder dieser Klasse.</summary>
    FLock: TCriticalSection;
    /// <summary>Einträge, neueste zuerst.</summary>
    FItems: TList<IAtlasNotificationEntry>;
    /// <summary>Verhalten je Quelle (kleingeschrieben); ohne Eintrag Show.</summary>
    FModes: TDictionary<string, TAtlasNotificationMode>;
    /// <summary>Quellen mit angemeldetem Verlauf (kleingeschrieben).</summary>
    FHistories: TList<string>;
    /// <summary>Nimmt die Liste Einträge auf?</summary>
    FEnabled: Boolean;
    /// <summary>Zuletzt vergebene Kennung.</summary>
    FNextId: Integer;
    /// <summary>Höchstzahl der Sitzungseinträge.</summary>
    FMaxEntries: Integer;
    /// <summary>Stelle von ASource in FHistories; -1 ohne Verlauf.</summary>
    function HistoryIndex(const ASource: string): Integer;
    /// <summary>Verhalten der Quelle; ausgeschaltet Show.</summary>
    function CurrentMode(const ASource: string): TAtlasNotificationMode;
    /// <summary>Neuer, ungelesener Eintrag der Quelle ASource mit der nächsten Kennung, ohne Aktionen und Bild.
    /// </summary>
    function NewData(const ASource: string): TAtlasNotificationData;
    /// <summary>Stelle des gleichartigen Sitzungseintrags (dieselbe Quelle und derselbe Titel, letzte Meldung höchstens
    /// cMergeSeconds vor ANotice); -1 ohne.</summary>
    function IndexToMerge(const ANotice: TAtlasNotificationData): Integer;
    /// <summary>Stelle des Eintrags AKey im Verlauf der Quelle ASource; -1 ohne.</summary>
    function IndexOfKey(const ASource, AKey: string): Integer;
    /// <summary>Stelle für den Eintrag AEntry eines Verlaufs: nach Zeit, neueste zuerst; bei gleicher Zeit nach
    /// Schlüssel, damit die Reihenfolge nach jedem Laden dieselbe ist.</summary>
    function IndexByTime(const AEntry: TAtlasNotificationData): Integer;
    // AReleased sammelt in den folgenden Routinen die bisherigen Aktionen und Bilder. Der Aufrufer hält sie, bis die
    // Sperre frei ist: Was sie einfangen, darf beim Freigeben wieder melden.
    /// <summary>AEntry einsortieren oder seinen Eintrag ersetzen.</summary>
    procedure PutOne(const ASource: string; const AEntry: TAtlasKeptNotification;
      var AReleased: TArray<TAtlasNotificationCode>);
    /// <summary>Eintrag AIndex herausnehmen und seine Aktionen und sein Bild leeren.</summary>
    procedure Take(AIndex: Integer; var AReleased: TArray<TAtlasNotificationCode>);
    /// <summary>Die ältesten Sitzungseinträge über FMaxEntries herausnehmen.</summary>
    procedure TakeSurplus(var AReleased: TArray<TAtlasNotificationCode>);
    /// <summary>Einträge nach AMatch herausnehmen; Ergebnis: diese Einträge.</summary>
    function Cut(const AMatch: TAtlasNotificationMatch;
      var AReleased: TArray<TAtlasNotificationCode>): TArray<TAtlasNotificationData>;
  public
    /// <summary>Leere, eingeschaltete Liste für höchstens AMaxEntries Sitzungseinträge.</summary>
    constructor Create(AMaxEntries: Integer);
    /// <summary>Gibt Einträge, Verhalten und Sperre frei.</summary>
    destructor Destroy; override;
    /// <summary>Hinweis der Sitzung (TAtlasNotificationData.Notice) aufnehmen oder mit einem gleichartigen
    /// zusammenfassen. AMode ist das Verhalten der Quelle; False, wenn kein Eintrag entstand.</summary>
    function Add(const ANotice: TAtlasNotificationData; const AActions: TArray<TAtlasNotificationAction>;
      out AMode: TAtlasNotificationMode): Boolean;
    /// <summary>Einträge in den angemeldeten Verlauf der Quelle ASource aufnehmen; solche ohne Schlüssel werden
    /// übergangen. AMode ist das Verhalten der Quelle; False, wenn sich nichts geändert hat.</summary>
    function Put(const ASource: string; const AEntries: TArray<TAtlasKeptNotification>;
      out AMode: TAtlasNotificationMode): Boolean;
    /// <summary>Verlauf der Quelle ASource annehmen; ohne Wirkung, wenn sie schon einen hat.</summary>
    procedure OpenHistory(const ASource: string);
    /// <summary>Verlauf der Quelle ASource schließen und seine Einträge entfernen; False, wenn sie keinen hatte.
    /// </summary>
    function CloseHistory(const ASource: string): Boolean;
    /// <summary>Alle Einträge, neueste zuerst.</summary>
    function ToArray: TArray<IAtlasNotification>;
    /// <summary>Ungelesene Einträge nach AMatch als gelesen markieren; Ergebnis: diese Einträge.</summary>
    function MarkRead(const AMatch: TAtlasNotificationMatch): TArray<TAtlasNotificationData>;
    /// <summary>Einträge nach AMatch entfernen; Ergebnis: diese Einträge.</summary>
    function Remove(const AMatch: TAtlasNotificationMatch): TArray<TAtlasNotificationData>;
    /// <summary>Aktionen und Bilder, deren Code AOwned gehört, aus allen Einträgen und ihren Kopien nehmen; Ergebnis:
    /// ihre Zahl.</summary>
    function DropOwned(const AOwned: TAtlasOwnedCode): Integer;
    /// <summary>Verhalten der Quelle; ausgeschaltet Show.</summary>
    function ModeOf(const ASource: string): TAtlasNotificationMode;
    /// <summary>Verhalten der Quelle setzen; Show entfernt den Eintrag.</summary>
    procedure SetMode(const ASource: string; AMode: TAtlasNotificationMode);
    /// <summary>Alle Verhalten durch die aus notifications.sources ersetzen.</summary>
    procedure ApplyModes(const ASpec: string);
    /// <summary>Nimmt die Liste Einträge auf?</summary>
    function Enabled: Boolean;
    /// <summary>Ein- oder ausschalten; Ausschalten leert die Liste. False, wenn sich nichts geändert hat.</summary>
    function SetEnabled(AValue: Boolean): Boolean;
    /// <summary>Höchstzahl der Sitzungseinträge.</summary>
    function MaxEntries: Integer;
    /// <summary>Höchstzahl der Sitzungseinträge setzen; True, wenn dadurch ältere wegfielen.</summary>
    function SetMaxEntries(AValue: Integer): Boolean;
  end;

/// <summary>Höhere der beiden Schweren.</summary>
function WorseSeverity(ALeft, ARight: TAtlasNotificationSeverity): TAtlasNotificationSeverity;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Notifications.Sources;

type
  /// <summary>Geteilte Aktionen und Bild; Änderungen ersetzen sie unter der Sperre; Leser behalten den Stand zum
  /// Zeitpunkt des Lesens.</summary>
  TSharedCode = class(TInterfacedObject, IAtlasNotificationShared)
  private
    /// <summary>Schützt FCode.</summary>
    FLock: TCriticalSection;
    /// <summary>Aktionen und Bild; die Liste der Aktionen wird nur als Ganzes ersetzt.</summary>
    FCode: TAtlasNotificationCode;
  public
    /// <summary>Ohne Aktionen und Bild.</summary>
    constructor Create;
    /// <summary>Gibt Aktionen, Bild und Sperre frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Actions: TArray<TAtlasNotificationAction>;
    /// <inheritdoc/>
    function Picture: TAtlasNotificationPicture;
    /// <inheritdoc/>
    procedure Exchange(const ACode: TAtlasNotificationCode; var AReleased: TArray<TAtlasNotificationCode>);
    /// <inheritdoc/>
    function DropOwned(const AOwned: TAtlasOwnedCode): Integer;
  end;

  /// <summary>Unveränderlicher Eintrag mit den Werten FData.</summary>
  TEntry = class(TInterfacedObject, IAtlasNotification, IAtlasNotificationEntry, IAtlasNotificationPicture)
  private
    /// <summary>Werte des Eintrags.</summary>
    FData: TAtlasNotificationData;
  public
    /// <summary>Eintrag mit den Werten AData.</summary>
    constructor Create(const AData: TAtlasNotificationData);
    /// <inheritdoc/>
    function Id: Integer;
    /// <inheritdoc/>
    function Source: string;
    /// <inheritdoc/>
    function Severity: TAtlasNotificationSeverity;
    /// <inheritdoc/>
    function Title: string;
    /// <inheritdoc/>
    function Text: string;
    /// <inheritdoc/>
    function Time: TDateTime;
    /// <inheritdoc/>
    function Count: Integer;
    /// <inheritdoc/>
    function Read: Boolean;
    /// <inheritdoc/>
    function Actions: TArray<TAtlasNotificationAction>;
    /// <inheritdoc/>
    function Picture: TAtlasNotificationPicture;
    /// <inheritdoc/>
    function Caption: string;
    /// <inheritdoc/>
    function Key: string;
    /// <inheritdoc/>
    function Data: TAtlasNotificationData;
  end;

function WorseSeverity(ALeft, ARight: TAtlasNotificationSeverity): TAtlasNotificationSeverity;
begin
  if Ord(ARight) > Ord(ALeft) then
  begin
    Result := ARight;
  end
  else
  begin
    Result := ALeft;
  end;
end;

{ TSharedCode }

constructor TSharedCode.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor TSharedCode.Destroy;
begin
  FCode := Default(TAtlasNotificationCode);
  FLock.Free;
  inherited Destroy;
end;

function TSharedCode.Actions: TArray<TAtlasNotificationAction>;
begin
  FLock.Enter;
  try
    Result := FCode.Actions;
  finally
    FLock.Leave;
  end;
end;

function TSharedCode.Picture: TAtlasNotificationPicture;
begin
  FLock.Enter;
  try
    Result := FCode.Picture;
  finally
    FLock.Leave;
  end;
end;

procedure TSharedCode.Exchange(const ACode: TAtlasNotificationCode; var AReleased: TArray<TAtlasNotificationCode>);
begin
  FLock.Enter;
  try
    AReleased := AReleased + [FCode];
    FCode := ACode;
    FCode.Actions := Copy(ACode.Actions);
  finally
    FLock.Leave;
  end;
end;

function TSharedCode.DropOwned(const AOwned: TAtlasOwnedCode): Integer;
var
  mOld: TAtlasNotificationCode;
  mKept: TArray<TAtlasNotificationAction>;
  mAction: TAtlasNotificationAction;
begin
  mKept := nil;
  FLock.Enter;
  try
    mOld := FCode;
    for mAction in mOld.Actions do
    begin
      if not Assigned(mAction.Run) or not AOwned(PPointer(@mAction.Run)^) then
      begin
        mKept := mKept + [mAction];
      end;
    end;
    Result := Length(mOld.Actions) - Length(mKept);
    if Result > 0 then
    begin
      FCode.Actions := mKept;
    end;
    if Assigned(mOld.Picture) and AOwned(PPointer(@mOld.Picture)^) then
    begin
      FCode.Picture := nil;
      Inc(Result);
    end;
  finally
    FLock.Leave;
  end;
  // mOld und mAction werden erst beim Verlassen frei, außerhalb der Sperre: Was Aktionen und Bild einfangen, darf beim
  // Freigeben wieder melden.
end;

{ TEntry }

constructor TEntry.Create(const AData: TAtlasNotificationData);
begin
  inherited Create;
  FData := AData;
end;

function TEntry.Id: Integer;
begin
  Result := FData.Id;
end;

function TEntry.Source: string;
begin
  Result := FData.Source;
end;

function TEntry.Severity: TAtlasNotificationSeverity;
begin
  Result := FData.Severity;
end;

function TEntry.Title: string;
begin
  Result := FData.Title;
end;

function TEntry.Text: string;
begin
  Result := FData.Text;
end;

function TEntry.Time: TDateTime;
begin
  Result := FData.Time;
end;

function TEntry.Count: Integer;
begin
  Result := FData.Count;
end;

function TEntry.Read: Boolean;
begin
  Result := FData.Read;
end;

function TEntry.Actions: TArray<TAtlasNotificationAction>;
begin
  Result := FData.Shared.Actions;
end;

function TEntry.Picture: TAtlasNotificationPicture;
begin
  Result := FData.Shared.Picture();
end;

function TEntry.Caption: string;
begin
  Result := FData.Title;
  if FData.Count > 1 then
  begin
    Result := IntToStr(FData.Count) + ' × ' + Result;
  end;
end;

function TEntry.Key: string;
begin
  Result := FData.Key;
end;

function TEntry.Data: TAtlasNotificationData;
begin
  Result := FData;
end;

{ TAtlasNotificationData }

class function TAtlasNotificationData.Notice(const ASource: string; ASeverity: TAtlasNotificationSeverity;
  const ATitle, AText: string; ATime: TDateTime): TAtlasNotificationData;
begin
  Result := Default(TAtlasNotificationData);
  Result.Source := ASource;
  Result.Severity := ASeverity;
  Result.Title := ATitle;
  Result.Text := AText;
  Result.Time := ATime;
end;

function TAtlasNotificationData.Kept: Boolean;
begin
  Result := Key <> '';
end;

function TAtlasNotificationData.IsFrom(const ASource: string): Boolean;
begin
  Result := (ASource = '') or SameText(Source, ASource);
end;

{ TAtlasNotificationMatches }

class function TAtlasNotificationMatches.All: TAtlasNotificationMatch;
begin
  Result :=
    function(const AEntry: TAtlasNotificationData): Boolean
    begin
      Result := True;
    end;
end;

class function TAtlasNotificationMatches.ById(AId: Integer): TAtlasNotificationMatch;
begin
  Result :=
    function(const AEntry: TAtlasNotificationData): Boolean
    begin
      Result := AEntry.Id = AId;
    end;
end;

class function TAtlasNotificationMatches.OfSource(const ASource: string): TAtlasNotificationMatch;
var
  mSource: string;
begin
  mSource := ASource;
  Result :=
    function(const AEntry: TAtlasNotificationData): Boolean
    begin
      Result := AEntry.IsFrom(mSource);
    end;
end;

class function TAtlasNotificationMatches.WithKeys(const ASource: string;
  const AKeys: TArray<string>): TAtlasNotificationMatch;
var
  mSource: string;
  mKeys: TArray<string>;
begin
  mSource := ASource;
  mKeys := AKeys;
  Result :=
    function(const AEntry: TAtlasNotificationData): Boolean
    var
      mKey: string;
    begin
      Result := False;
      if not AEntry.Kept or not SameText(AEntry.Source, mSource) then
      begin
        Exit;
      end;
      for mKey in mKeys do
      begin
        if mKey = AEntry.Key then
        begin
          Exit(True);
        end;
      end;
    end;
end;

{ TAtlasNotificationEntries }

constructor TAtlasNotificationEntries.Create(AMaxEntries: Integer);
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FItems := TList<IAtlasNotificationEntry>.Create;
  FModes := TDictionary<string, TAtlasNotificationMode>.Create;
  FHistories := TList<string>.Create;
  FMaxEntries := AMaxEntries;
  FEnabled := True;
end;

destructor TAtlasNotificationEntries.Destroy;
begin
  FHistories.Free;
  FModes.Free;
  FItems.Free;
  FLock.Free;
  inherited Destroy;
end;

function TAtlasNotificationEntries.HistoryIndex(const ASource: string): Integer;
begin
  Result := FHistories.IndexOf(LowerCase(ASource));
end;

function TAtlasNotificationEntries.CurrentMode(const ASource: string): TAtlasNotificationMode;
begin
  if not FEnabled or not FModes.TryGetValue(LowerCase(ASource), Result) then
  begin
    Result := TAtlasNotificationMode.Show;
  end;
end;

function TAtlasNotificationEntries.NewData(const ASource: string): TAtlasNotificationData;
begin
  Result := Default(TAtlasNotificationData);
  Inc(FNextId);
  Result.Id := FNextId;
  Result.Source := ASource;
  Result.Count := 1;
  Result.Shared := TSharedCode.Create;
end;

function TAtlasNotificationEntries.IndexToMerge(const ANotice: TAtlasNotificationData): Integer;
var
  mIndex: Integer;
  mLimit: TDateTime;
  mEntry: TAtlasNotificationData;
begin
  mLimit := ANotice.Time - cMergeSeconds / SecsPerDay;
  for mIndex := 0 to FItems.Count - 1 do
  begin
    mEntry := FItems[mIndex].Data;
    if not mEntry.Kept and SameText(mEntry.Source, ANotice.Source) and (mEntry.Title = ANotice.Title) and
      (mEntry.Time >= mLimit) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasNotificationEntries.IndexOfKey(const ASource, AKey: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to FItems.Count - 1 do
  begin
    if (FItems[mIndex].Key = AKey) and SameText(FItems[mIndex].Source, ASource) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasNotificationEntries.IndexByTime(const AEntry: TAtlasNotificationData): Integer;
var
  mIndex: Integer;
  mTime: TDateTime;
begin
  for mIndex := 0 to FItems.Count - 1 do
  begin
    mTime := FItems[mIndex].Time;
    // Sitzungseinträge haben keinen Schlüssel und stehen damit bei gleicher Zeit oben.
    if (AEntry.Time > mTime) or ((AEntry.Time = mTime) and (CompareStr(AEntry.Key, FItems[mIndex].Key) < 0)) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := FItems.Count;
end;

procedure TAtlasNotificationEntries.Take(AIndex: Integer; var AReleased: TArray<TAtlasNotificationCode>);
begin
  FItems[AIndex].Data.Shared.Exchange(Default(TAtlasNotificationCode), AReleased);
  FItems.Delete(AIndex);
end;

procedure TAtlasNotificationEntries.TakeSurplus(var AReleased: TArray<TAtlasNotificationCode>);
var
  mIndex, mCount: Integer;
begin
  mCount := 0;
  for mIndex := 0 to FItems.Count - 1 do
  begin
    if FItems[mIndex].Key = '' then
    begin
      Inc(mCount);
    end;
  end;
  for mIndex := FItems.Count - 1 downto 0 do
  begin
    if mCount <= FMaxEntries then
    begin
      Break;
    end;
    if FItems[mIndex].Key = '' then
    begin
      Take(mIndex, AReleased);
      Dec(mCount);
    end;
  end;
end;

function TAtlasNotificationEntries.Cut(const AMatch: TAtlasNotificationMatch;
  var AReleased: TArray<TAtlasNotificationCode>): TArray<TAtlasNotificationData>;
var
  mIndex: Integer;
  mEntry: TAtlasNotificationData;
begin
  Result := nil;
  mIndex := 0;
  while mIndex < FItems.Count do
  begin
    mEntry := FItems[mIndex].Data;
    if AMatch(mEntry) then
    begin
      Take(mIndex, AReleased);
      Result := Result + [mEntry];
    end
    else
    begin
      Inc(mIndex);
    end;
  end;
end;

function TAtlasNotificationEntries.Add(const ANotice: TAtlasNotificationData;
  const AActions: TArray<TAtlasNotificationAction>; out AMode: TAtlasNotificationMode): Boolean;
var
  mIndex: Integer;
  mEntry: TAtlasNotificationData;
  mCode: TAtlasNotificationCode;
  mReleased: TArray<TAtlasNotificationCode>;
begin
  mCode := Default(TAtlasNotificationCode);
  mCode.Actions := AActions;
  mReleased := nil;
  FLock.Enter;
  try
    AMode := CurrentMode(ANotice.Source);
    Result := FEnabled and (AMode <> TAtlasNotificationMode.Off);
    if not Result then
    begin
      Exit;
    end;
    mIndex := IndexToMerge(ANotice);
    if mIndex >= 0 then
    begin
      mEntry := FItems[mIndex].Data;
      FItems.Delete(mIndex);
      Inc(mEntry.Count);
      mEntry.Severity := WorseSeverity(mEntry.Severity, ANotice.Severity);
    end
    else
    begin
      mEntry := NewData(ANotice.Source);
      mEntry.Severity := ANotice.Severity;
      mEntry.Title := ANotice.Title;
    end;
    mEntry.Text := ANotice.Text;
    mEntry.Time := ANotice.Time;
    mEntry.Read := False;
    mEntry.Shared.Exchange(mCode, mReleased);
    FItems.Insert(0, TEntry.Create(mEntry));
    TakeSurplus(mReleased);
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasNotificationEntries.PutOne(const ASource: string; const AEntry: TAtlasKeptNotification;
  var AReleased: TArray<TAtlasNotificationCode>);
var
  mIndex: Integer;
  mEntry: TAtlasNotificationData;
  mCode: TAtlasNotificationCode;
begin
  mIndex := IndexOfKey(ASource, AEntry.Key);
  if mIndex >= 0 then
  begin
    mEntry := FItems[mIndex].Data;
    FItems.Delete(mIndex);
  end
  else
  begin
    mEntry := NewData(ASource);
    mEntry.Key := AEntry.Key;
  end;
  mEntry.Severity := AEntry.Severity;
  mEntry.Title := AEntry.Title;
  mEntry.Text := AEntry.Text;
  mEntry.Time := AEntry.Time;
  mEntry.Read := AEntry.Read;
  mCode.Actions := AEntry.Actions;
  mCode.Picture := AEntry.Picture;
  mEntry.Shared.Exchange(mCode, AReleased);
  FItems.Insert(IndexByTime(mEntry), TEntry.Create(mEntry));
end;

function TAtlasNotificationEntries.Put(const ASource: string; const AEntries: TArray<TAtlasKeptNotification>;
  out AMode: TAtlasNotificationMode): Boolean;
var
  mEntry: TAtlasKeptNotification;
  mReleased: TArray<TAtlasNotificationCode>;
begin
  Result := False;
  mReleased := nil;
  FLock.Enter;
  try
    AMode := CurrentMode(ASource);
    if not FEnabled or (AMode = TAtlasNotificationMode.Off) or (HistoryIndex(ASource) < 0) then
    begin
      Exit;
    end;
    for mEntry in AEntries do
    begin
      if mEntry.Key <> '' then
      begin
        PutOne(ASource, mEntry, mReleased);
        Result := True;
      end;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasNotificationEntries.OpenHistory(const ASource: string);
begin
  FLock.Enter;
  try
    if HistoryIndex(ASource) < 0 then
    begin
      FHistories.Add(LowerCase(ASource));
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasNotificationEntries.CloseHistory(const ASource: string): Boolean;
var
  mIndex: Integer;
  mSource: string;
  mReleased: TArray<TAtlasNotificationCode>;
begin
  mSource := ASource;
  mReleased := nil;
  FLock.Enter;
  try
    mIndex := HistoryIndex(ASource);
    Result := mIndex >= 0;
    if Result then
    begin
      FHistories.Delete(mIndex);
      Cut(
        function(const AEntry: TAtlasNotificationData): Boolean
        begin
          Result := AEntry.Kept and AEntry.IsFrom(mSource);
        end, mReleased);
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasNotificationEntries.ToArray: TArray<IAtlasNotification>;
var
  mIndex: Integer;
begin
  Result := nil;
  FLock.Enter;
  try
    SetLength(Result, FItems.Count);
    for mIndex := 0 to FItems.Count - 1 do
    begin
      Result[mIndex] := FItems[mIndex];
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasNotificationEntries.MarkRead(const AMatch: TAtlasNotificationMatch): TArray<TAtlasNotificationData>;
var
  mIndex: Integer;
  mEntry: TAtlasNotificationData;
begin
  Result := nil;
  FLock.Enter;
  try
    for mIndex := 0 to FItems.Count - 1 do
    begin
      mEntry := FItems[mIndex].Data;
      if not mEntry.Read and AMatch(mEntry) then
      begin
        mEntry.Read := True;
        FItems[mIndex] := TEntry.Create(mEntry);
        Result := Result + [mEntry];
      end;
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasNotificationEntries.Remove(const AMatch: TAtlasNotificationMatch): TArray<TAtlasNotificationData>;
var
  mReleased: TArray<TAtlasNotificationCode>;
begin
  mReleased := nil;
  FLock.Enter;
  try
    Result := Cut(AMatch, mReleased);
  finally
    FLock.Leave;
  end;
end;

function TAtlasNotificationEntries.DropOwned(const AOwned: TAtlasOwnedCode): Integer;
var
  mEntry: IAtlasNotification;
begin
  Result := 0;
  for mEntry in ToArray do
  begin
    Inc(Result, (mEntry as IAtlasNotificationEntry).Data.Shared.DropOwned(AOwned));
  end;
end;

function TAtlasNotificationEntries.ModeOf(const ASource: string): TAtlasNotificationMode;
begin
  FLock.Enter;
  try
    Result := CurrentMode(ASource);
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasNotificationEntries.SetMode(const ASource: string; AMode: TAtlasNotificationMode);
begin
  FLock.Enter;
  try
    if AMode = TAtlasNotificationMode.Show then
    begin
      FModes.Remove(LowerCase(ASource));
    end
    else
    begin
      FModes.AddOrSetValue(LowerCase(ASource), AMode);
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasNotificationEntries.ApplyModes(const ASpec: string);
var
  mMode: TAtlasNotificationSourceMode;
begin
  FLock.Enter;
  try
    FModes.Clear;
    for mMode in TAtlasNotificationSources.Parse(ASpec) do
    begin
      if mMode.Mode <> TAtlasNotificationMode.Show then
      begin
        FModes.AddOrSetValue(LowerCase(mMode.Source), mMode.Mode);
      end;
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasNotificationEntries.Enabled: Boolean;
begin
  FLock.Enter;
  try
    Result := FEnabled;
  finally
    FLock.Leave;
  end;
end;

function TAtlasNotificationEntries.SetEnabled(AValue: Boolean): Boolean;
var
  mReleased: TArray<TAtlasNotificationCode>;
begin
  mReleased := nil;
  FLock.Enter;
  try
    Result := FEnabled <> AValue;
    FEnabled := AValue;
    // Ausgeschaltet: keine Liste, kein Zähler.
    if Result and not AValue then
    begin
      Cut(TAtlasNotificationMatches.All(), mReleased);
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasNotificationEntries.MaxEntries: Integer;
begin
  FLock.Enter;
  try
    Result := FMaxEntries;
  finally
    FLock.Leave;
  end;
end;

function TAtlasNotificationEntries.SetMaxEntries(AValue: Integer): Boolean;
var
  mBefore: Integer;
  mReleased: TArray<TAtlasNotificationCode>;
begin
  mReleased := nil;
  FLock.Enter;
  try
    mBefore := FItems.Count;
    FMaxEntries := AValue;
    TakeSurplus(mReleased);
    Result := FItems.Count <> mBefore;
  finally
    FLock.Leave;
  end;
end;

end.
