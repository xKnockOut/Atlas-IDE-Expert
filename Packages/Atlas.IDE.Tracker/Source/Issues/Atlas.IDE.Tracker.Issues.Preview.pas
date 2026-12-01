unit Atlas.IDE.Tracker.Issues.Preview;

// Entscheidungen des Fensters „Atlas-Issue“ (#1264) ohne VCL und Open Tools
// API, damit sie ohne Fenster testbar sind:
// - TAtlasIssueHistory: Verlauf Zurück/Vor (Alt+Links/Alt+Rechts), höchstens
//   MaxEntries Einträge; ein neues Issue verwirft die Vor-Einträge.
// - TAtlasIssuePreview.Badges: Felder als Abzeichen in fester Reihenfolge
//   (Zustand, Priorität, Typ, Zuständig, Sprint/Meilenstein, Labels, erstellt,
//   aktualisiert).
// - Age: Zeitabstand für „vor 3 Std.“ (Tooltip mit der absoluten Zeit).
// - Kommentare: neueste unten, die ShownComments neuesten offen, ältere
//   eingeklappt („12 ältere Kommentare“). Aus einer Meldung (#1271) öffnet
//   das Fenster am ersten neuen Kommentar (CommentAt); liegt er bei den
//   eingeklappten, klappen sie auf.
// - Bilder: relative Adressen (YouTrack) sind Namen von Anhängen; geladen
//   wird nur, was beim Server des Tokens liegt (sonst ginge eine Anfrage an
//   einen Rechner aus dem Issue-Text). Anderes bleibt ein Link.
// - Fehler: Art und Befehl zum Beheben (Token hinterlegen, Einstellungen,
//   Im Browser öffnen, erneut versuchen); ohne Transport: nicht eingetragen
//   bzw. ohne Token (#1967, ohne IDE testbar).
// - Laden (#1967): ein späterer Wunsch gilt vor dem Ergebnis, ein veraltetes
//   Ergebnis wird nicht gezeigt. Verknüpftes Issue in der Vorschau, sonst seine
//   Seite, sonst die Seite aus der eingetragenen Adresse.

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

type
  TAtlasIssueHistoryEntry = record
    Target: TAtlasTrackerTarget;
    Key: string;
    class function Create(const ATarget: TAtlasTrackerTarget; const AKey: string): TAtlasIssueHistoryEntry; static;
    function SameAs(const AOther: TAtlasIssueHistoryEntry): Boolean;
  end;

  TAtlasIssueHistory = class
  public const
    cMaxEntries = 20;
  private
    FEntries: TArray<TAtlasIssueHistoryEntry>;
    FIndex: Integer;
  public
    constructor Create;
    /// <summary>Neues Issue: hinter dem aktuellen anhängen (Vor-Einträge entfallen); dasselbe wie das aktuelle
    /// ändert nichts.</summary>
    procedure Visit(const AEntry: TAtlasIssueHistoryEntry);
    function CanBack: Boolean;
    function CanForward: Boolean;
    function GoBack(out AEntry: TAtlasIssueHistoryEntry): Boolean;
    function GoForward(out AEntry: TAtlasIssueHistoryEntry): Boolean;
    function Current(out AEntry: TAtlasIssueHistoryEntry): Boolean;
    function Count: Integer;
    procedure Clear;
  end;

{$SCOPEDENUMS ON}
  TAtlasIssueBadgeKind = (State, Priority, Kind, Assignee, Sprint, LabelName, Created, Updated);
  TAtlasIssueAgeUnit = (JustNow, Minutes, Hours, Days, Months, Years);
  /// <summary>Was das Fenster bei einem Fehler anbietet.</summary>
  TAtlasIssueFix = (None, EnterToken, Settings, Browser, Retry);
  /// <summary>Ergebnis eines Ladens: ein weiterer Wunsch wartet (der zählt), veraltet (ein neuerer läuft),
  /// zeigen bzw. Fehler zeigen.</summary>
  TAtlasIssueLoadStep = (Pending, Outdated, Show, Fail);
  /// <summary>Verknüpftes Issue öffnen: in der Vorschau, seine Seite, Seite aus der eingetragenen Adresse.</summary>
  TAtlasIssueLinkOpen = (Preview, Page, IssuePage);
{$SCOPEDENUMS OFF}

  TAtlasIssueBadge = record
    Kind: TAtlasIssueBadgeKind;
    Text: string;
    /// <summary>Created, Updated: Zeitpunkt (UTC).</summary>
    Time: TDateTime;
  end;

  TAtlasIssueAge = record
    UnitKind: TAtlasIssueAgeUnit;
    Count: Integer;
  end;

  TAtlasIssuePreview = class
  public const
    /// <summary>So viele neueste Kommentare sind offen; ältere eingeklappt.</summary>
    cShownComments = 3;
    /// <summary>Zeitgrenze des Ladens.</summary>
    cTimeoutMs = 10000;
    /// <summary>Größte Bilddatei für die Vorschau.</summary>
    cMaxImageBytes = 8 * 1024 * 1024;
    /// <summary>Größter Anhang zum Öffnen.</summary>
    cMaxAttachmentBytes = 64 * 1024 * 1024;
    /// <summary>Spielraum zwischen dem Anker einer Meldung und der Zeit des Kommentars.</summary>
    cAnchorSlackMs = 2000;
    /// <summary>Endungen, die Atlas nicht startet, sondern im Explorer zeigt.</summary>
    cRiskyExtensions = '.exe.com.bat.cmd.scr.pif.msi.msp.ps1.psm1.vbs.vbe.js.jse.wsf.wsh.hta.lnk.reg.cpl.jar.dll.' +
      'appref-ms.application.';
  public
    class function Badges(const ADetails: TAtlasTrackerDetails): TArray<TAtlasIssueBadge>; static;
    /// <summary>Abstand von AThen bis ANow (beide UTC).</summary>
    class function Age(AThen, ANow: TDateTime): TAtlasIssueAge; static;
    /// <summary>Anzahl eingeklappter älterer Kommentare (0, wenn AExpanded).</summary>
    class function CollapsedComments(ACount: Integer; AExpanded: Boolean): Integer; static;
    /// <summary>Kommentar zum Anker einer Meldung (#1271, UTC): der erste, der höchstens AnchorSlackMs vor AAnchor
    /// angelegt wurde (Aktivität und Kommentar tragen nicht immer dieselbe Millisekunde); ohne passenden der
    /// letzte. -1 ohne Kommentare oder ohne Anker.</summary>
    class function CommentAt(const AComments: TArray<TAtlasTrackerComment>; AAnchor: TDateTime): Integer; static;
    /// <summary>Adresse eines Bilds im Markdown: relative Namen über die Anhänge; '' ohne.</summary>
    class function ImageUrl(const ADetails: TAtlasTrackerDetails; const AUrl: string): string; static;
    /// <summary>Bild bzw. Anhang darf mit dem Transport des Trackers geladen werden: https beim Server
    /// AApiServer (dem einzigen, an den das Token geht).</summary>
    class function MayLoad(const AUrl, AApiServer: string): Boolean; static;
    /// <summary>Darf im Browser geöffnet werden: http(s) ohne Benutzer in der Adresse.</summary>
    class function MayBrowse(const AUrl: string): Boolean; static;
    /// <summary>AUrl im Browser öffnen, nur wenn MayBrowse (#1455 Paket 2d: über IAtlasTrackerShell); False
    /// sonst.</summary>
    class function Browse(const AUrl: string): Boolean; static;
    /// <summary>Seite des Issues AKey aus der eingetragenen Adresse (AProvider.IssuePage, nie eine aus der Antwort)
    /// über Browse öffnen; False ohne Anbieter.</summary>
    class function BrowseIssue(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const AKey: string): Boolean; static;
    /// <summary>Ausführbares (cRiskyExtensions, auch ohne Endung) nie starten.</summary>
    class function IsRisky(const AFileName: string): Boolean; static;
    /// <summary>Geladenen Anhang öffnen; Ausführbares (IsRisky) nur im Explorer zeigen.</summary>
    class function OpenDownloaded(const AFileName: string): Boolean; static;
    class function FixOf(AError: TAtlasCiFetchError): TAtlasIssueFix; static;
    /// <summary>Fehler, wenn kein Transport entsteht: ohne Anbieter bzw. ohne Anmeldespeicher nicht eingetragen,
    /// sonst fehlt das Token.</summary>
    class function MissingTransport(AHasProvider, ACanTransport: Boolean): TAtlasCiFetchError; static;
    /// <summary>Was mit dem Ergebnis des Ladens AGeneration geschieht; ACurrent ist der jüngste Wunsch.</summary>
    class function LoadStep(AHasPending: Boolean; AGeneration, ACurrent: Integer;
      ASucceeded: Boolean): TAtlasIssueLoadStep; static;
    /// <summary>ALink öffnen; APreview: die Vorschau läuft und ist eingeschaltet.</summary>
    class function LinkOpen(const ALink: TAtlasTrackerLink; APreview: Boolean): TAtlasIssueLinkOpen; static;
    /// <summary>Kennung aus einer Eingabe ("ATL-12", "#753", "753", Adresse eines Issues); '' ungültig.
    /// </summary>
    class function KeyOf(const AProvider, AInput: string): string; static;
    /// <summary>Beispiel für die Eingabe: GitHub "#753", sonst "ATL-123".</summary>
    class function KeyExample(const AProvider: string): string; static;
    /// <summary>Dateiname für einen Anhang (ohne Pfadteile und verbotene Zeichen).</summary>
    class function SafeFileName(const AName: string): string; static;
  end;

implementation

uses
  System.DateUtils,
  System.StrUtils,
  Atlas.IDE.Tracker.Issues.Files;

const
  cMinutesPerHour = 60;
  cMinutesPerDay = 24 * cMinutesPerHour;
  /// <summary>Bis zu so vielen Tagen zählt Age in Tagen, danach in Monaten zu cDaysPerMonth.</summary>
  cMaxAgeDays = 31;
  cDaysPerMonth = 30;
  cDaysPerYear = 365;
  /// <summary>Höchstlänge des Dateinamens eines Anhangs.</summary>
  cMaxFileNameLength = 120;

{ TAtlasIssueHistoryEntry }

class function TAtlasIssueHistoryEntry.Create(const ATarget: TAtlasTrackerTarget;
  const AKey: string): TAtlasIssueHistoryEntry;
begin
  Result.Target := ATarget;
  Result.Key := Trim(AKey);
end;

function TAtlasIssueHistoryEntry.SameAs(const AOther: TAtlasIssueHistoryEntry): Boolean;
begin
  Result := SameText(Target.Server, AOther.Target.Server) and SameText(Target.Project, AOther.Target.Project) and
    SameText(Key, AOther.Key);
end;

{ TAtlasIssueHistory }

constructor TAtlasIssueHistory.Create;
begin
  inherited Create;
  FEntries := nil;
  FIndex := -1;
end;

procedure TAtlasIssueHistory.Visit(const AEntry: TAtlasIssueHistoryEntry);
begin
  if (FIndex >= 0) and FEntries[FIndex].SameAs(AEntry) then
  begin
    Exit;
  end;
  SetLength(FEntries, FIndex + 1);
  FEntries := FEntries + [AEntry];
  if Length(FEntries) > cMaxEntries then
  begin
    FEntries := Copy(FEntries, Length(FEntries) - cMaxEntries, cMaxEntries);
  end;
  FIndex := High(FEntries);
end;

function TAtlasIssueHistory.CanBack: Boolean;
begin
  Result := FIndex > 0;
end;

function TAtlasIssueHistory.CanForward: Boolean;
begin
  Result := (FIndex >= 0) and (FIndex < High(FEntries));
end;

function TAtlasIssueHistory.GoBack(out AEntry: TAtlasIssueHistoryEntry): Boolean;
begin
  Result := CanBack;
  if Result then
  begin
    Dec(FIndex);
  end;
  Current(AEntry);
end;

function TAtlasIssueHistory.GoForward(out AEntry: TAtlasIssueHistoryEntry): Boolean;
begin
  Result := CanForward;
  if Result then
  begin
    Inc(FIndex);
  end;
  Current(AEntry);
end;

function TAtlasIssueHistory.Current(out AEntry: TAtlasIssueHistoryEntry): Boolean;
begin
  AEntry := Default(TAtlasIssueHistoryEntry);
  Result := FIndex >= 0;
  if Result then
  begin
    AEntry := FEntries[FIndex];
  end;
end;

function TAtlasIssueHistory.Count: Integer;
begin
  Result := Length(FEntries);
end;

procedure TAtlasIssueHistory.Clear;
begin
  FEntries := nil;
  FIndex := -1;
end;

{ TAtlasIssuePreview }

class function TAtlasIssuePreview.Badges(const ADetails: TAtlasTrackerDetails): TArray<TAtlasIssueBadge>;

  procedure Add(AKind: TAtlasIssueBadgeKind; const AText: string; ATime: TDateTime);
  var
    mBadge: TAtlasIssueBadge;
  begin
    if (AText = '') and (ATime <= 0) then
    begin
      Exit;
    end;
    mBadge.Kind := AKind;
    mBadge.Text := AText;
    mBadge.Time := ATime;
    Result := Result + [mBadge];
  end;

var
  mLabel: string;
begin
  Result := nil;
  Add(TAtlasIssueBadgeKind.State, ADetails.State, 0);
  Add(TAtlasIssueBadgeKind.Priority, ADetails.Priority, 0);
  Add(TAtlasIssueBadgeKind.Kind, ADetails.Kind, 0);
  Add(TAtlasIssueBadgeKind.Assignee, ADetails.Assignee, 0);
  Add(TAtlasIssueBadgeKind.Sprint, ADetails.Sprint, 0);
  for mLabel in ADetails.Labels do
  begin
    Add(TAtlasIssueBadgeKind.LabelName, mLabel, 0);
  end;
  Add(TAtlasIssueBadgeKind.Created, '', ADetails.Created);
  Add(TAtlasIssueBadgeKind.Updated, '', ADetails.Updated);
end;

class function TAtlasIssuePreview.Age(AThen, ANow: TDateTime): TAtlasIssueAge;
var
  mMinutes: Int64;
begin
  Result := Default(TAtlasIssueAge);
  mMinutes := MinutesBetween(ANow, AThen);
  if (AThen <= 0) or (AThen > ANow) or (mMinutes < 1) then
  begin
    Result.UnitKind := TAtlasIssueAgeUnit.JustNow;
  end
  else if mMinutes < cMinutesPerHour then
  begin
    Result.UnitKind := TAtlasIssueAgeUnit.Minutes;
    Result.Count := Integer(mMinutes);
  end
  else if mMinutes < cMinutesPerDay then
  begin
    Result.UnitKind := TAtlasIssueAgeUnit.Hours;
    Result.Count := Integer(mMinutes div cMinutesPerHour);
  end
  else if mMinutes < cMaxAgeDays * cMinutesPerDay then
  begin
    Result.UnitKind := TAtlasIssueAgeUnit.Days;
    Result.Count := Integer(mMinutes div cMinutesPerDay);
  end
  else if mMinutes < cDaysPerYear * cMinutesPerDay then
  begin
    Result.UnitKind := TAtlasIssueAgeUnit.Months;
    Result.Count := Integer(mMinutes div (cDaysPerMonth * cMinutesPerDay));
  end
  else
  begin
    Result.UnitKind := TAtlasIssueAgeUnit.Years;
    Result.Count := Integer(mMinutes div (cDaysPerYear * cMinutesPerDay));
  end;
end;

class function TAtlasIssuePreview.CollapsedComments(ACount: Integer; AExpanded: Boolean): Integer;
begin
  Result := 0;
  if not AExpanded and (ACount > cShownComments) then
  begin
    Result := ACount - cShownComments;
  end;
end;

class function TAtlasIssuePreview.CommentAt(const AComments: TArray<TAtlasTrackerComment>;
  AAnchor: TDateTime): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if (AAnchor <= 0) or (Length(AComments) = 0) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(AComments) do
  begin
    if AComments[mIndex].Created >= AAnchor - cAnchorSlackMs / MSecsPerDay then
    begin
      Exit(mIndex);
    end;
  end;
  Result := High(AComments);
end;

class function TAtlasIssuePreview.ImageUrl(const ADetails: TAtlasTrackerDetails; const AUrl: string): string;
var
  mUrl: string;
  mIndex: Integer;
begin
  mUrl := Trim(AUrl);
  if StartsText('https://', mUrl) or StartsText('http://', mUrl) then
  begin
    Exit(mUrl);
  end;
  // YouTrack: ![](bildschirm.png) nennt einen Anhang.
  mIndex := ADetails.AttachmentIndex(mUrl);
  Result := '';
  if mIndex >= 0 then
  begin
    Result := ADetails.Attachments[mIndex].Url;
  end;
end;

class function TAtlasIssuePreview.MayLoad(const AUrl, AApiServer: string): Boolean;
var
  mServer: string;
begin
  mServer := TAtlasTrackerTarget.Create('', AUrl, '', '').Server;
  Result := StartsText('https://', mServer) and (AApiServer <> '') and SameText(mServer, AApiServer);
end;

class function TAtlasIssuePreview.MayBrowse(const AUrl: string): Boolean;
begin
  Result := (StartsText('https://', AUrl) or StartsText('http://', AUrl)) and
    (TAtlasTrackerTarget.Create('', AUrl, '', '').Server <> '');
end;

class function TAtlasIssuePreview.Browse(const AUrl: string): Boolean;
begin
  // Nur Web-Adressen ohne Benutzer; nie eine Datei oder ein anderes Schema aus dem Issue-Text.
  Result := MayBrowse(AUrl) and TAtlasTrackerFiles.Shell.Open(AUrl);
end;

class function TAtlasIssuePreview.BrowseIssue(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const AKey: string): Boolean;
begin
  Result := (AProvider <> nil) and Browse(AProvider.IssuePage(ATarget, AKey));
end;

class function TAtlasIssuePreview.IsRisky(const AFileName: string): Boolean;
var
  mExtension: string;
begin
  mExtension := LowerCase(ExtractFileExt(AFileName));
  Result := (mExtension = '') or (Pos(mExtension + '.', cRiskyExtensions) > 0);
end;

class function TAtlasIssuePreview.OpenDownloaded(const AFileName: string): Boolean;
begin
  if IsRisky(AFileName) then
  begin
    Exit(TAtlasTrackerFiles.Shell.Reveal(AFileName));
  end;
  Result := TAtlasTrackerFiles.Shell.OpenFile(AFileName);
end;

class function TAtlasIssuePreview.MissingTransport(AHasProvider, ACanTransport: Boolean): TAtlasCiFetchError;
begin
  Result := TAtlasCiFetchError.Unauthorized;
  if not AHasProvider or not ACanTransport then
  begin
    Result := TAtlasCiFetchError.NotConfigured;
  end;
end;

class function TAtlasIssuePreview.LoadStep(AHasPending: Boolean; AGeneration, ACurrent: Integer;
  ASucceeded: Boolean): TAtlasIssueLoadStep;
begin
  if AHasPending then
  begin
    Exit(TAtlasIssueLoadStep.Pending);
  end;
  if AGeneration <> ACurrent then
  begin
    Exit(TAtlasIssueLoadStep.Outdated);
  end;
  if ASucceeded then
  begin
    Exit(TAtlasIssueLoadStep.Show);
  end;
  Result := TAtlasIssueLoadStep.Fail;
end;

class function TAtlasIssuePreview.LinkOpen(const ALink: TAtlasTrackerLink; APreview: Boolean): TAtlasIssueLinkOpen;
begin
  if ALink.Local and APreview then
  begin
    Exit(TAtlasIssueLinkOpen.Preview);
  end;
  if ALink.Page <> '' then
  begin
    Exit(TAtlasIssueLinkOpen.Page);
  end;
  // Nur die Seite aus der eingetragenen Adresse.
  Result := TAtlasIssueLinkOpen.IssuePage;
end;

class function TAtlasIssuePreview.FixOf(AError: TAtlasCiFetchError): TAtlasIssueFix;
begin
  case AError of
    TAtlasCiFetchError.Unauthorized:
      Result := TAtlasIssueFix.EnterToken;
    TAtlasCiFetchError.NotConfigured, TAtlasCiFetchError.UnknownProvider:
      Result := TAtlasIssueFix.Settings;
    TAtlasCiFetchError.NotFound:
      Result := TAtlasIssueFix.Browser;
    TAtlasCiFetchError.Network, TAtlasCiFetchError.Timeout, TAtlasCiFetchError.Server, TAtlasCiFetchError.Invalid:
      Result := TAtlasIssueFix.Retry;
  else
    Result := TAtlasIssueFix.None;
  end;
end;

class function TAtlasIssuePreview.KeyExample(const AProvider: string): string;
begin
  if SameText(AProvider, TAtlasTrackerTarget.cGitHub) then
  begin
    Result := '#753';
  end
  else
  begin
    Result := 'ATL-123';
  end;
end;

// Adresse eines Issues: letzter Pfadteil (".../issue/ATL-12", ".../issues/753").
function KeyFromAddress(const AText: string): string;
begin
  Result := AText;
  if not (StartsText('https://', Result) or StartsText('http://', Result)) then
  begin
    Exit;
  end;
  while EndsStr('/', Result) do
  begin
    Delete(Result, Length(Result), 1);
  end;
  Result := Copy(Result, LastDelimiter('/', Result) + 1, MaxInt);
  if Pos('?', Result) > 0 then
  begin
    Result := Copy(Result, 1, Pos('?', Result) - 1);
  end;
  if Pos('#', Result) > 0 then
  begin
    Result := Copy(Result, 1, Pos('#', Result) - 1);
  end;
end;

function OnlyChars(const AText: string; const AChars: TSysCharSet): Boolean;
var
  mIndex: Integer;
begin
  Result := True;
  for mIndex := 1 to Length(AText) do
  begin
    if not CharInSet(AText[mIndex], AChars) then
    begin
      Exit(False);
    end;
  end;
end;

// GitHub: #753 oder 753.
function GitHubKeyOf(const AText: string): string;
var
  mText: string;
begin
  Result := '';
  mText := AText;
  if StartsStr('#', mText) then
  begin
    Delete(mText, 1, 1);
  end;
  if (mText <> '') and OnlyChars(mText, ['0'..'9']) and (StrToIntDef(mText, 0) > 0) then
  begin
    Result := '#' + IntToStr(StrToIntDef(mText, 0));
  end;
end;

// YouTrack: PROJ-123.
function YouTrackKeyOf(const AText: string): string;
begin
  Result := '';
  if (AText = '') or (Pos('-', AText) < 2) or (Pos('-', AText) = Length(AText)) then
  begin
    Exit;
  end;
  if OnlyChars(AText, ['A'..'Z', 'a'..'z', '0'..'9', '-', '_']) then
  begin
    Result := UpperCase(AText);
  end;
end;

class function TAtlasIssuePreview.KeyOf(const AProvider, AInput: string): string;
var
  mText: string;
begin
  mText := KeyFromAddress(Trim(AInput));
  if SameText(AProvider, TAtlasTrackerTarget.cGitHub) then
  begin
    Result := GitHubKeyOf(mText);
  end
  else
  begin
    Result := YouTrackKeyOf(mText);
  end;
end;

class function TAtlasIssuePreview.SafeFileName(const AName: string): string;
var
  mIndex: Integer;
begin
  // Letzter Teil nach / bzw. \, unabhängig vom Trennzeichen des Systems.
  Result := Trim(AName);
  Result := Copy(Result, LastDelimiter('/\', Result) + 1, MaxInt);
  for mIndex := 1 to Length(Result) do
  begin
    if CharInSet(Result[mIndex], ['<', '>', ':', '"', '|', '?', '*']) or (Result[mIndex] < ' ') then
    begin
      Result[mIndex] := '_';
    end;
  end;
  while (Result <> '') and CharInSet(Result[Length(Result)], ['.', ' ']) do
  begin
    Delete(Result, Length(Result), 1);
  end;
  while (Result <> '') and (Result[1] = '.') do
  begin
    Delete(Result, 1, 1);
  end;
  if Result = '' then
  begin
    Result := 'anhang';
  end;
  Result := Copy(Result, 1, cMaxFileNameLength);
end;

end.
