/// <summary>Beobachter der im Editor offenen Dateien: welche neu geöffnet und welche gespeichert sind.</summary>
/// <remarks>
/// #4005: Base meldet ein Speichern erst nach kurzer Ruhe und nur, wenn der Puffer dann unverändert ist
/// (IAtlasFollowsSaves). Wer gleich weitertippt, eine neue Unit speichert, sie danach schließt oder nur das Formular
/// ändert, käme dort nicht an. Der lokale Verlauf sieht deshalb selbst nach.
/// - Der Hauptthread nennt nur die Namen (TryBegin); die Stempel liest Look im Hintergrund.
/// - Eine Datei gilt als gespeichert, wenn ihr Stempel ein anderer ist als beim letzten Festhalten und zweimal
///   hintereinander gleich bleibt: Sonst läse der Verlauf eine halb geschriebene Datei.
/// - Geschlossene Dateien beobachtet Look, bis ihr Stempel ruht. Der letzte Blick wartet nicht mehr.
/// Auch von außen geänderte Dateien fallen so auf, solange sie offen sind.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Internals.Watch;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections;

type
  /// <summary>Was ein Blick gefunden hat.</summary>
  TAtlasLocalHistoryFound = record
    /// <summary>Zum ersten Mal gesehene Dateien, die es auf der Platte gibt.</summary>
    Opened: TArray<string>;
    /// <summary>Seit dem letzten Blick geschriebene Dateien.</summary>
    Saved: TArray<string>;
  end;

  /// <summary>Beobachter eines Ordners. TryBegin im Hauptthread, Look immer nur in einem Thread zugleich.</summary>
  IAtlasLocalHistoryWatch = interface
    ['{8E0B6A94-3C7D-4F51-A2D8-5F1C09E7B364}']
    /// <summary>AOpen sind die zurzeit offenen Dateien. True, wenn jetzt ein Look folgen soll; False, solange der
    /// vorige noch aussteht: Er nimmt dann schon diese Namen.</summary>
    function TryBegin(const AOpen: TArray<string>): Boolean;
    /// <summary>Vergleicht die Stempel. AFinal: letzter Blick, auch was noch nicht ruht, gilt als gespeichert.
    /// </summary>
    function Look(AFinal: Boolean): TAtlasLocalHistoryFound;
  end;

  /// <summary>Beobachter über einen Stempel je Datei.</summary>
  TAtlasLocalHistoryWatch = class(TInterfacedObject, IAtlasLocalHistoryWatch)
  private type
    /// <summary>Stempel einer beobachteten Datei; '' = es gibt sie nicht.</summary>
    TSeen = record
      /// <summary>Beim letzten Festhalten.</summary>
      Kept: string;
      /// <summary>Beim letzten Blick.</summary>
      Last: string;
    end;
  private
    FStamp: TFunc<string, string>;
    /// <summary>Schützt FOpen und FPending.</summary>
    FLock: TCriticalSection;
    FOpen: TArray<string>;
    FPending: Boolean;
    /// <summary>Beobachtete Dateien; nur in Look.</summary>
    FSeen: TDictionary<string, TSeen>;
    /// <summary>Sieht eine beobachtete Datei an; True, wenn sie gespeichert ist. ARests: Ihr Stempel ruht.</summary>
    function IsSaved(const AFileName: string; AFinal: Boolean; out ARests: Boolean): Boolean;
  public
    /// <summary>AStamp liefert den Stempel einer Datei samt ihrem Formular, '' ohne Datei; aus dem Hintergrund
    /// gerufen.</summary>
    constructor Create(const AStamp: TFunc<string, string>);
    destructor Destroy; override;
    { IAtlasLocalHistoryWatch }
    /// <inheritdoc/>
    function TryBegin(const AOpen: TArray<string>): Boolean;
    /// <inheritdoc/>
    function Look(AFinal: Boolean): TAtlasLocalHistoryFound;
    /// <summary>Stempel der Datei AFileName auf der Platte: Schreibzeit und Größe, zu einer Unit auch die ihres
    /// Formulars; '' ohne Datei.</summary>
    class function DiskStamp(const AFileName: string): string; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Arrays,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Capture,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Filter;

/// <summary>Schreibzeit und Größe der Datei AFileName; '' ohne Datei.</summary>
function StampOf(const AFileName: string): string;
var
  mStamp: TAtlasLocalHistoryStamp;
begin
  Result := '';
  mStamp := TAtlasLocalHistoryStamp.Look(AFileName);
  if mStamp.Exists then
  begin
    Result := IntToStr(Round(mStamp.WriteUtc * MSecsPerDay)) + '/' + IntToStr(mStamp.Size);
  end;
end;

{ TAtlasLocalHistoryWatch }

constructor TAtlasLocalHistoryWatch.Create(const AStamp: TFunc<string, string>);
begin
  inherited Create;
  FStamp := AStamp;
  FLock := TCriticalSection.Create;
  FSeen := TDictionary<string, TSeen>.Create;
end;

destructor TAtlasLocalHistoryWatch.Destroy;
begin
  FSeen.Free;
  FLock.Free;
  inherited Destroy;
end;

class function TAtlasLocalHistoryWatch.DiskStamp(const AFileName: string): string;
var
  mForm: string;
begin
  Result := StampOf(AFileName);
  if Result = '' then
  begin
    Exit;
  end;
  for mForm in TAtlasLocalHistoryFilter.FormsOf(AFileName) do
  begin
    Result := Result + '|' + StampOf(mForm);
  end;
end;

function TAtlasLocalHistoryWatch.TryBegin(const AOpen: TArray<string>): Boolean;
begin
  FLock.Enter;
  try
    FOpen := Copy(AOpen);
    Result := not FPending;
    FPending := True;
  finally
    FLock.Leave;
  end;
end;

function TAtlasLocalHistoryWatch.IsSaved(const AFileName: string; AFinal: Boolean; out ARests: Boolean): Boolean;
var
  mSeen: TSeen;
  mNow: string;
begin
  mSeen := FSeen[AFileName];
  mNow := FStamp(AFileName);
  ARests := AFinal or (mNow = mSeen.Last);
  Result := ARests and (mNow <> mSeen.Kept);
  if Result then
  begin
    mSeen.Kept := mNow;
    // Eine gelöschte Datei vermerkt erst die nächste Marke.
    Result := mNow <> '';
  end;
  mSeen.Last := mNow;
  FSeen[AFileName] := mSeen;
end;

function TAtlasLocalHistoryWatch.Look(AFinal: Boolean): TAtlasLocalHistoryFound;
var
  mOpen, mKnown: TArray<string>;
  mName: string;
  mSeen: TSeen;
  mRests: Boolean;
begin
  Result := Default(TAtlasLocalHistoryFound);
  FLock.Enter;
  try
    mOpen := FOpen;
    FPending := False;
  finally
    FLock.Leave;
  end;
  mKnown := FSeen.Keys.ToArray;
  TTextArrays.SortTexts(mKnown);
  for mName in mKnown do
  begin
    if IsSaved(mName, AFinal, mRests) then
    begin
      Result.Saved := Result.Saved + [mName];
    end;
    if mRests and not MatchText(mName, mOpen) then
    begin
      FSeen.Remove(mName);
    end;
  end;
  for mName in mOpen do
  begin
    if not FSeen.ContainsKey(mName) then
    begin
      mSeen.Kept := FStamp(mName);
      mSeen.Last := mSeen.Kept;
      FSeen.Add(mName, mSeen);
      if mSeen.Kept <> '' then
      begin
        Result.Opened := Result.Opened + [mName];
      end;
    end;
  end;
end;

end.
