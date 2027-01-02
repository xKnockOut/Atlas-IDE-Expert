/// <summary>Ausgabestellen im Ereignisprotokoll ohne IDE und VCL: Texte vormerken, anfragen, Antworten merken.
/// </summary>
/// <remarks>
/// Ausgabestellen im Ereignisprotokoll (#4002), ohne IDE und VCL: Zu Ausgaben des Programms ohne eigenes Sprungziel
/// (TAtlasEventJump) nennt der Server die Aufrufe, die den Text schreiben. Gemerkt wird je Text (erste nicht leere
/// Zeile, getrimmt, in Logdateien ohne Datum und Uhrzeit am Anfang), auch „keine Stelle“; vorgemerkte Texte gehen
/// gebündelt an atlas.server.findOutputSource, höchstens eine Anfrage gleichzeitig. Passen mehrere Muster, zählt nur
/// das beste: Der Server liefert gleiche Texte zuerst, dann die mit dem meisten festen Text. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Debugger.Debug.Internals.EventSites;

interface

uses
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Contract.EventSites;

type
  /// <summary>Zwischenspeicher der Ausgabestellen je Text, mit Anfrage an den Server und deren Antwort.</summary>
  TAtlasEventSites = class(TInterfacedObject, IAtlasEventSites)
  public const
    /// <summary>Texte je Anfrage (Grenze des Servers).</summary>
    cMaxLines = 50;
    /// <summary>Stellen je Text höchstens: eine mehr, als gezeigt wird, damit „mehr als 5“ zu erkennen ist.</summary>
    cLimit = cAtlasEventSiteMaxShown + 1;
    /// <summary>So viele Texte warten höchstens auf eine Anfrage; darüber fallen die ältesten weg, sie sind nicht mehr
    /// zu sehen.</summary>
    cMaxWanted = 200;
    /// <summary>So viele Texte bleiben gemerkt; darüber beginnt der Zwischenspeicher neu.</summary>
    cMaxTexts = 5000;
  private
    /// <summary>Eigene Ausgabe-Routinen aus den Einstellungen.</summary>
    FRoutines: TArray<string>;
    /// <summary>Text → gefundene Stellen; leer, wenn der Server keine kennt. Steht der Text auch in FWanted, sind sie
    /// vorläufig.</summary>
    FKnown: TDictionary<string, TArray<TAtlasEventSite>>;
    /// <summary>Vorgemerkte Texte, zuletzt gesehene am Ende.</summary>
    FWanted: TList<string>;
    /// <summary>Texte der laufenden Anfrage; leer ohne.</summary>
    FPending: TArray<string>;
    /// <summary>Ganze Texte mit eigenem Sprungziel, nach denen niemand fragt: Die Liste zeigt sie bei jedem Zeichnen
    /// wieder, durchsucht werden sie nur einmal.</summary>
    FOwnTargets: TDictionary<string, Boolean>;
    /// <summary>Zeitstempel am Zeilenanfang, einmal übersetzt.</summary>
    FTimestamp: TRegEx;
    /// <summary>Zuletzt bereinigter Eintrag; TryGet und Want fragen je Zelle nacheinander nach demselben.</summary>
    FLastEntry: TAtlasEventEntry;
    /// <summary>TextOf zu FLastEntry.</summary>
    FLastText: string;
    /// <summary>Kennung der letzten Anfrage.</summary>
    FId: Integer;
    /// <summary>ALine ohne Datum und Uhrzeit am Anfang. Gleiche Meldungen sind so derselbe Text; Ebene und Thread
    /// bleiben, denn das Muster darf für den Server irgendwo in der Zeile stehen.</summary>
    function WithoutTimestamp(const ALine: string): string;
    /// <summary>Nennt der ganze Text AText eines Eintrags selbst Datei und Zeile?</summary>
    function HasOwnTarget(const AText: string): Boolean;
    /// <summary>Übernimmt die Stellen der Antwortzeile AItem zu einem Text der laufenden Anfrage; „keine Stelle“ nur,
    /// wenn die Antwort endgültig ist (AComplete). True, wenn sich die Stellen geändert haben können.</summary>
    function AcceptLine(AItem: TJSONObject; AComplete: Boolean): Boolean;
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
    function Accept(AId: Integer; const AJson: string): TAtlasEventSiteAnswer;
    /// <inheritdoc/>
    procedure Clear;
    /// <summary>Text, nach dem der Server gefragt wird: erste nicht leere Zeile ohne Leerraum am Rand, bei der Art
    /// Log ohne Zeitstempel am Anfang; '' bei Arten, die das Programm nicht selbst ausgibt.</summary>
    function TextOf(const AEntry: TAtlasEventEntry): string;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.StrUtils,
  Atlas.Text.Json,
  Atlas.IDE.Debugger.Debug.Internals.EventLog;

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
  FOwnTargets := TDictionary<string, Boolean>.Create;
  FTimestamp := TRegEx.Create(cTimestamp, [roNotEmpty, roCompiled]);
end;

destructor TAtlasEventSites.Destroy;
begin
  FreeAndNil(FOwnTargets);
  FreeAndNil(FWanted);
  FreeAndNil(FKnown);
  inherited Destroy;
end;

function TAtlasEventSites.WithoutTimestamp(const ALine: string): string;
begin
  Result := FTimestamp.Replace(ALine, '');
  if Result = '' then
  begin
    Result := ALine;
  end;
end;

function TAtlasEventSites.TextOf(const AEntry: TAtlasEventEntry): string;
var
  mLine: string;
begin
  Result := '';
  if not (AEntry.Kind in cAtlasEventSiteKinds) then
  begin
    Exit;
  end;
  if (AEntry.Kind = FLastEntry.Kind) and (AEntry.Text = FLastEntry.Text) then
  begin
    Exit(FLastText);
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
  FLastEntry := AEntry;
  FLastText := Result;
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

function TAtlasEventSites.HasOwnTarget(const AText: string): Boolean;
begin
  Result := FOwnTargets.ContainsKey(AText);
  if Result then
  begin
    Exit;
  end;
  // „Wort.Wort“ im Text (Servername, Datei ohne Zeile, Unit.Routine) ist nur vielleicht ein Sprungziel.
  Result := TAtlasEventJump.Find(AText).Kind = TAtlasEventJumpKind.FileLine;
  if Result then
  begin
    if FOwnTargets.Count >= cMaxTexts then
    begin
      FOwnTargets.Clear;
    end;
    FOwnTargets.Add(AText, True);
  end;
end;

function TAtlasEventSites.Want(const AEntry: TAtlasEventEntry; AForce: Boolean): Boolean;
var
  mText: string;
begin
  mText := TextOf(AEntry);
  Result := (mText <> '') and not FKnown.ContainsKey(mText) and not MatchStr(mText, FPending);
  if not Result then
  begin
    Exit;
  end;
  // Schon vorgemerkte wandern nur nach hinten; durchsucht wird ein Text höchstens einmal, nicht bei jedem Zeichnen.
  if (FWanted.Remove(mText) < 0) and not AForce and HasOwnTarget(AEntry.Text) then
  begin
    Exit(False);
  end;
  FWanted.Add(mText);
  if FWanted.Count > cMaxWanted then
  begin
    FWanted.DeleteRange(0, FWanted.Count - cMaxWanted);
  end;
end;

function TAtlasEventSites.NextRequest(out ARequest: TAtlasEventSiteRequest): Boolean;
var
  mItem: TJSONObject;
  mArguments: TJSONArray;
  mFirst: Integer;
begin
  ARequest := Default(TAtlasEventSiteRequest);
  Result := (FPending = nil) and (FWanted.Count > 0);
  if not Result then
  begin
    Exit;
  end;
  mFirst := Max(0, FWanted.Count - cMaxLines);
  FPending := Copy(FWanted.ToArray, mFirst, cMaxLines);
  FWanted.DeleteRange(mFirst, Length(FPending));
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

function TAtlasEventSites.AcceptLine(AItem: TJSONObject; AComplete: Boolean): Boolean;
var
  mText: string;
  mSites: TArray<TAtlasEventSite>;
begin
  mText := TJsonRead.Text(AItem, 'text');
  mSites := SitesOf(TJsonRead.Objects(AItem, 'matches'));
  Result := False;
  if MatchStr(mText, FPending) and (AComplete or (mSites <> nil)) then
  begin
    // Auch eine vorläufige Stelle, die es doch nicht ist, muss aus der Liste.
    Result := (mSites <> nil) or FKnown.ContainsKey(mText);
    FKnown.AddOrSetValue(mText, mSites);
  end;
end;

function TAtlasEventSites.Accept(AId: Integer; const AJson: string): TAtlasEventSiteAnswer;
var
  mRoot, mItem: TJSONObject;
begin
  Result := Default(TAtlasEventSiteAnswer);
  Result.Current := (AId = FId) and (FPending <> nil);
  if not Result.Current then
  begin
    Exit;
  end;
  if FKnown.Count > cMaxTexts then
  begin
    FKnown.Clear;
  end;
  mRoot := TJsonRead.ParseObject(AJson);
  try
    // Ohne gelesene Units oder mit halbem Index wäre „keine Stelle“ voreilig.
    Result.Complete := (TJsonRead.Int(mRoot, 'units') > 0) and not TJsonRead.Flag(mRoot, 'indexing');
    for mItem in TJsonRead.Objects(mRoot, 'lines') do
    begin
      Result.Changed := AcceptLine(mItem, Result.Complete) or Result.Changed;
    end;
  finally
    mRoot.Free;
  end;
  if not Result.Complete then
  begin
    // Vorn: Was inzwischen zu sehen ist, geht vor.
    FWanted.InsertRange(0, FPending);
  end;
  FPending := nil;
end;

procedure TAtlasEventSites.Clear;
begin
  FKnown.Clear;
  FWanted.Clear;
  FOwnTargets.Clear;
  FPending := nil;
end;

end.
