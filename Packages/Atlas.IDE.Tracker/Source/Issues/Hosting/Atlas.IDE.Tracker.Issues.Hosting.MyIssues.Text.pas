/// <summary>Texte und Farben des Bereichs „Meine Issues“ ohne Steuerelement.</summary>
/// <remarks>
/// Texte und Farben des Bereichs „Meine Issues“ ohne Steuerelement (#765): Stand, Filter, Fußzeile, Abfragen,
/// Gruppen, Pull Request, Zustandskachel, Hinweise, wieder geöffnete Issues (#2127) und Sperren einer Zeile ohne
/// Recht im Tracker (#2437: Schloss und Grund, fertig berechnet in TAtlasIssuesView.Locks), dazu Reihenfolge und Text
/// der Chips einer Zeile samt Stimmen (#2457). Gezeichnet wird in
/// Atlas.IDE.Tracker.Issues.Hosting.MyIssues; die Zustandskachel und die Tests lesen die Texte hier.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Text;

interface

uses
  Vcl.Graphics,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

type
{$SCOPEDENUMS ON}
  /// <summary>Was an einer Stelle des Bereichs liegt (Treffer der Maus).</summary>
  TAtlasIssuesHitKind = (None, Row, Key, PullRequest, Start, Assign, Filter, Continue, Dismiss, Reason,
    Tag);
  /// <summary>Chips einer Zeile in ihrer Reihenfolge: Quelle bei „Alle zusammen“, „wieder offen“, „aktuell“, Stimmen,
  /// Felder. Dahinter folgen die Tags (#3803) und der Pull Request.</summary>
  TAtlasIssuesChipKind = (Source, Reopened, Active, Votes, Field);
{$SCOPEDENUMS OFF}

  /// <summary>Chip in der zweiten Zeile eines Issues.</summary>
  TAtlasIssuesChip = record
    /// <summary>Art; bestimmt die Farbe.</summary>
    Kind: TAtlasIssuesChipKind;
    /// <summary>Beschriftung.</summary>
    Text: string;
  end;

  TAtlasIssuesHit = record
    Kind: TAtlasIssuesHitKind;
    /// <summary>Zeile; -1 sonst.</summary>
    Index: Integer;
    /// <summary>Stelle des Tags in den Tags der Zeile (#3803); -1 sonst.</summary>
    Tag: Integer;
    /// <summary>Treffer der Art AKind mit Index AIndex.</summary>
    class function Create(AKind: TAtlasIssuesHitKind; AIndex: Integer): TAtlasIssuesHit; static;
    /// <summary>Treffer auf den Chip ATag der Zeile ARow.</summary>
    class function OfTag(ARow, ATag: Integer): TAtlasIssuesHit; static;
    /// <summary>Getroffenes Tag in AView; False, wenn der Treffer keines ist oder es dort nicht gibt.</summary>
    function TagIn(const AView: TAtlasIssuesView; out ATag: TAtlasIssueTag): Boolean;
  end;

  /// <summary>Wem das Kontextmenü gilt: Zeile und Issue beim Öffnen. Kommt bei offenem Menü eine neue Liste, gilt der
  /// Klick weiter diesem Issue.</summary>
  TAtlasIssuesMenuTarget = record
    /// <summary>Zeile beim Öffnen; -1 = keine.</summary>
    Row: Integer;
    /// <summary>Issue dieser Zeile; leer ohne HasItem.</summary>
    Item: TAtlasTrackerIssue;
    /// <summary>Zur Zeile gehört ein Issue.</summary>
    HasItem: Boolean;
    /// <summary>Zeile ARow der Ansicht AView.</summary>
    class function Create(const AView: TAtlasIssuesView; ARow: Integer): TAtlasIssuesMenuTarget; static;
    /// <summary>Steht das Issue in der Zeile AIndex von AView?</summary>
    function IsAt(const AView: TAtlasIssuesView; AIndex: Integer): Boolean;
    /// <summary>Sperren des Issues in AView; alles frei, wenn es dort fehlt.</summary>
    function LocksIn(const AView: TAtlasIssuesView): TAtlasIssueRowLocks;
  end;

  /// <summary>Texte und Farben des Bereichs, ohne Steuerelement (auch für die Zustandskachel und Tests).</summary>
  TAtlasTrackerIssuesText = class
  private
    /// <summary>Fußzeile AText zum aktuellen Issue, das die Liste nicht zeigt; False ohne.</summary>
    class function ActiveFooter(const AView: TAtlasIssuesView; out AText: string): Boolean; static;
    /// <summary>Fußzeile, solange kein Tracker eingerichtet ist.</summary>
    class function NotConfiguredFooter(const AView: TAtlasIssuesView): string; static;
    /// <summary>Was „Beginnen“ tut; '' ohne Issues.</summary>
    class function StartFooter(const AView: TAtlasIssuesView): string; static;
    /// <summary>Hinweis zur Zeile AIndex von AView (schon mit ihren Angaben, ForRow): Kennung und Titel, Quelle,
    /// Zuständiger (#2455), Stimmen (#2457), neue Änderungen.</summary>
    class function RowHint(const AView: TAtlasIssuesView; AIndex: Integer): string; static;
  public const
    /// <summary>Vor dem Titel des Bereichs, solange ein Issue einen Punkt trägt.</summary>
    cUnseenMark = '● ';
    // Dieselben Töne wie „Testergebnisse“ und „Projekte“: lesbar im hellen und im dunklen Thema.
    cGreenColor = TColor($0043A02E);
    cYellowColor = TColor($001A8CC9);
    cRedColor = TColor($002E22CF);
    cGrayColor = TColor($00817666);
  public
    /// <summary>Zeile über der Liste: Stand, Fehler, „Stand vom …“; '' bei frischem Stand.</summary>
    class function StatusText(const AView: TAtlasIssuesView): string; static;
    /// <summary>Text zur leeren Liste; '' solange Zeilen, Gruppen oder bei „Alle zusammen“ (#2645) nur Hinweise
    /// der Quellen da sind.</summary>
    class function EmptyText(const AView: TAtlasIssuesView): string; static;
    /// <summary>„Gefiltert: „Sprint 12“, meine offen · alle zeigen“; '' ohne Filter (#1277).</summary>
    class function FilterText(const AView: TAtlasIssuesView): string; static;
    /// <summary>Fußzeile: Hinweis, sonst aktuelles Issue außerhalb der Liste, sonst was „Beginnen“ tut.</summary>
    class function FooterText(const AView: TAtlasIssuesView): string; static;
    /// <summary>Die Fußzeile ist der Link „zuordnen …“ (#1261): Projekt ohne Tracker, Zuordnen möglich.</summary>
    class function FooterIsAssign(const AView: TAtlasIssuesView): Boolean; static;
    /// <summary>Zeile unter der Fußzeile (#1262): „Firma · KASSE · Abfrage: …“; '' ohne Tracker.</summary>
    class function SourceText(const AView: TAtlasIssuesView): string; static;
    /// <summary>Eintrag der Klappliste: „Name (3)“, ohne Zahl nur der Name. Ohne AExact stammt ACount aus einer Liste
    /// mit höchstens MaxItems Zeilen: dann ab MaxItems „Name (10+)“.</summary>
    class function QueryCaption(const AName: string; ACount: Integer; AExact: Boolean): string; static;
    /// <summary>„ · meine“ bzw. „ · geteilt“ hinter einer im Tracker gespeicherten Suche (#2439); '' sonst.</summary>
    class function OwnerMark(const AQuery: TAtlasTrackerQuery): string; static;
    /// <summary>Klappliste sichtbar: eingeschaltet und Tracker mit Abfragen.</summary>
    class function ShowsQueryPicker(const AView: TAtlasIssuesView): Boolean; static;
    /// <summary>Text zum Fehler AError.</summary>
    class function ErrorText(AError: TAtlasCiFetchError): string; static;
    /// <summary>Kopf einer Gruppe bei „Alle“ (#1928): „YouTrack · KASSE (7)“.</summary>
    class function GroupCaption(const AGroup: TAtlasIssuesGroup): string; static;
    /// <summary>Rechts im Kopf: „+ N weitere“, wird abgefragt, kein Zugang, Fehler bzw. keine Issues; '' sonst.
    /// </summary>
    class function GroupNote(const AGroup: TAtlasIssuesGroup): string; static;
    /// <summary>„PR #760 · CI grün“, „PR #760 (Entwurf)“; '' ohne Pull Request.</summary>
    class function PullRequestText(const APull: TAtlasTrackerPullRequest): string; static;
    /// <summary>Chips zur Zeile AIndex von AView (schon mit ihren Angaben, ForRow) mit den Feldern AFields, von
    /// links nach rechts; „▲ 7“ nur mit Stimmen.</summary>
    class function Chips(const AView: TAtlasIssuesView; AIndex: Integer; const AFields: TArray<string>):
      TArray<TAtlasIssuesChip>; static;
    /// <summary>Farbe zum Stand AChecks der Prüfungen.</summary>
    class function ChecksColor(AChecks: TAtlasTrackerChecks): TColor; static;
    /// <summary>Kurztext „ATL-123 · 3 offen“ (Zustandskachel und Statusfeld); ohne aktuelles Issue „3 offen“
    /// mit dem Anbieter.</summary>
    class function TileText(const AView: TAtlasIssuesView): string; static;
    /// <summary>Kann „Beginnen“ in AView einen Branch anlegen (Git oder SVN)?</summary>
    class function CanBranch(const AView: TAtlasIssuesView): Boolean; static;
    /// <summary>Hinweis auf „Beginnen“: Branch nach Muster bzw. „Merkt … als aktuelles Issue“; ARules aus der
    /// Quelle.</summary>
    class function StartHint(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
      const AIssue: TAtlasTrackerIssue): string; static;
    /// <summary>Grund, warum der Knopf der Zeile AIndex („Beginnen“ bzw. im Prüfzustand „Prüfen …“) gesperrt ist
    /// (#2437); '' = frei.</summary>
    class function StartLock(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
      AIndex: Integer): string; static;
    /// <summary>Beschriftung dieses Knopfs, gesperrt mit Schloss.</summary>
    class function StartText(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
      AIndex: Integer): string; static;
    /// <summary>Löst ein Klick auf AHit etwas aus? Für den Mauszeiger.</summary>
    class function Clickable(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
      const AHit: TAtlasIssuesHit): Boolean; static;
    /// <summary>Hinweis an der Stelle AHit, bei einer Sperre ihr Grund; '' ohne.</summary>
    class function HintAt(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
      const AHit: TAtlasIssuesHit): string; static;
    /// <summary>Titel des Bereichs: „Meine Issues · Projekt“; ohne Projekt „Meine Issues“.</summary>
    class function TitleText(const AProjectName: string): string; overload; static;
    /// <summary>Wie oben, mit Punkt davor, wenn AUnseen (#1271: neue Änderungen an einem Issue).</summary>
    class function TitleText(const AProjectName: string; AUnseen: Boolean): string; overload; static;
    /// <summary>Grund unter einem wieder geöffneten Issue (#2127): „Jana, vor 20 min: „…““, ohne Kommentar
    /// „Erledigt → In Bearbeitung, kein neuer Kommentar“.</summary>
    class function ReasonText(const AReopen: TAtlasTrackerReopen; ANowUtc: TDateTime): string; static;
    /// <summary>Jetzt in UTC, für ReasonText.</summary>
    class function NowUtc: TDateTime; static;
    /// <summary>„Weiterarbeiten auf issue/ATL-2052“; ohne gemerkten Branch „Weiterarbeiten“, mit dem Grund ALock einer
    /// Sperre davor das Schloss.</summary>
    class function ContinueText(const AReopen: TAtlasTrackerReopen; const ALock: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.QueryTexts,
  Atlas.IDE.Tracker.Issues.Hosting.TagTexts,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults;

const
  cSeparator = ' · ';
  cStaleTimeFormat = 'ddddd t';
  cQueryCaptionMore = '%s (%d+)';
  cQueryCaptionCount = '%s (%d)';
  cPullRequestPrefix = 'PR #';
  cVotesFormat = '▲ %d';
  /// <summary>Zeile „Zuständig: Anna Berger“ im Hinweis.</summary>
  cAssigneeFormat = '%s: %s';

/// <summary>Teile mit „ · “ verbunden; leere fallen weg.</summary>
function JoinParts(const AParts: TArray<string>): string;
var
  mPart: string;
begin
  Result := '';
  for mPart in AParts do
  begin
    if mPart = '' then
    begin
      Continue;
    end;
    if Result <> '' then
    begin
      Result := Result + cSeparator;
    end;
    Result := Result + mPart;
  end;
end;

/// <summary>Chip der Art AKind an AChips hängen; ein leerer AText fällt weg.</summary>
procedure AddChip(var AChips: TArray<TAtlasIssuesChip>; AKind: TAtlasIssuesChipKind; const AText: string);
var
  mCount: Integer;
begin
  if AText <> '' then
  begin
    mCount := Length(AChips);
    SetLength(AChips, mCount + 1);
    AChips[mCount].Kind := AKind;
    AChips[mCount].Text := AText;
  end;
end;

/// <summary>Der Knopf der Zeile AIndex heißt „Prüfen …“ statt „Beginnen“ (#2126); False ohne Regeln.</summary>
function ReviewsRow(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView; AIndex: Integer): Boolean;
begin
  Result := (ARules <> nil) and ARules.Reviews(AView.ForRow(AIndex), AView.Items[AIndex]);
end;

/// <summary>Grund AReason einer Sperre, ohne eine der Hinweis AHint.</summary>
function ReasonOr(const AReason, AHint: string): string;
begin
  Result := AReason;
  if Result = '' then
  begin
    Result := AHint;
  end;
end;

{ TAtlasIssuesHit }

class function TAtlasIssuesHit.Create(AKind: TAtlasIssuesHitKind; AIndex: Integer): TAtlasIssuesHit;
begin
  Result.Kind := AKind;
  Result.Index := AIndex;
  Result.Tag := -1;
end;

class function TAtlasIssuesHit.OfTag(ARow, ATag: Integer): TAtlasIssuesHit;
begin
  Result := Create(TAtlasIssuesHitKind.Tag, ARow);
  Result.Tag := ATag;
end;

function TAtlasIssuesHit.TagIn(const AView: TAtlasIssuesView; out ATag: TAtlasIssueTag): Boolean;
begin
  ATag := Default(TAtlasIssueTag);
  Result := (Kind = TAtlasIssuesHitKind.Tag) and (Index >= 0) and (Index <= High(AView.Items)) and (Tag >= 0) and
    (Tag <= High(AView.Items[Index].Tags));
  if Result then
  begin
    ATag := AView.Items[Index].Tags[Tag];
  end;
end;

{ TAtlasIssuesMenuTarget }

class function TAtlasIssuesMenuTarget.Create(const AView: TAtlasIssuesView; ARow: Integer): TAtlasIssuesMenuTarget;
begin
  Result.Row := ARow;
  Result.Item := TAtlasTrackerIssue.Empty;
  Result.HasItem := (ARow >= 0) and (ARow <= High(AView.Items));
  if Result.HasItem then
  begin
    Result.Item := AView.Items[ARow];
  end;
end;

function TAtlasIssuesMenuTarget.IsAt(const AView: TAtlasIssuesView; AIndex: Integer): Boolean;
begin
  Result := HasItem and (AIndex >= 0) and (AIndex <= High(AView.Items)) and
    SameText(AView.Items[AIndex].Key, Item.Key) and (AView.Items[AIndex].Title = Item.Title);
end;

function TAtlasIssuesMenuTarget.LocksIn(const AView: TAtlasIssuesView): TAtlasIssueRowLocks;
var
  mIndex: Integer;
begin
  mIndex := Row;
  if not IsAt(AView, mIndex) then
  begin
    // Neue Liste bei offenem Menü: Die Sperren gelten dem Issue, nicht der Zeile.
    mIndex := High(AView.Items);
    while (mIndex >= 0) and not IsAt(AView, mIndex) do
    begin
      Dec(mIndex);
    end;
  end;
  Result := AView.LocksOf(mIndex);
end;

{ TAtlasTrackerIssuesText }

class function TAtlasTrackerIssuesText.CanBranch(const AView: TAtlasIssuesView): Boolean;
begin
  Result := (AView.VcsKind = TAtlasVcsKind.Git) or (AView.VcsKind = TAtlasVcsKind.Svn);
end;

class function TAtlasTrackerIssuesText.ActiveFooter(const AView: TAtlasIssuesView; out AText: string): Boolean;
var
  mIndex: Integer;
begin
  // Aktuelles Issue, das die Liste nicht zeigt (z. B. schon geschlossen oder anderer Bearbeiter). Bei „Alle
  // zusammen“ (#2645) zählt nur eine Zeile, in deren Projekt es das aktuelle ist.
  AText := '';
  Result := AView.Active.Active;
  for mIndex := 0 to High(AView.Items) do
  begin
    Result := Result and not (SameText(AView.Items[mIndex].Key, AView.Active.Key) and
      SameText(AView.ForRow(mIndex).Active.Key, AView.Active.Key));
  end;
  if Result then
  begin
    AText := TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.WelcomeIssuesActiveFooter,
      [Trim(AView.Active.Key + ' ' + AView.Active.Title)]);
  end;
end;

class function TAtlasTrackerIssuesText.NotConfiguredFooter(const AView: TAtlasIssuesView): string;
begin
  if AView.Project = '' then
  begin
    Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesNoProject);
  end
  else if FooterIsAssign(AView) then
  begin
    // Weder .atlas noch persönliche Zuordnung: gleich zuordnen lassen (#1261).
    Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesAssign);
  end
  else
  begin
    Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesNotConfigured);
  end;
end;

class function TAtlasTrackerIssuesText.StartFooter(const AView: TAtlasIssuesView): string;
begin
  if Length(AView.Items) = 0 then
  begin
    Result := '';
  end
  else if (AView.Options.Start = TAtlasIssueStart.Remember) or
    ((AView.VcsKind <> TAtlasVcsKind.Git) and (AView.VcsKind <> TAtlasVcsKind.Svn)) then
  begin
    Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesFooterRemember);
  end
  else
  begin
    Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesFooter);
  end;
end;

class function TAtlasTrackerIssuesText.StatusText(const AView: TAtlasIssuesView): string;
var
  mParts: TArray<string>;
begin
  mParts := nil;
  case AView.Status of
    TAtlasIssuesStatus.NotConfigured:
      mParts := nil;
    TAtlasIssuesStatus.Waiting:
      if AView.Querying then
      begin
        mParts := [TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesQuerying)];
      end
      else
      begin
        mParts := [AView.Tracker, TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiNotQueried)];
      end;
    TAtlasIssuesStatus.Failed:
      mParts := [AView.Tracker, ErrorText(AView.Error)];
    TAtlasIssuesStatus.Stale:
      mParts := [AView.Tracker, ErrorText(AView.Error),
        TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsStale,
        [FormatDateTime(cStaleTimeFormat, TTimeZone.Local.ToLocalTime(AView.At), FormatSettings)])];
  else
    if AView.Querying then
    begin
      mParts := [TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesQuerying)];
    end
    else
    begin
      mParts := [EmptyText(AView)];
    end;
  end;
  if AView.Querying and (AView.Status in [TAtlasIssuesStatus.Failed, TAtlasIssuesStatus.Stale]) then
  begin
    mParts := mParts + [TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesQuerying)];
  end;
  Result := JoinParts(mParts);
end;

class function TAtlasTrackerIssuesText.EmptyText(const AView: TAtlasIssuesView): string;
var
  mGroups: Integer;
begin
  Result := '';
  // Ein Hinweis ersetzt den Text nur, wenn keine Quelle eine Liste geliefert hat.
  mGroups := Length(AView.Groups);
  if AView.Together.Active and (mGroups < Length(AView.Together.Origins)) then
  begin
    mGroups := 0;
  end;
  if (Length(AView.Items) = 0) and (mGroups = 0) then
  begin
    Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesEmpty);
    if AView.Together.Active and (AView.Together.Filter.OpenOnly or AView.Together.Filter.MineOnly or
      (AView.Together.Filter.LabelName <> '')) then
    begin
      Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.IssuesTogetherEmpty);
    end;
  end;
end;

class function TAtlasTrackerIssuesText.FilterText(const AView: TAtlasIssuesView): string;
begin
  Result := '';
  if AView.Filter <> '' then
  begin
    Result := TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.WelcomeIssuesFilter, [AView.Filter]);
  end;
end;

class function TAtlasTrackerIssuesText.FooterText(const AView: TAtlasIssuesView): string;
begin
  if AView.Notice <> '' then
  begin
    Result := AView.Notice;
  end
  else if AView.Status = TAtlasIssuesStatus.NotConfigured then
  begin
    Result := NotConfiguredFooter(AView);
  end
  else if not ActiveFooter(AView, Result) then
  begin
    Result := StartFooter(AView);
  end;
end;

class function TAtlasTrackerIssuesText.FooterIsAssign(const AView: TAtlasIssuesView): Boolean;
begin
  Result := (AView.Notice = '') and (AView.Status = TAtlasIssuesStatus.NotConfigured) and (AView.Project <> '') and
    AView.CanAssign;
end;

class function TAtlasTrackerIssuesText.SourceText(const AView: TAtlasIssuesView): string;
begin
  Result := '';
  if (AView.Status <> TAtlasIssuesStatus.NotConfigured) and (AView.QueryText <> '') then
  begin
    Result := JoinParts([AView.Connection, AView.TrackerProject,
      TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.WelcomeIssuesSource, [AView.QueryText])]);
  end;
end;

class function TAtlasTrackerIssuesText.OwnerMark(const AQuery: TAtlasTrackerQuery): string;
const
  cMarks: array[Boolean] of TAtlasQueryMenuTextId = (TAtlasQueryMenuTextId.Shared, TAtlasQueryMenuTextId.Mine);
begin
  Result := '';
  if AQuery.IsSaved then
  begin
    Result := cSeparator + TAtlasQueryMenuStrings.Text(cMarks[AQuery.Mine]);
  end;
end;

class function TAtlasTrackerIssuesText.QueryCaption(const AName: string; ACount: Integer; AExact: Boolean): string;
begin
  if ACount < 0 then
  begin
    Result := AName;
  end
  else if not AExact and (ACount >= cAtlasIssuesMaxItems) then
  begin
    Result := Format(cQueryCaptionMore, [AName, cAtlasIssuesMaxItems], TFormatSettings.Invariant);
  end
  else
  begin
    Result := Format(cQueryCaptionCount, [AName, ACount], TFormatSettings.Invariant);
  end;
end;

class function TAtlasTrackerIssuesText.ShowsQueryPicker(const AView: TAtlasIssuesView): Boolean;
begin
  Result := AView.Picker and (AView.Status <> TAtlasIssuesStatus.NotConfigured) and (AView.QueryIndex >= 0) and
    (AView.QueryIndex <= High(AView.Queries));
end;

class function TAtlasTrackerIssuesText.ErrorText(AError: TAtlasCiFetchError): string;
begin
  case AError of
    TAtlasCiFetchError.Unauthorized:
      Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesUnauthorized);
    TAtlasCiFetchError.NoCredentials:
      Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesNoToken);
    TAtlasCiFetchError.NotFound:
      Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesNotFound);
    TAtlasCiFetchError.Invalid:
      Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesInvalid);
    TAtlasCiFetchError.Timeout:
      Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiTimeout);
    TAtlasCiFetchError.Server:
      Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiServerError);
    TAtlasCiFetchError.UnknownProvider, TAtlasCiFetchError.NotConfigured:
      Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiUnknownProvider);
    TAtlasCiFetchError.None:
      Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiNotQueried);
  else
    Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.WelcomeTestsCiUnreachable);
  end;
end;

class function TAtlasTrackerIssuesText.GroupCaption(const AGroup: TAtlasIssuesGroup): string;
begin
  // Hinweis einer Quelle bei „Alle zusammen“ (#2645): ohne Anzahl.
  Result := AGroup.Caption;
  if AGroup.Total >= 0 then
  begin
    Result := Format(cQueryCaptionCount, [AGroup.Caption, AGroup.Total], TFormatSettings.Invariant);
  end;
end;

class function TAtlasTrackerIssuesText.GroupNote(const AGroup: TAtlasIssuesGroup): string;
begin
  Result := '';
  if AGroup.Querying then
  begin
    Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.IssuesGroupQuerying);
  end
  else if (AGroup.Status = TAtlasIssuesStatus.NotConfigured) or ((AGroup.Status in [TAtlasIssuesStatus.Failed,
    TAtlasIssuesStatus.Stale]) and (AGroup.Error in [TAtlasCiFetchError.NoCredentials,
    TAtlasCiFetchError.Unauthorized])) then
  begin
    Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.IssuesGroupNoAccess);
  end
  else if AGroup.Status in [TAtlasIssuesStatus.Failed, TAtlasIssuesStatus.Stale] then
  begin
    Result := TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.IssuesGroupFailed, [ErrorText(AGroup.Error)]);
  end
  else if AGroup.Status = TAtlasIssuesStatus.Waiting then
  begin
    Result := ErrorText(TAtlasCiFetchError.None);
  end
  else if AGroup.Total = 0 then
  begin
    Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.IssuesGroupEmpty);
  end
  else if AGroup.More > 0 then
  begin
    Result := TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.IssuesGroupMore, [AGroup.More]);
  end;
end;

class function TAtlasTrackerIssuesText.PullRequestText(const APull: TAtlasTrackerPullRequest): string;
begin
  Result := '';
  if APull.Number <= 0 then
  begin
    Exit;
  end;
  Result := cPullRequestPrefix + IntToStr(APull.Number);
  if APull.Draft then
  begin
    Result := Result + TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesDraft);
  end;
  case APull.Checks of
    TAtlasTrackerChecks.Success:
      Result := Result + cSeparator + TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesChecksSuccess);
    TAtlasTrackerChecks.Failure:
      Result := Result + cSeparator + TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesChecksFailure);
    TAtlasTrackerChecks.Pending:
      Result := Result + cSeparator + TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesChecksPending);
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

class function TAtlasTrackerIssuesText.Chips(const AView: TAtlasIssuesView; AIndex: Integer;
  const AFields: TArray<string>): TArray<TAtlasIssuesChip>;
var
  mItem: TAtlasTrackerIssue;
  mOrigin: TAtlasIssuesOrigin;
  mReopen: TAtlasTrackerReopen;
  mField: string;
begin
  Result := nil;
  mItem := AView.Items[AIndex];
  // „Alle zusammen“ (#2645): zuerst die Quelle.
  if AView.Together.OriginOf(AIndex, mOrigin) then
  begin
    AddChip(Result, TAtlasIssuesChipKind.Source, mOrigin.Mark);
  end;
  // Wieder geöffnet (#2127): Marke vor den Feldern.
  if AView.ReopenOf(mItem.Key, mReopen) then
  begin
    AddChip(Result, TAtlasIssuesChipKind.Reopened,
      TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesReopened));
  end;
  if SameText(mItem.Key, AView.Active.Key) then
  begin
    AddChip(Result, TAtlasIssuesChipKind.Active, TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesActive));
  end;
  // Stimmen (#2457); 0 heißt auch „unbekannt“.
  if mItem.Votes > 0 then
  begin
    AddChip(Result, TAtlasIssuesChipKind.Votes, Format(cVotesFormat, [mItem.Votes], TFormatSettings.Invariant));
  end;
  for mField in AFields do
  begin
    AddChip(Result, TAtlasIssuesChipKind.Field, mField);
  end;
end;

class function TAtlasTrackerIssuesText.ChecksColor(AChecks: TAtlasTrackerChecks): TColor;
begin
  case AChecks of
    TAtlasTrackerChecks.Success:
      Result := cGreenColor;
    TAtlasTrackerChecks.Failure:
      Result := cRedColor;
    TAtlasTrackerChecks.Pending:
      Result := cYellowColor;
  else
    Result := cGrayColor;
  end;
end;

class function TAtlasTrackerIssuesText.TileText(const AView: TAtlasIssuesView): string;
var
  mHead: string;
begin
  mHead := AView.Active.Key;
  if mHead = '' then
  begin
    mHead := AView.Tracker;
  end;
  if mHead = '' then
  begin
    mHead := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesTitle);
  end;
  Result := TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.WelcomeIssuesStatusTile, [mHead, AView.OpenCount]);
end;

class function TAtlasTrackerIssuesText.StartHint(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
  const AIssue: TAtlasTrackerIssue): string;
var
  mBranch: string;
begin
  // Im Prüfzustand (#2126) steht dort „Prüfen …“.
  if (ARules <> nil) and ARules.Reviews(AView, AIssue) then
  begin
    Exit(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewHint));
  end;
  mBranch := '';
  if ARules <> nil then
  begin
    mBranch := ARules.StartBranch(AView, AIssue);
  end;
  if mBranch <> '' then
  begin
    Result := TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.WelcomeIssuesHintStart, [mBranch]);
  end
  else
  begin
    Result := TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.WelcomeIssuesHintRemember, [AIssue.Key]);
  end;
end;

class function TAtlasTrackerIssuesText.StartLock(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
  AIndex: Integer): string;
begin
  Result := AView.LocksOf(AIndex).Start;
  if ReviewsRow(ARules, AView, AIndex) then
  begin
    Result := AView.LocksOf(AIndex).Review;
  end;
end;

class function TAtlasTrackerIssuesText.StartText(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
  AIndex: Integer): string;
begin
  Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesStart);
  if ReviewsRow(ARules, AView, AIndex) then
  begin
    Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.TrackerReviewCommand);
  end;
  Result := TAtlasControlLocks.LockedCaption(Result, StartLock(ARules, AView, AIndex));
end;

class function TAtlasTrackerIssuesText.Clickable(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
  const AHit: TAtlasIssuesHit): Boolean;
begin
  case AHit.Kind of
    TAtlasIssuesHitKind.None:
      Result := False;
    TAtlasIssuesHitKind.Row:
      Result := AView.Options.Preview;
    TAtlasIssuesHitKind.Start:
      Result := StartLock(ARules, AView, AHit.Index) = '';
    TAtlasIssuesHitKind.Continue:
      Result := AView.LocksOf(AHit.Index).Resume = '';
  else
    Result := True;
  end;
end;

class function TAtlasTrackerIssuesText.RowHint(const AView: TAtlasIssuesView; AIndex: Integer): string;
var
  mOrigin: TAtlasIssuesOrigin;
begin
  Result := AView.Items[AIndex].Key + ' ' + AView.Items[AIndex].Title;
  if AView.Together.OriginOf(AIndex, mOrigin) then
  begin
    Result := Result + sLineBreak + TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.IssuesTogetherSource,
      [mOrigin.Caption]);
  end;
  if AView.Items[AIndex].Assignee <> '' then
  begin
    Result := Result + sLineBreak + Format(cAssigneeFormat,
      [TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewFieldAssignee), AView.Items[AIndex].Assignee]);
  end;
  if AView.Items[AIndex].Votes > 0 then
  begin
    Result := Result + sLineBreak + TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.WelcomeIssuesVotes,
      [AView.Items[AIndex].Votes]);
  end;
  if AView.IsUnseen(AView.Items[AIndex].Key) then
  begin
    Result := Result + sLineBreak + TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.IssueNotifyUnseenHint);
  end;
end;

class function TAtlasTrackerIssuesText.HintAt(const ARules: IAtlasMyIssuesRules; const AView: TAtlasIssuesView;
  const AHit: TAtlasIssuesHit): string;
var
  mTag: TAtlasIssueTag;
begin
  Result := '';
  case AHit.Kind of
    TAtlasIssuesHitKind.Key:
      if AView.Options.Preview then
      begin
        Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesHintKeyPreview);
      end
      else
      begin
        Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesHintKey);
      end;
    TAtlasIssuesHitKind.PullRequest:
      Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesHintPullRequest);
    TAtlasIssuesHitKind.Start:
      Result := ReasonOr(StartLock(ARules, AView, AHit.Index), StartHint(ARules, AView.ForRow(AHit.Index),
        AView.Items[AHit.Index]));
    TAtlasIssuesHitKind.Row:
      Result := RowHint(AView.ForRow(AHit.Index), AHit.Index);
    TAtlasIssuesHitKind.Assign:
      Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesHintAssign);
    TAtlasIssuesHitKind.Filter:
      Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesHintFilter);
    TAtlasIssuesHitKind.Continue:
      Result := ReasonOr(AView.LocksOf(AHit.Index).Resume,
        TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.WelcomeIssuesContinueHint, [AView.Items[AHit.Index].Key]));
    TAtlasIssuesHitKind.Dismiss:
      Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesReopenedReadHint);
    TAtlasIssuesHitKind.Reason:
      Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesReopenedCommentHint);
    TAtlasIssuesHitKind.Tag:
      if AHit.TagIn(AView, mTag) then
      begin
        Result := TAtlasTagStrings.Fmt(TAtlasTagTextId.FilterHint, [mTag.Name]);
      end;
  else
    Result := '';
  end;
end;

class function TAtlasTrackerIssuesText.TitleText(const AProjectName: string): string;
begin
  if AProjectName = '' then
  begin
    Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesTitle);
  end
  else
  begin
    Result := TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.WelcomeIssuesTitleProject, [AProjectName]);
  end;
end;

class function TAtlasTrackerIssuesText.TitleText(const AProjectName: string; AUnseen: Boolean): string;
begin
  Result := TitleText(AProjectName);
  if AUnseen then
  begin
    Result := cUnseenMark + Result;
  end;
end;

class function TAtlasTrackerIssuesText.NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

class function TAtlasTrackerIssuesText.ReasonText(const AReopen: TAtlasTrackerReopen; ANowUtc: TDateTime): string;
var
  mWho: string;
begin
  if AReopen.Comment <> '' then
  begin
    mWho := AReopen.CommentBy;
    if mWho = '' then
    begin
      mWho := '?';
    end;
    Result := TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.WelcomeIssuesReopenedComment, [mWho,
      TAtlasTrackerTestResultsText.AgoText(AReopen.CommentAt, ANowUtc), AReopen.Comment]);
  end
  else
  begin
    Result := TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.WelcomeIssuesReopenedState, [AReopen.Previous,
      AReopen.State]);
  end;
end;

class function TAtlasTrackerIssuesText.ContinueText(const AReopen: TAtlasTrackerReopen; const ALock: string): string;
begin
  if AReopen.Branch <> '' then
  begin
    Result := TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.WelcomeIssuesContinueOn, [AReopen.Branch]);
  end
  else
  begin
    Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesContinue);
  end;
  Result := TAtlasControlLocks.LockedCaption(Result, ALock);
end;

end.
