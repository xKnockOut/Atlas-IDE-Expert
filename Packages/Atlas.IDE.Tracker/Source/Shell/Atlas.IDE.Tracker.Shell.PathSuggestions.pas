/// <summary>Arbeitskopien einer Zeile von issues.projects in der IDE prüfen und vorschlagen.</summary>
/// <remarks>
/// Arbeitskopien einer Zeile von issues.projects prüfen (#1926, „Prüfen“) und
/// vorschlagen (#1929, „Vorschlagen …“) in der IDE.
/// - Check: je Ordner Art und Branch im Hintergrund (TAtlasIdeVcs.Run).
/// - Suggest: Dialog TAtlasTrackerSuggestDialog, Suche im Hintergrund.
/// Prüfen und Suchen übernimmt das Feature (IAtlasTrackerPathSuggestions); von
/// hier kommen Hintergrundthread, Versionsverwaltung, Dialog, Texte und die
/// zuletzt geöffneten Projekte der IDE (Registry &lt;Basis&gt;\Closed Projects, im
/// Hauptthread gelesen).</remarks>
unit Atlas.IDE.Tracker.Shell.PathSuggestions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Projects;

type
  TAtlasIdeTrackerPathSuggestions = class
  public const
    /// <summary>Zeitlimit je Abfrage der Versionsverwaltung.</summary>
    cVcsTimeoutMs = 5000;
    /// <summary>Höchstens so viele zuletzt geöffnete Projekte prüfen.</summary>
    cMaxRecent = 30;
  public
    /// <summary>„Prüfen“: ADone (Hauptthread) bekommt je Ordner eine Zeile „Ordner: Art, Branch“.</summary>
    class procedure Check(const AFolders: TArray<string>; const ADone: TProc<TArray<string>>); static;
    /// <summary>„Vorschlagen …“ für AMapping; Ergebnis wie TAtlasTrackerPathsSuggestEvent.</summary>
    class function Suggest(const AMapping: TAtlasTrackerProjectMapping; out APaths: TArray<string>): Boolean;
      static;
  end;

implementation

uses
  System.Classes,
  System.Win.Registry,
  Winapi.Windows,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Tracker.Issues.Hosting.SuggestDialog,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Paths,
  Atlas.IDE.Tracker.Issues.Providers.PathSuggestions;

const
  cClosedProjects = '\Closed Projects';

type
  TFound = TArray<TAtlasTrackerPathSuggestion>;

/// <summary>Regeln der Vorschläge; ohne eigenen Zustand, daher auch im Hintergrund.</summary>
function Suggestions: IAtlasTrackerPathSuggestions;
begin
  Result := TAtlasTrackerPathSuggester.Create;
end;

/// <summary>Versionsverwaltung eines Ordners mit dem Zeitlimit cVcsTimeoutMs (nur im Hintergrund).</summary>
function VcsLookup: TAtlasTrackerVcsLookup;
begin
  Result :=
    function(const AFolder: string): IAtlasVersionControl
    begin
      Result := TAtlasIdeVcs.ForFolder(AFolder, TAtlasIdeTrackerPathSuggestions.cVcsTimeoutMs);
    end;
end;

/// <summary>Zeile „Ordner: Art, Branch“ für „Prüfen“.</summary>
function CheckLine(const AState: TAtlasTrackerPathState): string;
begin
  if AState.Kind = TAtlasVcsKind.None then
  begin
    Exit(TAtlasIssueStrings.Fmt(TAtlasIssueTextId.SettingsIssuesPathsNone, [AState.Folder]));
  end;
  Result := TAtlasIssueStrings.Fmt(TAtlasIssueTextId.SettingsIssuesPathsFound,
    [AState.Folder, AtlasVcsKindName(AState.Kind), AState.Branch]);
end;

/// <summary>Liste „Wieder öffnen“ der IDE (Hauptthread), höchstens cMaxRecent.</summary>
function RecentProjects: TArray<string>;
var
  mServices: IOTAServices;
  mRegistry: TRegistry;
  mNames: TStringList;
  mName, mProject: string;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    Exit;
  end;
  mRegistry := TRegistry.Create(KEY_READ);
  mNames := TStringList.Create;
  try
    mRegistry.RootKey := HKEY_CURRENT_USER;
    if not mRegistry.OpenKeyReadOnly(mServices.GetBaseRegistryKey + cClosedProjects) then
    begin
      Exit;
    end;
    mRegistry.GetValueNames(mNames);
    for mName in mNames do
    begin
      mProject := '';
      if mRegistry.GetDataType(mName) in [rdString, rdExpandString] then
      begin
        mProject := Suggestions.RecentProjectOf(mRegistry.ReadString(mName));
      end;
      if (mProject <> '') and (Length(Result) < TAtlasIdeTrackerPathSuggestions.cMaxRecent) then
      begin
        Result := Result + [mProject];
      end;
    end;
  finally
    mNames.Free;
    mRegistry.Free;
  end;
end;

{ TAtlasIdeTrackerPathSuggestions }

class procedure TAtlasIdeTrackerPathSuggestions.Check(const AFolders: TArray<string>;
  const ADone: TProc<TArray<string>>);
var
  mFolders, mLines: TArray<string>;
  mMissing: string;
begin
  mFolders := Copy(AFolders);
  mLines := nil;
  if not TAtlasIdeVcs.Run(
    procedure
    var
      mFolder: string;
    begin
      for mFolder in mFolders do
      begin
        mLines := mLines + [CheckLine(Suggestions.Check(mFolder, VcsLookup()))];
      end;
    end,
    procedure
    begin
      ADone(mLines);
    end) then
  begin
    // Ohne Versionsverwaltung: jeder Ordner ohne Arbeitskopie.
    for mMissing in mFolders do
    begin
      mLines := mLines + [TAtlasIssueStrings.Fmt(TAtlasIssueTextId.SettingsIssuesPathsNone, [mMissing])];
    end;
    ADone(mLines);
  end;
end;

class function TAtlasIdeTrackerPathSuggestions.Suggest(const AMapping: TAtlasTrackerProjectMapping;
  out APaths: TArray<string>): Boolean;
var
  mMapping: TAtlasTrackerProjectMapping;
  mRecent: TArray<string>;
  mTitle: string;
begin
  mMapping := AMapping;
  mRecent := nil;
  if Suggestions.IsOwnerRepo(AMapping.Project) then
  begin
    mRecent := RecentProjects;
  end;
  mTitle := AMapping.Connection;
  if AMapping.Project <> '' then
  begin
    mTitle := mTitle + ' · ' + AMapping.Project;
  end;
  Result := TAtlasTrackerSuggestDialog.Execute(mTitle,
    procedure(const AFill: TAtlasTrackerSuggestFill)
    var
      mFound: TFound;
    begin
      mFound := nil;
      if not TAtlasIdeVcs.Run(
        procedure
        begin
          try
            Suggestions.Search(mMapping, mRecent, VcsLookup(), mFound);
          except
            // Unlesbare Datei oder Registry: zeigen, was bis dahin gefunden wurde.
            on E: Exception do
            begin
              TAtlasGuard.Report(TAtlasFeature.Tracker, E);
            end;
          end;
        end,
        procedure
        begin
          AFill(mFound);
        end) then
      begin
        AFill(nil);
      end;
    end, APaths) <> TAtlasTrackerSuggestAnswer.Cancel;
end;

end.
