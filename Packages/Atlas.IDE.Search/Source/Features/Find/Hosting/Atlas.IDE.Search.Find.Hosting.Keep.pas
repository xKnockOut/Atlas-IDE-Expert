/// <summary>Trefferlisten der Atlas-Suche festhalten, neu suchen, in die Leiste übernehmen und schließen.</summary>
/// <remarks>
/// Trefferlisten festhalten (#2292): „Festhalten“ (Knopf der Suchleiste, keys.searchKeepResults, Befehl
/// Atlas.SearchKeepResults) legt die Liste im Reiter „Atlas-Suche“ als eigene Meldungsgruppe „Atlas Search: …“ ab;
/// neue Suchen schreiben weiter in den Reiter „Atlas-Suche“. Höchstens search.keptResults Listen (0 = aus), die
/// älteste fällt weg. „Festgehaltene Trefferlisten …“ (Befehl Atlas.SearchKeptResults) zeigt ein Menü: je Liste
/// „Neu suchen“ (mit Text, Optionen, Bereich und Masken der Liste; ersetzt nur diese Gruppe), „In die Suchleiste“
/// und „Schließen“, dazu „Alle schließen“. Festgehaltene Listen gelten, solange die Suche läuft; der
/// Destruktor entfernt ihre Gruppen (Regel 3). Verwaltung in FindKeptLists
/// (Atlas.IDE.Search.Find.Providers.KeptLists). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Search.Find.Hosting.Keep;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Hosting.Session,
  Atlas.IDE.Search.Find.Hosting.MessageList,
  Atlas.IDE.Search.Find.Hosting.AcrossFiles,
  Atlas.IDE.Search.Find.Hosting.VcsHistory,
  Atlas.IDE.Search.Find.Hosting.Stepping;

type
  /// <summary>Festgehaltene Trefferlisten und ihr Menü.</summary>
  TAtlasIdeSearchKeep = class
  private type
    {$SCOPEDENUMS ON}
    TKeepAction = (Renew, ToBar, Close, CloseAll);
    {$SCOPEDENUMS OFF}
  private
    FSession: TAtlasIdeSearchSession;
    FMessages: TAtlasIdeSearchMessages;
    FAcross: TAtlasIdeSearchAcrossFiles;
    FHistory: TAtlasIdeSearchVcsHistory;
    FSteps: TAtlasIdeSearchSteps;
    FToBar: TProc<TAtlasSearchQuery>;
    // Besitzer des Menüs; Klicks tragen Aktion (Tag) und Namen der Liste (Hint).
    FMenuOwner: TComponent;
    /// <summary>Klick auf einen Menüeintrag: führt die Aktion (Tag) für die Liste (Hint) aus.</summary>
    procedure ItemClick(Sender: TObject);
    /// <summary>Führt AAction für die Liste AName geschützt aus.</summary>
    procedure Run(AAction: TKeepAction; const AName: string);
    /// <summary>Füllt die festgehaltene Liste AList einer Suche über Dateien mit derselben Suche neu.</summary>
    procedure RenewFiles(const AList: TAtlasSearchList);
    /// <summary>Füllt die festgehaltene Liste AList einer Suche in einer Datei mit deren aktuellem Text neu.</summary>
    procedure RenewFile(const AList: TAtlasSearchList);
  public
    /// <summary>Festgehaltene Listen zu ASession; AToBar öffnet die Suchleiste mit der Suche einer
    /// Liste.</summary>
    constructor Create(ASession: TAtlasIdeSearchSession; AMessages: TAtlasIdeSearchMessages;
      AAcross: TAtlasIdeSearchAcrossFiles; AHistory: TAtlasIdeSearchVcsHistory; ASteps: TAtlasIdeSearchSteps;
      const AToBar: TProc<TAtlasSearchQuery>);
    /// <summary>Entfernt alle festgehaltenen Listen samt Gruppen und das Menü.</summary>
    destructor Destroy; override;
    /// <summary>Festhalten möglich: search.resultsInMessages an und search.keptResults &gt; 0.</summary>
    class function Enabled: Boolean; static;
    /// <summary>Liste im Reiter „Atlas-Suche“ festhalten.</summary>
    procedure KeepCurrent;
    /// <summary>Liste AName mit ihrer Suche neu füllen.</summary>
    procedure Renew(const AName: string);
    /// <summary>Suche der Liste AName in die Suchleiste übernehmen.</summary>
    procedure ToBar(const AName: string);
    /// <summary>Liste AName schließen (Gruppe entfernen).</summary>
    procedure Close(const AName: string);
    /// <summary>Schließt alle festgehaltenen Listen und entfernt ihre Gruppen.</summary>
    procedure CloseAll;
    /// <summary>search.keptResults verkleinert oder Festhalten aus: überzählige bzw. alle Listen schließen.</summary>
    procedure ApplySettings;
    /// <summary>Menü der festgehaltenen Listen an der Maus.</summary>
    procedure ShowMenu;
    /// <summary>Name einer neuen Liste für den Suchtext AText: „Atlas Search: AText“, lange Texte gekürzt.</summary>
    class function BaseName(const AText: string): string; static;
  end;

implementation

uses
  Vcl.Menus,
  Vcl.Controls,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Search.Find.Hosting.Settings,
  Atlas.IDE.Search.Find.Hosting.FileSearch,
  Atlas.IDE.Search.Find.Hosting.Texts,
  Atlas.IDE.Search.Find.Hosting.Services,
  Atlas.IDE.Search.Find.Hosting.Editor;

const
  // Längster Suchtext im Namen einer Liste; der Reiter soll lesbar bleiben.
  cMaxNameText = 40;

/// <summary>Menüeintrag mit Aktion und Name der Liste; AParent nimmt ihn auf.</summary>
function AddItem(AParent: TMenuItem; const ACaption: string; AAction: Integer; const AName: string;
  const AClick: TNotifyEvent): TMenuItem;
begin
  Result := TMenuItem.Create(AParent);
  Result.Caption := ACaption;
  Result.Tag := AAction;
  Result.Hint := AName;
  Result.OnClick := AClick;
  AParent.Add(Result);
end;

{ TAtlasIdeSearchKeep }

constructor TAtlasIdeSearchKeep.Create(ASession: TAtlasIdeSearchSession; AMessages: TAtlasIdeSearchMessages;
  AAcross: TAtlasIdeSearchAcrossFiles; AHistory: TAtlasIdeSearchVcsHistory; ASteps: TAtlasIdeSearchSteps;
  const AToBar: TProc<TAtlasSearchQuery>);
begin
  inherited Create;
  FSession := ASession;
  FMessages := AMessages;
  FAcross := AAcross;
  FHistory := AHistory;
  FSteps := ASteps;
  FToBar := AToBar;
end;

destructor TAtlasIdeSearchKeep.Destroy;
begin
  CloseAll;
  FreeAndNil(FMenuOwner);
  inherited Destroy;
end;

procedure TAtlasIdeSearchKeep.ItemClick(Sender: TObject);
var
  mItem: TMenuItem;
begin
  if not (Sender is TMenuItem) then
  begin
    Exit;
  end;
  mItem := TMenuItem(Sender);
  Run(TKeepAction(mItem.Tag), mItem.Hint);
end;

class function TAtlasIdeSearchKeep.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.SearchResultsInMessages and (TAtlasSettings.Current.SearchKeptResults > 0);
end;

class function TAtlasIdeSearchKeep.BaseName(const AText: string): string;
var
  mText: string;
begin
  mText := Trim(AText);
  if Length(mText) > cMaxNameText then
  begin
    mText := Copy(mText, 1, cMaxNameText - 1) + '…';
  end;
  Result := TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchKeptName,
    [TAtlasFindStrings.Text(TAtlasFindTextId.SearchGroup), mText]);
end;

procedure TAtlasIdeSearchKeep.KeepCurrent;
var
  mKept: TAtlasSearchList;
  mDropped: TArray<string>;
  mName: string;
begin
  if FindKeptLists = nil then
  begin
    Exit;
  end;
  if not Enabled then
  begin
    FSession.Tell(TAtlasFindStrings.Text(TAtlasFindTextId.SearchKeepOff));
    Exit;
  end;
  if not FindKeptLists.Keep(BaseName(FindKeptLists.Current.Query.Text), TAtlasSettings.Current.SearchKeptResults,
    mKept, mDropped) then
  begin
    FSession.Tell(TAtlasFindStrings.Text(TAtlasFindTextId.SearchKeepNothing));
    Exit;
  end;
  for mName in mDropped do
  begin
    FMessages.RemoveGroup(mName);
  end;
  FMessages.WriteList(mKept.Name, mKept.Lines);
  FSession.Tell(TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchKept, [mKept.Name]));
end;

procedure TAtlasIdeSearchKeep.RenewFiles(const AList: TAtlasSearchList);
var
  mName: string;
begin
  mName := AList.Name;
  // Die Suche über Dateien läuft einzeln: Die der Leiste gilt danach nicht mehr (F3 beginnt sie neu).
  FAcross.Drop;
  FMessages.Into(mName,
    procedure
    begin
      FMessages.Start(TAtlasIdeSearchAcrossFiles.FilesTitle(AList.Query));
    end);
  if FAcross.Search.Start(TAtlasIdeFileSearch.FilesOf(AList.Query.Scope), '', AList.Query,
    procedure(AHits: TAtlasFileHits)
    begin
      FMessages.Into(mName,
        procedure
        begin
          FAcross.ListHits(AHits);
        end);
    end,
    procedure(ASummary: TAtlasFileSearchSummary)
    begin
      FMessages.Into(mName,
        procedure
        begin
          FAcross.ListSummary(ASummary);
        end);
    end) then
  begin
    Exit;
  end;
  FMessages.Into(mName,
    procedure
    begin
      FMessages.AddTitle(TAtlasFindStrings.Text(TAtlasFindTextId.SearchNoFiles));
    end);
end;

procedure TAtlasIdeSearchKeep.RenewFile(const AList: TAtlasSearchList);
var
  mText: string;
begin
  mText := FindCurrentText(AList.Query.FileName);
  FMessages.Into(AList.Name,
    procedure
    begin
      FSteps.ListText(AList.Query.FileName, mText, AList.Query, TAtlasIdeSearchEditor.TabWidth);
    end);
end;

procedure TAtlasIdeSearchKeep.Renew(const AName: string);
var
  mList: TAtlasSearchList;
begin
  if (FindKeptLists = nil) or not FindKeptLists.Find(AName, mList) then
  begin
    Exit;
  end;
  if FindLogic.SpansFiles(mList.Query.Scope) then
  begin
    RenewFiles(mList);
  end
  else if FindVcsHistory.IsHistory(mList.Query.Scope) then
  begin
    if not TAtlasFindSettings.Current.SearchHistoryVcs then
    begin
      FSession.Tell(TAtlasFindStrings.Text(TAtlasFindTextId.HistoryOff));
      Exit;
    end;
    FHistory.Renew(mList);
  end
  else
  begin
    RenewFile(mList);
  end;
end;

procedure TAtlasIdeSearchKeep.ToBar(const AName: string);
var
  mList: TAtlasSearchList;
begin
  if (FindKeptLists <> nil) and FindKeptLists.Find(AName, mList) and Assigned(FToBar) then
  begin
    FToBar(mList.Query);
  end;
end;

procedure TAtlasIdeSearchKeep.Close(const AName: string);
begin
  if (FindKeptLists <> nil) and FindKeptLists.Remove(AName) then
  begin
    FMessages.RemoveGroup(AName);
  end;
end;

procedure TAtlasIdeSearchKeep.CloseAll;
var
  mName: string;
begin
  if FindKeptLists = nil then
  begin
    Exit;
  end;
  for mName in FindKeptLists.Clear do
  begin
    FMessages.RemoveGroup(mName);
  end;
end;

procedure TAtlasIdeSearchKeep.ApplySettings;
var
  mName: string;
begin
  if FindKeptLists = nil then
  begin
    Exit;
  end;
  if not Enabled then
  begin
    CloseAll;
    Exit;
  end;
  for mName in FindKeptLists.Trim(TAtlasSettings.Current.SearchKeptResults) do
  begin
    FMessages.RemoveGroup(mName);
  end;
end;

procedure TAtlasIdeSearchKeep.Run(AAction: TKeepAction; const AName: string);
begin
  TAtlasGuard.Run(TAtlasFeature.Search,
    procedure
    begin
      case AAction of
        TKeepAction.Renew:
          Renew(AName);
        TKeepAction.ToBar:
          ToBar(AName);
        TKeepAction.Close:
          Close(AName);
        TKeepAction.CloseAll:
          CloseAll;
      end;
    end);
end;

procedure TAtlasIdeSearchKeep.ShowMenu;
var
  mMenu: TPopupMenu;
  mLists: TArray<TAtlasSearchList>;
  mIndex: Integer;
  mItem: TMenuItem;
  mName: string;
begin
  if FindKeptLists = nil then
  begin
    Exit;
  end;
  mLists := FindKeptLists.Lists;
  if Length(mLists) = 0 then
  begin
    FSession.Tell(TAtlasFindStrings.Text(TAtlasFindTextId.SearchKeptNone));
    Exit;
  end;
  if FMenuOwner = nil then
  begin
    FMenuOwner := TComponent.Create(nil);
  end;
  // Jedes Mal neu: Die Listen ändern sich zwischen zwei Aufrufen.
  while FMenuOwner.ComponentCount > 0 do
  begin
    FMenuOwner.Components[0].Free;
  end;
  mMenu := TPopupMenu.Create(FMenuOwner);
  // Neueste zuerst.
  for mIndex := High(mLists) downto 0 do
  begin
    mName := mLists[mIndex].Name;
    mItem := TMenuItem.Create(mMenu);
    // Der Name enthält den Suchtext: Ein „&“ darin ist keine Zugriffstaste.
    mItem.Caption := mName.Replace('&', '&&');
    mMenu.Items.Add(mItem);
    AddItem(mItem, TAtlasFindStrings.Text(TAtlasFindTextId.SearchKeptRenew), Ord(TKeepAction.Renew), mName,
      ItemClick);
    AddItem(mItem, TAtlasFindStrings.Text(TAtlasFindTextId.SearchKeptToBar), Ord(TKeepAction.ToBar), mName,
      ItemClick);
    AddItem(mItem, TAtlasFindStrings.Text(TAtlasFindTextId.SearchKeptClose), Ord(TKeepAction.Close), mName,
      ItemClick);
  end;
  AddItem(mMenu.Items, '-', -1, '', nil);
  AddItem(mMenu.Items, TAtlasFindStrings.Text(TAtlasFindTextId.SearchKeptCloseAll), Ord(TKeepAction.CloseAll), '',
    ItemClick);
  mMenu.Popup(Mouse.CursorPos.X, Mouse.CursorPos.Y);
end;

end.
