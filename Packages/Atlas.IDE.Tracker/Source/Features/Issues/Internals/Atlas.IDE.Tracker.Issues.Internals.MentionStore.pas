/// <summary>Zwischenspeicher der offenen Issues für die Nennungen im Code, eine Datei je Tracker.</summary>
/// <remarks>
/// %LOCALAPPDATA%\Atlas\issue-mentions\&lt;Tracker&gt;.json (#2139), damit Leiste und
/// Marken nach dem Start der IDE ohne Abruf da sind:
///   {"version": 1, "fetched": "…", "comments": false,
///    "issues": [{"key": "#2139", "title": "…", "names": "…"}]}
/// names ist der Auszug aus Atlas.IDE.Tracker.Issues.Internals.Mentions (nur Namen, je
/// Zeile einer), nie der Text des Issues. Ein eigener Ordner, weil der
/// Zwischenspeicher der Vorschau (Atlas.IDE.Tracker.Issues.Internals.IssueCache) in seinem
/// fremde Dateien aufräumt. Der Dateiname ist sein Prüfwert aus Server und
/// Projekt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.MentionStore;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  /// <summary>Offene Issues eines Trackers mit dem Zeitpunkt ihres Abrufs.</summary>
  TAtlasOpenIssues = record
  public const
    /// <summary>Nach so vielen Minuten wird neu geholt.</summary>
    cMaxAgeMinutes = 60;
  public
    /// <summary>Zeitpunkt des Abrufs (UTC); 0 = noch keiner.</summary>
    Fetched: TDateTime;
    /// <summary>Kommentare wurden mitgelesen.</summary>
    Comments: Boolean;
    /// <summary>Auszüge der Issues in der Reihenfolge des Trackers.</summary>
    Issues: TArray<TAtlasIssueText>;
    /// <summary>Noch nichts geholt.</summary>
    class function Empty: TAtlasOpenIssues; static;
    /// <summary>Neu holen: nie geholt, älter als cMaxAgeMinutes, aus der Zukunft (Uhr gestellt) oder ohne die mit
    /// AComments verlangten Kommentare.</summary>
    function Due(ANowUtc: TDateTime; AComments: Boolean): Boolean;
  end;

  /// <summary>Liest und schreibt die Dateien; je Aufruf ein Zugriff auf die Platte.</summary>
  TAtlasMentionStore = class
  public const
    /// <summary>Format der Datei.</summary>
    cVersion = 1;
  strict private
    /// <summary>Ordner der Dateien; '' = nichts merken.</summary>
    FFolder: string;
    /// <summary>Dateizugriff.</summary>
    FFiles: IAtlasTrackerFiles;
    /// <summary>Datei für ATarget; '' ohne Ordner oder Server.</summary>
    function FileOf(const ATarget: TAtlasTrackerTarget): string;
  public
    /// <summary>Speicher im Ordner AFolder; '' = nichts merken. AFiles: Dateizugriff.</summary>
    constructor Create(const AFolder: string; const AFiles: IAtlasTrackerFiles);
    /// <summary>Letzter Stand zu ATarget; leer ohne lesbare Datei.</summary>
    function Load(const ATarget: TAtlasTrackerTarget): TAtlasOpenIssues;
    /// <summary>Merkt AIssues für ATarget; scheitert das Schreiben, bleibt der alte Stand.</summary>
    procedure Save(const ATarget: TAtlasTrackerTarget; const AIssues: TAtlasOpenIssues);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.DateUtils,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Internals.Files,
  Atlas.IDE.Tracker.Issues.Internals.IssueCache;

{ TAtlasOpenIssues }

class function TAtlasOpenIssues.Empty: TAtlasOpenIssues;
begin
  Result.Fetched := 0;
  Result.Comments := False;
  Result.Issues := nil;
end;

function TAtlasOpenIssues.Due(ANowUtc: TDateTime; AComments: Boolean): Boolean;
begin
  Result := (Fetched <= 0) or (AComments and not Comments) or (Fetched > ANowUtc) or
    (MinutesBetween(ANowUtc, Fetched) >= cMaxAgeMinutes);
end;

{ TAtlasMentionStore }

constructor TAtlasMentionStore.Create(const AFolder: string; const AFiles: IAtlasTrackerFiles);
begin
  inherited Create;
  FFiles := AFiles;
  FFolder := AFolder;
end;

function TAtlasMentionStore.FileOf(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if (FFolder <> '') and (ATarget.Server <> '') then
  begin
    Result := TAtlasTrackerFiles.Join(FFolder, TAtlasTrackerIssueCache.TrackerId(ATarget) + '.json');
  end;
end;

function TAtlasMentionStore.Load(const ATarget: TAtlasTrackerTarget): TAtlasOpenIssues;
var
  mFile, mText: string;
  mRoot, mItem: TJSONObject;
begin
  Result := TAtlasOpenIssues.Empty;
  mFile := FileOf(ATarget);
  if (mFile = '') or not FFiles.ReadText(mFile, mText) then
  begin
    Exit;
  end;
  mRoot := TJsonRead.ParseObject(mText);
  try
    if (mRoot = nil) or (TJsonRead.Int(mRoot, 'version') <> cVersion) then
    begin
      Exit;
    end;
    Result.Fetched := TJsonRead.IsoTime(mRoot, 'fetched', True);
    Result.Comments := TJsonRead.Flag(mRoot, 'comments');
    for mItem in TJsonRead.Objects(mRoot, 'issues') do
    begin
      Result.Issues := Result.Issues + [TAtlasIssueText.Create(TJsonRead.Text(mItem, 'key'),
        TJsonRead.Text(mItem, 'title'), TJsonRead.Text(mItem, 'names'))];
    end;
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasMentionStore.Save(const ATarget: TAtlasTrackerTarget; const AIssues: TAtlasOpenIssues);
var
  mFile: string;
  mRoot, mItem: TJSONObject;
  mItems: TJSONArray;
  mIssue: TAtlasIssueText;
begin
  mFile := FileOf(ATarget);
  if mFile = '' then
  begin
    Exit;
  end;
  mRoot := TJSONObject.Create;
  mRoot.AddPair('version', TJSONNumber.Create(cVersion));
  mRoot.AddPair('fetched', TJsonBuild.IsoTime(AIssues.Fetched));
  mRoot.AddPair('comments', TJSONBool.Create(AIssues.Comments));
  mItems := TJSONArray.Create;
  mRoot.AddPair('issues', mItems);
  for mIssue in AIssues.Issues do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('key', mIssue.Key);
    mItem.AddPair('title', mIssue.Title);
    mItem.AddPair('names', mIssue.Body);
    mItems.AddElement(mItem);
  end;
  // Kein Platz, keine Rechte: Dann holt der nächste Start neu.
  FFiles.ReplaceText(mFile, TJsonBuild.TextAndFree(mRoot));
end;

end.
