/// <summary>Ausgabestellen im Ereignisprotokoll ohne IDE und VCL: Texte vormerken, anfragen, Antworten merken.
/// </summary>
/// <remarks>
/// Ausgabestellen im Ereignisprotokoll (#4002), ohne IDE und VCL: Zu Ausgaben des Programms ohne eigenes Sprungziel
/// (TAtlasEventJump) nennt der Server die Aufrufe, die den Text schreiben. Gemerkt wird je Text (erste nicht leere
/// Zeile, getrimmt, in Logdateien ohne Datum und Uhrzeit am Anfang), auch „keine Stelle“; vorgemerkte Texte gehen
/// gebündelt an atlas.server.findOutputSource, höchstens eine Anfrage gleichzeitig. Passen mehrere Muster, zählt nur
/// das beste: Der Server liefert gleiche Texte zuerst, dann die mit dem meisten festen Text. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.EventSites;

interface

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Contract.EventSites;

type
  /// <summary>Zwischenspeicher der Ausgabestellen je Text, mit Anfrage an den Server und deren Antwort.</summary>
  TAtlasEventSites = class(TInterfacedObject, IAtlasEventSites)
  public const
    /// <summary>Texte je Anfrage (Grenze des Servers).</summary>
    cMaxLines = 50;
    /// <summary>Stellen je Text höchstens.</summary>
    cLimit = 5;
    /// <summary>So viele Texte bleiben gemerkt; darüber beginnt der Zwischenspeicher neu.</summary>
    cMaxTexts = 5000;
  private
    /// <summary>Eigene Ausgabe-Routinen aus den Einstellungen.</summary>
    FRoutines: TArray<string>;
    /// <summary>Text → gefundene Stellen; leer, wenn der Server keine kennt.</summary>
    FKnown: TDictionary<string, TArray<TAtlasEventSite>>;
    /// <summary>Vorgemerkte Texte, zuletzt gesehene am Ende.</summary>
    FWanted: TList<string>;
    /// <summary>Texte der laufenden Anfrage; leer ohne.</summary>
    FPending: TArray<string>;
    /// <summary>Kennung der letzten Anfrage.</summary>
    FId: Integer;
    /// <summary>Übernimmt die Stellen der Antwortzeile AItem zu einem Text der laufenden Anfrage; True, wenn es welche
    /// gibt.</summary>
    function AcceptLine(AItem: TJSONObject): Boolean;
  public
    /// <summary>Leerer Zwischenspeicher ohne eigene Routinen.</summary>
    constructor Create;
    /// <summary>Gibt die gemerkten Stellen und Vormerkungen frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure SetRoutines(const ARoutines: string);
    /// <inheritdoc/>
    function TryGet(const AEntry: TAtlasEventEntry; out ASites: TArray<TAtlasEventSite>): Boolean;
    /// <inheritdoc/>
    function Want(const AEntry: TAtlasEventEntry; AForce: Boolean): Boolean;
    /// <inheritdoc/>
    function NextRequest(out ARequest: TAtlasEventSiteRequest): Boolean;
    /// <inheritdoc/>
    function Accept(AId: Integer; const AJson: string): Boolean;
    /// <inheritdoc/>
    procedure Clear;
    /// <summary>Text, nach dem der Server gefragt wird: erste nicht leere Zeile ohne Leerraum am Rand, bei der Art
    /// Log ohne Zeitstempel am Anfang; '' bei Arten, die das Programm nicht selbst ausgibt.</summary>
    class function TextOf(const AEntry: TAtlasEventEntry): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  Atlas.Text.Json,
  Atlas.IDE.Debugger.Debug.EventLog;

const
  /// <summary>Uhrzeit mit oder ohne Sekunden, Bruchteile und Zeitzone.</summary>
  cTime = '\d{1,2}:\d{2}(?::\d{2}(?:[.,:]\d{1,9})?)?(?:Z|[+-]\d{2}:?\d{2})?';
  /// <summary>Uhrzeit mit Sekunden.</summary>
  cFullTime = '\d{1,2}:\d{2}:\d{2}(?:[.,]\d{1,9})?';
  /// <summary>Datum mit vierstelligem Jahr.</summary>
  cDate = '(?:\d{4}[-./]\d{1,2}[-./]\d{1,2}|\d{1,2}[-./]\d{1,2}[-./]\d{4})';
  /// <summary>Datum mit zweistelligem Jahr.</summary>
  cShortDate = '\d{1,2}[-./]\d{1,2}[-./]\d{2}';
  /// <summary>Zeitstempel am Zeilenanfang: Datum mit oder ohne Uhrzeit, kurzes Datum nur mit Uhrzeit, Uhrzeit allein
  /// nur mit Sekunden; auch in eckigen Klammern, danach Leerraum, „:“, „|“, „;“ oder „-“.</summary>
  cTimestamp = '^\[?(?:' + cDate + '(?:[T ,]+' + cTime + ')?|' + cShortDate + '[T ,]+' + cTime + '|' + cFullTime +
    ')\]?(?:\s*[:|;-])?\s+';

/// <summary>ALine ohne Datum und Uhrzeit am Anfang. Gleiche Meldungen sind so derselbe Text; Ebene und Thread bleiben,
/// denn das Muster darf für den Server irgendwo in der Zeile stehen.</summary>
function WithoutTimestamp(const ALine: string): string;
begin
  Result := TRegEx.Replace(ALine, cTimestamp, '');
  if Result = '' then
  begin
    Result := ALine;
  end;
end;

/// <summary>Die Stellen in AMatches, die das Muster des ersten (besten) Treffers haben.</summary>
function SitesOf(const AMatches: TArray<TJSONObject>): TArray<TAtlasEventSite>;
var
  mMatch: TJSONObject;
  mSite: TAtlasEventSite;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AMatches));
  mCount := 0;
  for mMatch in AMatches do
  begin
    mSite := Default(TAtlasEventSite);
    mSite.FileName := TJsonRead.Text(mMatch, 'file').Replace('/', PathDelim);
    mSite.Line := TJsonRead.Int(mMatch, 'line');
    mSite.Character := TJsonRead.Int(mMatch, 'character');
    mSite.Pattern := TJsonRead.Text(mMatch, 'pattern');
    if (mCount = 0) or (mSite.Pattern = Result[0].Pattern) then
    begin
      Result[mCount] := mSite;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

{ TAtlasEventSites }

constructor TAtlasEventSites.Create;
begin
  inherited Create;
  FKnown := TDictionary<string, TArray<TAtlasEventSite>>.Create;
  FWanted := TList<string>.Create;
end;

destructor TAtlasEventSites.Destroy;
begin
  FreeAndNil(FWanted);
  FreeAndNil(FKnown);
  inherited Destroy;
end;

class function TAtlasEventSites.TextOf(const AEntry: TAtlasEventEntry): string;
var
  mLine: string;
begin
  Result := '';
  if not (AEntry.Kind in cAtlasEventSiteKinds) then
  begin
    Exit;
  end;
  for mLine in AEntry.Text.Split([#13, #10]) do
  begin
    if Trim(mLine) <> '' then
    begin
      Result := Trim(mLine);
      Break;
    end;
  end;
  if AEntry.Kind = TAtlasEventKind.Log then
  begin
    Result := WithoutTimestamp(Result);
  end;
end;

procedure TAtlasEventSites.SetRoutines(const ARoutines: string);
var
  mPart: string;
  mRoutines: TArray<string>;
begin
  mRoutines := nil;
  for mPart in ARoutines.Split([';']) do
  begin
    if Trim(mPart) <> '' then
    begin
      mRoutines := mRoutines + [Trim(mPart)];
    end;
  end;
  if string.Join(';', mRoutines) <> string.Join(';', FRoutines) then
  begin
    FRoutines := mRoutines;
    Clear;
  end;
end;

function TAtlasEventSites.TryGet(const AEntry: TAtlasEventEntry; out ASites: TArray<TAtlasEventSite>): Boolean;
begin
  Result := FKnown.TryGetValue(TextOf(AEntry), ASites);
end;

function TAtlasEventSites.Want(const AEntry: TAtlasEventEntry; AForce: Boolean): Boolean;
var
  mText: string;
begin
  mText := TextOf(AEntry);
  Result := (mText <> '') and not FKnown.ContainsKey(mText) and not MatchStr(mText, FPending) and
    (AForce or (TAtlasEventJump.Find(AEntry.Text).Kind = TAtlasEventJumpKind.None));
  if Result then
  begin
    FWanted.Remove(mText);
    FWanted.Add(mText);
  end;
end;

function TAtlasEventSites.NextRequest(out ARequest: TAtlasEventSiteRequest): Boolean;
var
  mItem: TJSONObject;
  mArguments: TJSONArray;
begin
  ARequest := Default(TAtlasEventSiteRequest);
  Result := (FPending = nil) and (FWanted.Count > 0);
  if not Result then
  begin
    Exit;
  end;
  if FWanted.Count > cMaxLines then
  begin
    FWanted.DeleteRange(0, FWanted.Count - cMaxLines);
  end;
  FPending := FWanted.ToArray;
  FWanted.Clear;
  Inc(FId);
  ARequest.Id := FId;
  mItem := TJSONObject.Create;
  mItem.AddPair('text', string.Join(#10, FPending));
  mItem.AddPair('limit', TJSONNumber.Create(cLimit));
  mItem.AddPair('outputRoutines', TJsonBuild.Strings(FRoutines));
  mArguments := TJSONArray.Create;
  mArguments.AddElement(mItem);
  ARequest.ArgumentsJson := TJsonBuild.TextAndFree(mArguments);
end;

function TAtlasEventSites.AcceptLine(AItem: TJSONObject): Boolean;
var
  mText: string;
  mSites: TArray<TAtlasEventSite>;
begin
  mText := TJsonRead.Text(AItem, 'text');
  mSites := SitesOf(TJsonRead.Objects(AItem, 'matches'));
  Result := MatchStr(mText, FPending) and (mSites <> nil);
  if MatchStr(mText, FPending) then
  begin
    FKnown.AddOrSetValue(mText, mSites);
  end;
end;

function TAtlasEventSites.Accept(AId: Integer; const AJson: string): Boolean;
var
  mRoot, mItem: TJSONObject;
begin
  Result := False;
  if (AId <> FId) or (FPending = nil) then
  begin
    Exit;
  end;
  if FKnown.Count > cMaxTexts then
  begin
    FKnown.Clear;
  end;
  mRoot := TJsonRead.ParseObject(AJson);
  try
    // Ohne gelesene Units baut der Server seinen Index noch: „keine Stelle“ wäre voreilig.
    if (mRoot <> nil) and (TJsonRead.Int(mRoot, 'units') > 0) then
    begin
      for mItem in TJsonRead.Objects(mRoot, 'lines') do
      begin
        Result := AcceptLine(mItem) or Result;
      end;
    end;
  finally
    mRoot.Free;
  end;
  FPending := nil;
end;

procedure TAtlasEventSites.Clear;
begin
  FKnown.Clear;
  FWanted.Clear;
  FPending := nil;
end;

end.
