/// <summary>Merkt sich published-Mitglieder und Standard-Property je Klasse, damit der zweite Hover nichts
/// parst.</summary>
/// <remarks>
/// TPublishedMembers liest für eine VCL-Klasse die Deklarationen aller Vorfahren und braucht so rund eine Sekunde. Der
/// Zwischenspeicher hält das Ergebnis je Index und Klasse samt den Prüfsummen der gelesenen Dateien; er gilt, solange
/// deren Texte gleich sind. Wer ihn braucht, erzeugt ihn selbst und gibt ihn mit frei (der Hover über Anfragen hinweg,
/// die MCP-Werkzeuge je Arbeitsbereich). Threadsicher.</remarks>
unit Atlas.Common.Index.PublishedMembersCache;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.PublishedMembers;

type
  /// <summary>Zwischenspeicher vor TPublishedMembers für einen Besitzer.</summary>
  TPublishedMembersCache = class
  private const
    /// <summary>Höchstens so viele Einträge; danach beginnt der Speicher von vorn.</summary>
    cMaxCached = 256;
  private type
    /// <summary>Gemerktes Ergebnis samt der Dateien, aus denen es entstand, und der Prüfsummen ihrer Texte. Der
    /// Index-Stand taugt nicht als Merkmal: Er zählt bei jeder Anfrage hoch, sobald der Server Units nachlädt.
    /// </summary>
    TEntry = record
      Files: TArray<string>;
      Hashes: TArray<Cardinal>;
      Members: TArray<TPublishedMember>;
      Text: string;
    end;
    /// <summary>Hält fest, welche Dateien ein Lauf gelesen hat (Name und Prüfsumme).</summary>
    TReadLog = class
    public
      Files: TArray<string>;
      Hashes: TArray<Cardinal>;
    end;
  private
    FLock: TObject;
    FEntries: TDictionary<string, TEntry>;
    /// <summary>Leser, der jede gelesene Datei in ALog festhält.</summary>
    class function Recording(const AReadText: TMemberReadText; ALog: TReadLog): TMemberReadText; static;
    /// <summary>Gemerkter Eintrag unter AKey, wenn alle seine Dateien noch denselben Text haben.</summary>
    function TryFind(const AKey: string; const AReadText: TMemberReadText; out AEntry: TEntry): Boolean;
    /// <summary>Merkt AMembers und AText unter AKey mit den Dateien aus ALog.</summary>
    procedure Store(const AKey: string; ALog: TReadLog; const AMembers: TArray<TPublishedMember>; const AText: string);
  public
    /// <summary>Leerer Zwischenspeicher.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Wie TPublishedMembers.Collect; ohne AIndex wird nichts gemerkt.</summary>
    function Collect(const AIndex: ISymbolIndex; const AClassName: string;
      const AReadText: TMemberReadText): TArray<TPublishedMember>;
    /// <summary>Wie TPublishedMembers.DefaultProperty; ohne AIndex wird nichts gemerkt.</summary>
    function DefaultProperty(const AIndex: ISymbolIndex; const AClassName: string;
      const AReadText: TMemberReadText; const ASourceOf: TPascalSourceFunc): string;
    /// <summary>Text unter AKey, solange die Dateien, die AProduce gelesen hat, denselben Text haben; sonst AProduce
    /// mit einem mitschreibenden Leser und merken (Message-Handler einer VCL-Klasse parsen sonst bei jedem Hover die
    /// ganze Unit).</summary>
    function Text(const AIndex: ISymbolIndex; const AKey: string; const AReadText: TMemberReadText;
      const AProduce: TFunc<TMemberReadText, string>): string;
  end;

implementation

uses
  Atlas.Text.Locked;

/// <summary>FNV-1a über die Zeichen von AText.</summary>
function TextHash(const AText: string): Cardinal;
var
  mIndex: Integer;
begin
  Result := 2166136261;
  for mIndex := 1 to Length(AText) do
  begin
    // Über UInt64 und maskiert: kein Überlauf bei eingeschalteter Überlaufprüfung.
    Result := Cardinal((UInt64(Result xor Ord(AText[mIndex])) * 16777619) and $FFFFFFFF);
  end;
end;

/// <summary>Schlüssel eines Eintrags der Art AKind zu AName im Index AIndex.</summary>
function CacheKey(const AIndex: ISymbolIndex; const AKind, AName: string): string;
begin
  Result := IntToHex(NativeUInt(Pointer(AIndex)), 16) + '|' + AKind + '|' + LowerCase(AName);
end;

{ TPublishedMembersCache }

constructor TPublishedMembersCache.Create;
begin
  inherited Create;
  FLock := TAtlasSharedLock.New;
  FEntries := TDictionary<string, TEntry>.Create;
end;

destructor TPublishedMembersCache.Destroy;
begin
  FEntries.Free;
  FLock.Free;
  inherited Destroy;
end;

class function TPublishedMembersCache.Recording(const AReadText: TMemberReadText; ALog: TReadLog): TMemberReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := Assigned(AReadText) and AReadText(AFileName, AText);
      if Result then
      begin
        ALog.Files := ALog.Files + [AFileName];
        ALog.Hashes := ALog.Hashes + [TextHash(AText)];
      end;
    end;
end;

function TPublishedMembersCache.TryFind(const AKey: string; const AReadText: TMemberReadText;
  out AEntry: TEntry): Boolean;
var
  mIndex: Integer;
  mText: string;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FEntries.TryGetValue(AKey, AEntry);
  finally
    System.TMonitor.Exit(FLock);
  end;
  mIndex := 0;
  while Result and (mIndex < Length(AEntry.Files)) do
  begin
    Result := Assigned(AReadText) and AReadText(AEntry.Files[mIndex], mText) and
      (TextHash(mText) = AEntry.Hashes[mIndex]);
    Inc(mIndex);
  end;
end;

procedure TPublishedMembersCache.Store(const AKey: string; ALog: TReadLog; const AMembers: TArray<TPublishedMember>;
  const AText: string);
var
  mEntry: TEntry;
begin
  mEntry := Default(TEntry);
  mEntry.Files := ALog.Files;
  mEntry.Hashes := ALog.Hashes;
  mEntry.Members := AMembers;
  mEntry.Text := AText;
  System.TMonitor.Enter(FLock);
  try
    if FEntries.Count >= cMaxCached then
    begin
      FEntries.Clear;
    end;
    FEntries.AddOrSetValue(AKey, mEntry);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TPublishedMembersCache.Collect(const AIndex: ISymbolIndex; const AClassName: string;
  const AReadText: TMemberReadText): TArray<TPublishedMember>;
var
  mKey: string;
  mEntry: TEntry;
  mLog: TReadLog;
  mComplete: Boolean;
begin
  if AIndex = nil then
  begin
    Exit(TPublishedMembers.Collect(AIndex, AClassName, AReadText, mComplete));
  end;
  mKey := CacheKey(AIndex, 'members', AClassName);
  if TryFind(mKey, AReadText, mEntry) then
  begin
    Exit(mEntry.Members);
  end;
  mLog := TReadLog.Create;
  try
    Result := TPublishedMembers.Collect(AIndex, AClassName, Recording(AReadText, mLog), mComplete);
    // Ein fehlender Vorfahr hinterlässt keine Datei, an der sich später erkennen ließe, dass es ihn jetzt gibt.
    if mComplete then
    begin
      Store(mKey, mLog, Result, '');
    end;
  finally
    mLog.Free;
  end;
end;

function TPublishedMembersCache.DefaultProperty(const AIndex: ISymbolIndex; const AClassName: string;
  const AReadText: TMemberReadText; const ASourceOf: TPascalSourceFunc): string;
var
  mKey: string;
  mEntry: TEntry;
  mLog: TReadLog;
  mComplete: Boolean;
begin
  if AIndex = nil then
  begin
    Exit(TPublishedMembers.DefaultProperty(AIndex, AClassName, AReadText, ASourceOf, mComplete));
  end;
  mKey := CacheKey(AIndex, 'default', AClassName);
  if TryFind(mKey, AReadText, mEntry) then
  begin
    Exit(mEntry.Text);
  end;
  mLog := TReadLog.Create;
  try
    Result := TPublishedMembers.DefaultProperty(AIndex, AClassName, Recording(AReadText, mLog), ASourceOf, mComplete);
    if mComplete then
    begin
      Store(mKey, mLog, nil, Result);
    end;
  finally
    mLog.Free;
  end;
end;

function TPublishedMembersCache.Text(const AIndex: ISymbolIndex; const AKey: string;
  const AReadText: TMemberReadText; const AProduce: TFunc<TMemberReadText, string>): string;
var
  mKey: string;
  mEntry: TEntry;
  mLog: TReadLog;
begin
  if AIndex = nil then
  begin
    Exit(AProduce(AReadText));
  end;
  mKey := CacheKey(AIndex, 'text', AKey);
  if TryFind(mKey, AReadText, mEntry) then
  begin
    Exit(mEntry.Text);
  end;
  mLog := TReadLog.Create;
  try
    Result := AProduce(Recording(AReadText, mLog));
    Store(mKey, mLog, nil, Result);
  finally
    mLog.Free;
  end;
end;

end.
