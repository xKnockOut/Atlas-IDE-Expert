/// <summary>Welche Abfragen „Meine Issues“ für ein Projekt kennt und welche gilt.</summary>
/// <remarks>
/// Zu den eigenen Abfragen aus issues.queries (#1262) kommen die im Tracker
/// gespeicherten Suchen (#2439, issues.savedQueries); ohne Klappliste gilt
/// immer die erste eigene. Der zusätzliche Filter (#2438) grenzt die gewählte
/// Abfrage ein, bis die IDE endet, und gehört zu einem Projekt und dem Server,
/// für den er geschrieben ist.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.QueryChoice;

interface

uses
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.SavedQueryBook,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  /// <summary>Abfragen eines Projekts, ihre Wahl und der zusätzliche Filter.</summary>
  TAtlasQueryChoice = class
  private
    /// <summary>Gespeicherte Suchen je Verbindung.</summary>
    FSaved: TAtlasSavedQueryBook;
    /// <summary>Projekt, für das FExtra gilt.</summary>
    FExtraProject: string;
    /// <summary>Anbieter und Server, für die FExtra gilt; '' bis zur ersten Abfrage damit.</summary>
    FExtraPlace: string;
    /// <summary>Zusätzlicher Filter in der Suchsprache des Trackers; '' ohne.</summary>
    FExtra: string;
  public
    /// <summary>Gespeicherte Suchen liegen in AFolder. AFiles: Dateizugriff.</summary>
    constructor Create(const AFolder: string; const AFiles: IAtlasTrackerFiles);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Eigene Abfragen aus ASettings, die zu ATarget der Verbindung AConnection passen; ohne passende
    /// „Mir zugewiesen“.</summary>
    class function OwnQueries(const ASettings: TAtlasTrackerIssuesValues; const ATarget: TAtlasTrackerTarget;
      const AConnection: string): TArray<TAtlasTrackerQuery>; static;
    /// <summary>Ergänzt AQueries um die gespeicherten Suchen von ATarget und trägt in ATarget die gemerkte Abfrage
    /// ASelected ein, sonst die erste. Liefert deren Stelle; -1 ohne Abfragen.</summary>
    function Choose(const ASettings: TAtlasPluginSettings; const ASelected: string; var ATarget: TAtlasTrackerTarget;
      var AQueries: TArray<TAtlasTrackerQuery>): Integer;
    /// <summary>Die gewählte Abfrage von AProject zusätzlich auf AText eingrenzen; '' hebt es auf. Ein Filter für
    /// ein anderes Projekt entfällt.</summary>
    procedure Narrow(const AProject, AText: string);
    /// <summary>Zusätzlicher Filter für AProject; '' ohne.</summary>
    function ExtraOf(const AProject: string): string;
    /// <summary>Suchtext von ATarget, eingegrenzt durch den Filter von AProject. Liegt ATarget bei einem anderen Server
    /// als zuletzt, entfällt der Filter: Er ist in der Sprache des vorigen Trackers geschrieben.</summary>
    function Narrowed(const AProject: string; const AProvider: IAtlasTrackerProvider;
      const ATarget: TAtlasTrackerTarget): string;
    /// <summary>Gespeicherte Suchen je Verbindung.</summary>
    property Saved: TAtlasSavedQueryBook read FSaved;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.Connections,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesPlan,
  Atlas.IDE.Tracker.Issues.Internals.Queries,
  Atlas.IDE.Tracker.Issues.Internals.QueryNarrowing,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

{ TAtlasQueryChoice }

constructor TAtlasQueryChoice.Create(const AFolder: string; const AFiles: IAtlasTrackerFiles);
begin
  inherited Create;
  FSaved := TAtlasSavedQueryBook.Create(AFolder, AFiles);
end;

destructor TAtlasQueryChoice.Destroy;
begin
  FSaved.Free;
  inherited;
end;

class function TAtlasQueryChoice.OwnQueries(const ASettings: TAtlasTrackerIssuesValues;
  const ATarget: TAtlasTrackerTarget; const AConnection: string): TArray<TAtlasTrackerQuery>;
begin
  Result := TAtlasTrackerQueries.Available(TAtlasTrackerQueries.Read(ASettings.IssuesQueries), ATarget, AConnection,
    TAtlasTrackerConnections.Read(ASettings.IssuesConnections),
    TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.WelcomeIssuesQueryDefault));
end;

function TAtlasQueryChoice.Choose(const ASettings: TAtlasPluginSettings; const ASelected: string;
  var ATarget: TAtlasTrackerTarget; var AQueries: TArray<TAtlasTrackerQuery>): Integer;
var
  mIssues: TAtlasTrackerIssuesValues;
begin
  mIssues := TAtlasTrackerIssuesSettings.From(ASettings);
  // Ohne Klappliste gäbe es keine Stelle, an der eine gespeicherte Suche zu wählen ist.
  if mIssues.IssuesSavedQueries and mIssues.IssuesQueryPicker then
  begin
    AQueries := TAtlasTrackerQueries.WithSaved(AQueries, FSaved.QueriesOf(ATarget), ATarget);
  end;
  Result := TAtlasTrackerQueries.Choose(AQueries, ASelected, mIssues.IssuesQueryPicker);
  ATarget.Query := '';
  if Result >= 0 then
  begin
    ATarget.Query := AQueries[Result].Query;
  end;
end;

procedure TAtlasQueryChoice.Narrow(const AProject, AText: string);
begin
  FExtraProject := AProject;
  FExtraPlace := '';
  FExtra := Trim(AText);
end;

function TAtlasQueryChoice.ExtraOf(const AProject: string): string;
begin
  Result := '';
  if (FExtra <> '') and TAtlasMyIssuesPlan.SameProject(FExtraProject, AProject) then
  begin
    Result := FExtra;
  end;
end;

function TAtlasQueryChoice.Narrowed(const AProject: string; const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): string;
var
  mPlace: string;
begin
  if ExtraOf(AProject) <> '' then
  begin
    mPlace := LowerCase(ATarget.Provider + '|' + ATarget.Server);
    if (FExtraPlace <> '') and (FExtraPlace <> mPlace) then
    begin
      FExtra := '';
    end;
    FExtraPlace := mPlace;
  end;
  Result := TAtlasQueryNarrowing.Narrowed(AProvider, ATarget, ExtraOf(AProject));
end;

end.
