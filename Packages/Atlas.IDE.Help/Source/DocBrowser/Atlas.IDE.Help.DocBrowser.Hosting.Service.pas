unit Atlas.IDE.Help.DocBrowser.Hosting.Service;

// Fenster „Atlas-Doku“ (#2430) in der IDE:
// - ShowWindow zeigt das Fenster (Ansicht › Atlas › Atlas-Doku, Befehlspalette Atlas.DocBrowser) und lädt beim ersten
//   Öffnen den Baum (atlas/docTree); ShowHere zeigt dazu die Seite zur Stelle im Editor („In Atlas-Doku zeigen“).
// - Auswahl im Baum, Verweise der Doku, Treffer der Suche (atlas/docSearch) und Zurück/Vor laden die Seite
//   (atlas/docPage) und zeigen sie rechts; Aufklappen lädt die Seite der Unit bzw. des Typs für die Kinder.
//   Ein Verweis ohne Seite (fremder Typ) springt zur Quelle.
// - „Zur Quelle“ und Doppelklick springen zur Deklaration; „Doku anlegen“ fügt das Gerüst nach /// ein, das der
//   Server zur undokumentierten Deklaration liefert; „Im Browser öffnen“ startet die Webseiten (atlas/docServe) und
//   öffnet die Seite dort.
// - „Mit Editor verknüpfen“ (help.docBrowser.linkWithEditor) folgt der Schreibmarke; nach dem Speichern einer Datei
//   lädt das Fenster Baum und Seite neu.
// - help.docBrowser aus schließt das Fenster; help.docBrowser.visibility filtert die Mitglieder.
// Den Server, die Schreibmarke und das Einfügen erreicht der Dienst über die Dienste der Shell (Install); Antworten
// kommen im Hauptthread und nur, solange das Modul angemeldet ist. Nur im Hauptthread.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Files.Contract,
  Atlas.IDE.Help.DocBrowser.Contract;

type
  /// <summary>Anfrage an den laufenden Server; ADone bekommt die Antwort ('' bei Fehler) im Hauptthread, nur
  /// solange das Modul angemeldet ist. False = nicht gestartet (kein Server).</summary>
  TAtlasDocBrowserRequest = reference to function(const AMethod, AParamsJson: string;
    const ADone: TProc<string>): Boolean;
  /// <summary>Fügt ALines vor Zeile ALine (1-basiert) der Datei AFileName ein; AError sagt, warum nicht.</summary>
  TAtlasDocBrowserInsert = reference to function(const AFileName: string; ALine: Integer;
    const ALines: TArray<string>; out AError: string): Boolean;

  /// <summary>Was die Shell hereinreicht.</summary>
  TAtlasDocBrowserServices = record
    Request: TAtlasDocBrowserRequest;
    Protocol: IAtlasDocBrowserProtocol;
    /// <summary>Schreibmarke des oberen Editors.</summary>
    Caret: TFunc<TAtlasActiveEditorPos>;
    Insert: TAtlasDocBrowserInsert;
  end;

  TAtlasIdeDocBrowser = class
  private class var
    FState: TObject;
    /// <summary>Zählt Install hoch; Antworten eines früheren Diensts fallen weg.</summary>
    FGeneration: Integer;
  public
    class procedure Install(const AServices: TAtlasDocBrowserServices); static;
    class procedure Uninstall; static;
    /// <summary>Fenster zeigen; nichts, solange help.docBrowser aus ist.</summary>
    class procedure ShowWindow; static;
    /// <summary>Fenster zeigen und die Seite zur Schreibmarke wählen.</summary>
    class procedure ShowHere; static;
    class procedure ApplySettings; static;
    class procedure ThemeChanged; static;
    /// <summary>Gespeichert: Baum und Seite neu laden, solange das Fenster offen ist.</summary>
    class procedure FileSaved(const AFileName: string); static;
    class function Enabled: Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.Classes,
  Vcl.ExtCtrls,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Help.DocBrowser.Hosting.Texts,
  Atlas.IDE.Help.DocBrowser.Hosting.History,
  Atlas.IDE.Help.DocBrowser.Hosting.Outline,
  Atlas.IDE.Help.DocBrowser.Hosting.Sheet,
  Atlas.IDE.Help.DocBrowser.Hosting.Frame,
  Atlas.IDE.Help.DocBrowser.Hosting.Window;

const
  /// <summary>Höchstzahl der Treffer einer Suche.</summary>
  cSearchLimit = 100;
  /// <summary>Abstand, in dem „Mit Editor verknüpfen“ die Schreibmarke liest.</summary>
  cLinkPollMs = 400;

type
{$SCOPEDENUMS ON}
  /// <summary>Was nach dem Laden einer Seite geschieht: zeigen, Knoten aufklappen, nur Kinder füllen.</summary>
  TPageUse = (Show, Expand, Silent);
{$SCOPEDENUMS OFF}

  TDocBrowserState = class
  private
    FServices: TAtlasDocBrowserServices;
    FGeneration: Integer;
    FHistory: TAtlasDocHistory;
    FOutline: TAtlasDocOutline;
    FHasTree: Boolean;
    FTreePending: Boolean;
    /// <summary>Gezeigte Seite.</summary>
    FPage: TAtlasDocPage;
    FHasPage: Boolean;
    /// <summary>Nummer der letzten Seitenanfrage zum Zeigen; ältere Antworten zeigen nichts.</summary>
    FShowRequest: Integer;
    FSearchRequest: Integer;
    FLinkTimer: TTimer;
    FLinkFile: string;
    FLinkLine: Integer;
    function Frame: TAtlasDocBrowserFrame;
    function Visibility: string;
    function Current: Boolean;
    procedure Wire(AFrame: TAtlasDocBrowserFrame);
    procedure Unwire;
    procedure Ask(const AMethod, AParams: string; const ADone: TProc<string>);
    function TreeAnswer: TProc<string>;
    function PageAnswer(const AAddress: TAtlasDocAddress; AUse: TPageUse; ARequest: Integer;
      const AFallback: TAtlasDocTarget): TProc<string>;
    function SearchAnswer(ARequest: Integer; const AQuery: string): TProc<string>;
    function ServeAnswer(const AAddress: TAtlasDocAddress): TProc<string>;
    procedure LoadPage(const AAddress: TAtlasDocAddress; AUse: TPageUse; const AFallback: TAtlasDocTarget);
    procedure PageLoaded(const AAddress: TAtlasDocAddress; AUse: TPageUse; const APage: TAtlasDocPage);
    procedure ShowPage(const APage: TAtlasDocPage);
    procedure SelectInTree(const AAddress: TAtlasDocAddress);
    procedure FillUnits;
    procedure RefreshChildren;
    procedure UpdateCommands;
    procedure UpdateStatus;
    function AbsoluteFile(const AFileName: string): string;
    procedure GoToSource(const AFileName: string; ALine: Integer);
    procedure LinkTimer(Sender: TObject);
  public
    constructor Create(const AServices: TAtlasDocBrowserServices; AGeneration: Integer);
    destructor Destroy; override;
    procedure LoadTree;
    procedure EnsureTree;
    /// <summary>Seite AAddress zeigen; AVisit trägt sie in den Verlauf ein.</summary>
    procedure Navigate(const AAddress: TAtlasDocAddress; AVisit: Boolean);
    procedure Back;
    procedure Ahead;
    procedure Expand(const AAddress: TAtlasDocAddress);
    procedure OpenSource(const AAddress: TAtlasDocAddress);
    procedure CreateDoc;
    procedure OpenBrowser;
    procedure Search(const AQuery: string);
    procedure Reference(const ATarget: TAtlasDocTarget);
    procedure FilterChanged;
    procedure LinkChanged;
    procedure ShowCaretPage;
    procedure ApplySettings;
    procedure Reload;
  end;

function Active: Boolean;
begin
  Result := TAtlasSettings.Current.HelpDocBrowser and not TAtlasGuard.Disabled(TAtlasFeature.DocBrowser);
end;

function NoTarget: TAtlasDocTarget;
begin
  Result := Default(TAtlasDocTarget);
end;

{ TDocBrowserState }

constructor TDocBrowserState.Create(const AServices: TAtlasDocBrowserServices; AGeneration: Integer);
begin
  inherited Create;
  FServices := AServices;
  FGeneration := AGeneration;
  FHistory := TAtlasDocHistory.Create;
  FOutline := TAtlasDocOutline.Create;
  FOutline.Visibility := Visibility;
  FLinkTimer := TTimer.Create(nil);
  FLinkTimer.Enabled := False;
  FLinkTimer.Interval := cLinkPollMs;
  FLinkTimer.OnTimer := LinkTimer;
  FLinkLine := -1;
  TAtlasIdeDocBrowserWindow.OnFrame :=
    procedure(AFrame: TAtlasDocBrowserFrame)
    begin
      Wire(AFrame);
    end;
  // Früh anmelden, damit die IDE das Fenster im Desktop speichert und wiederherstellt (#879).
  TAtlasIdeDocBrowserWindow.Prepare;
  if TAtlasIdeDocBrowserWindow.ExistingFrame <> nil then
  begin
    Wire(TAtlasIdeDocBrowserWindow.ExistingFrame);
  end;
end;

destructor TDocBrowserState.Destroy;
begin
  FLinkTimer.Free;
  TAtlasIdeDocBrowserWindow.OnFrame := nil;
  Unwire;
  FOutline.Free;
  FHistory.Free;
  inherited Destroy;
end;

function TDocBrowserState.Frame: TAtlasDocBrowserFrame;
begin
  Result := TAtlasIdeDocBrowserWindow.ExistingFrame;
end;

function TDocBrowserState.Visibility: string;
begin
  Result := TAtlasSettings.Current.HelpDocBrowserVisibility;
end;

function TDocBrowserState.Current: Boolean;
begin
  Result := (TAtlasIdeDocBrowser.FState = Self) and (TAtlasIdeDocBrowser.FGeneration = FGeneration);
end;

procedure TDocBrowserState.Wire(AFrame: TAtlasDocBrowserFrame);
begin
  AFrame.SetOptions(FOutline.OnlyUndocumented, TAtlasSettings.Current.HelpDocBrowserLinkWithEditor);
  AFrame.ApplyTheme;
  AFrame.OnBack :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.DocBrowser, Back);
    end;
  AFrame.OnForward :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.DocBrowser, Ahead);
    end;
  AFrame.OnSelect :=
    procedure(AAddress: TAtlasDocAddress)
    begin
      Navigate(AAddress, True);
    end;
  AFrame.OnExpand :=
    procedure(AAddress: TAtlasDocAddress)
    begin
      Expand(AAddress);
    end;
  AFrame.OnOpenSource :=
    procedure(AAddress: TAtlasDocAddress)
    begin
      OpenSource(AAddress);
    end;
  AFrame.OnCreateDoc :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.DocBrowser, CreateDoc);
    end;
  AFrame.OnOpenBrowser :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.DocBrowser, OpenBrowser);
    end;
  AFrame.OnSearch :=
    procedure(AQuery: string)
    begin
      Search(AQuery);
    end;
  AFrame.OnFilterChanged :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.DocBrowser, FilterChanged);
    end;
  AFrame.OnLinkChanged :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.DocBrowser, LinkChanged);
    end;
  AFrame.OnReference :=
    procedure(ATarget: TAtlasDocTarget)
    begin
      Reference(ATarget);
    end;
  AFrame.OnUrl :=
    procedure(AUrl: string)
    begin
      ShellExecute(0, 'open', PChar(AUrl), nil, nil, SW_SHOWNORMAL);
    end;
  FLinkTimer.Enabled := AFrame.LinkWithEditor;
  // Vom Desktop wiederhergestellt: laden, sobald der Aufbau durch ist (dann ist meist auch das Projekt da).
  FHasTree := False;
  if TAtlasIdeDocBrowserWindow.Visible then
  begin
    EnsureTree;
  end;
end;

procedure TDocBrowserState.Unwire;
var
  mFrame: TAtlasDocBrowserFrame;
begin
  mFrame := Frame;
  if mFrame = nil then
  begin
    Exit;
  end;
  mFrame.OnBack := nil;
  mFrame.OnForward := nil;
  mFrame.OnSelect := nil;
  mFrame.OnExpand := nil;
  mFrame.OnOpenSource := nil;
  mFrame.OnCreateDoc := nil;
  mFrame.OnOpenBrowser := nil;
  mFrame.OnSearch := nil;
  mFrame.OnFilterChanged := nil;
  mFrame.OnLinkChanged := nil;
  mFrame.OnReference := nil;
  mFrame.OnUrl := nil;
end;

procedure TDocBrowserState.Ask(const AMethod, AParams: string; const ADone: TProc<string>);
begin
  if not Assigned(FServices.Request) or not FServices.Request(AMethod, AParams, ADone) then
  begin
    if Frame <> nil then
    begin
      Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.NoServer));
    end;
    FTreePending := False;
  end;
end;

{ Baum }

procedure TDocBrowserState.EnsureTree;
begin
  if not FHasTree and not FTreePending then
  begin
    LoadTree;
  end;
end;

procedure TDocBrowserState.LoadTree;
begin
  if Frame = nil then
  begin
    Exit;
  end;
  if TAtlasIdeFiles.ActiveProjectFile = '' then
  begin
    Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.NoProject));
    Exit;
  end;
  FTreePending := True;
  Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.Loading));
  Ask(cAtlasDocTreeMethod, FServices.Protocol.TreeParams(Visibility), TreeAnswer);
end;

function TDocBrowserState.TreeAnswer: TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    var
      mTree: TAtlasDocTreeInfo;
    begin
      if not Current then
      begin
        Exit;
      end;
      FTreePending := False;
      if Frame = nil then
      begin
        Exit;
      end;
      if not FServices.Protocol.ParseTree(AAnswer, mTree) then
      begin
        Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.Failed));
        Exit;
      end;
      FHasTree := True;
      FOutline.SetTree(mTree);
      Frame.SetMessage('');
      Frame.ForgetChildren;
      FillUnits;
      UpdateStatus;
      // Die gezeigte Seite neu laden (nach dem Speichern bzw. mit anderer Sichtbarkeit).
      if FHasPage then
      begin
        LoadPage(FPage.Address, TPageUse.Show, NoTarget);
      end
      else
      begin
        UpdateCommands;
      end;
    end;
end;

procedure TDocBrowserState.FillUnits;
begin
  if (Frame <> nil) and (Frame.SearchText = '') then
  begin
    Frame.ShowUnits(FOutline.Units);
  end;
end;

procedure TDocBrowserState.RefreshChildren;
var
  mAddress: TAtlasDocAddress;
begin
  if Frame = nil then
  begin
    Exit;
  end;
  Frame.ForgetChildren;
  FillUnits;
  for mAddress in FOutline.PageAddresses do
  begin
    Frame.SetChildren(mAddress, FOutline.Children(mAddress), False);
  end;
end;

procedure TDocBrowserState.UpdateStatus;
var
  mStatus: TAtlasDocOutlineStatus;
begin
  if Frame = nil then
  begin
    Exit;
  end;
  mStatus := FOutline.Status;
  Frame.SetStatus(TAtlasDocBrowserStrings.Fmt(TAtlasDocBrowserTextId.Status, [mStatus.Units,
    mStatus.Declarations, FormatFloat('0', mStatus.Percent)]));
end;

procedure TDocBrowserState.UpdateCommands;
begin
  if Frame = nil then
  begin
    Exit;
  end;
  Frame.SetCommands(FHistory.CanGoBack, FHistory.CanGoForward, FHasPage and (FPage.FileName <> ''),
    FHasPage and FPage.Skeleton.Exists and Assigned(FServices.Insert), FHasTree);
end;

{ Seiten }

procedure TDocBrowserState.LoadPage(const AAddress: TAtlasDocAddress; AUse: TPageUse;
  const AFallback: TAtlasDocTarget);
var
  mPage: TAtlasDocPage;
  mRequest: Integer;
begin
  if AUse = TPageUse.Show then
  begin
    Inc(FShowRequest);
  end;
  mRequest := FShowRequest;
  if FOutline.TryPage(AAddress, mPage) then
  begin
    PageLoaded(AAddress, AUse, mPage);
    Exit;
  end;
  if (AUse = TPageUse.Show) and (Frame <> nil) then
  begin
    Frame.ShowEmpty(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.Loading));
  end;
  Ask(cAtlasDocPageMethod, FServices.Protocol.PageParams(AAddress, Visibility),
    PageAnswer(AAddress, AUse, mRequest, AFallback));
end;

function TDocBrowserState.PageAnswer(const AAddress: TAtlasDocAddress; AUse: TPageUse; ARequest: Integer;
  const AFallback: TAtlasDocTarget): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    var
      mPage: TAtlasDocPage;
    begin
      if not Current then
      begin
        Exit;
      end;
      if FServices.Protocol.ParsePage(AAnswer, mPage) then
      begin
        FOutline.AddPage(mPage);
        if (AUse <> TPageUse.Show) or (ARequest = FShowRequest) then
        begin
          PageLoaded(AAddress, AUse, mPage);
        end;
        Exit;
      end;
      if (AUse <> TPageUse.Show) or (ARequest <> FShowRequest) then
      begin
        Exit;
      end;
      // Keine Seite: ein Verweis springt zur Quelle, sonst ein Hinweis.
      if AFallback.HasLocation then
      begin
        GoToSource(AFallback.FileName, AFallback.Line + 1);
      end
      else if Frame <> nil then
      begin
        Frame.ShowEmpty(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.NoPage));
      end;
    end;
end;

procedure TDocBrowserState.PageLoaded(const AAddress: TAtlasDocAddress; AUse: TPageUse;
  const APage: TAtlasDocPage);
begin
  if Frame = nil then
  begin
    Exit;
  end;
  case AUse of
    TPageUse.Show:
      begin
        ShowPage(APage);
        SelectInTree(APage.Address);
      end;
    TPageUse.Expand:
      Frame.SetChildren(AAddress, FOutline.Children(AAddress), True);
    TPageUse.Silent:
      begin
        Frame.SetChildren(AAddress, FOutline.Children(AAddress), False);
        // Weg zur gezeigten Seite vollständig: jetzt wählen.
        if FHasPage then
        begin
          SelectInTree(FPage.Address);
        end;
      end;
  end;
  UpdateStatus;
end;

procedure TDocBrowserState.ShowPage(const APage: TAtlasDocPage);
begin
  FPage := APage;
  FHasPage := True;
  Frame.ShowDoc(TAtlasDocSheet.Compose(APage), TAtlasDocSheet.Signature(APage));
  // Kinder der Unit bzw. des Typs sind mit der Seite da.
  if APage.IsUnit or (Length(APage.Members) > 0) then
  begin
    Frame.SetChildren(APage.Address, FOutline.Children(APage.Address), False);
  end;
  UpdateCommands;
end;

procedure TDocBrowserState.SelectInTree(const AAddress: TAtlasDocAddress);
var
  mPath: TArray<TAtlasDocAddress>;
  mIndex: Integer;
begin
  if (Frame = nil) or (Frame.SearchText <> '') then
  begin
    Exit;
  end;
  mPath := FOutline.PathTo(AAddress);
  // Fehlen Seiten auf dem Weg (Unit, Typ), erst laden; die Antwort wählt dann erneut.
  for mIndex := 0 to High(mPath) - 1 do
  begin
    if not FOutline.HasPage(mPath[mIndex]) then
    begin
      LoadPage(mPath[mIndex], TPageUse.Silent, NoTarget);
      Exit;
    end;
  end;
  Frame.SelectAddress(mPath);
end;

procedure TDocBrowserState.Navigate(const AAddress: TAtlasDocAddress; AVisit: Boolean);
begin
  if AAddress.IsEmpty then
  begin
    Exit;
  end;
  if AVisit then
  begin
    FHistory.Visit(AAddress);
  end;
  LoadPage(AAddress, TPageUse.Show, NoTarget);
  UpdateCommands;
end;

procedure TDocBrowserState.Back;
var
  mAddress: TAtlasDocAddress;
begin
  if FHistory.GoBack(mAddress) then
  begin
    Navigate(mAddress, False);
  end;
end;

procedure TDocBrowserState.Ahead;
var
  mAddress: TAtlasDocAddress;
begin
  if FHistory.GoForward(mAddress) then
  begin
    Navigate(mAddress, False);
  end;
end;

procedure TDocBrowserState.Expand(const AAddress: TAtlasDocAddress);
begin
  LoadPage(AAddress, TPageUse.Expand, NoTarget);
end;

procedure TDocBrowserState.Reference(const ATarget: TAtlasDocTarget);
var
  mAddress: TAtlasDocAddress;
begin
  mAddress := FOutline.ResolveLink(ATarget.Name, ATarget.UnitName);
  if mAddress.IsEmpty or not FOutline.KnowsUnit(mAddress.UnitName) then
  begin
    // Nicht im Projekt (etwa die RTL): zur Quelle, wenn der Server sie kennt.
    if ATarget.HasLocation then
    begin
      GoToSource(ATarget.FileName, ATarget.Line + 1);
    end;
    Exit;
  end;
  FHistory.Visit(mAddress);
  LoadPage(mAddress, TPageUse.Show, ATarget);
  UpdateCommands;
end;

{ Befehle }

function TDocBrowserState.AbsoluteFile(const AFileName: string): string;
begin
  Result := AFileName.Replace('/', PathDelim);
  if (Result <> '') and (ExtractFileDrive(Result) = '') and not Result.StartsWith(PathDelim) then
  begin
    Result := ExtractFilePath(TAtlasIdeFiles.ActiveProjectFile) + Result;
  end;
end;

procedure TDocBrowserState.GoToSource(const AFileName: string; ALine: Integer);
begin
  if AFileName = '' then
  begin
    Exit;
  end;
  if ALine < 1 then
  begin
    ALine := 1;
  end;
  TAtlasIdeNavigation.GoToLocation(AbsoluteFile(AFileName), ALine - 1, 0);
end;

procedure TDocBrowserState.OpenSource(const AAddress: TAtlasDocAddress);
var
  mNode: TAtlasDocNode;
  mPage: TAtlasDocPage;
begin
  if FOutline.TryPage(AAddress, mPage) and (mPage.FileName <> '') then
  begin
    GoToSource(mPage.FileName, mPage.Line);
  end
  else if FOutline.TryNode(AAddress, mNode) then
  begin
    GoToSource(mNode.FileName, mNode.Line);
  end;
end;

procedure TDocBrowserState.CreateDoc;
var
  mError: string;
  mFile: string;
begin
  if not FHasPage or not FPage.Skeleton.Exists or not Assigned(FServices.Insert) or (Frame = nil) then
  begin
    Exit;
  end;
  mFile := AbsoluteFile(FPage.FileName);
  if not FServices.Insert(mFile, FPage.Skeleton.Line, FPage.Skeleton.Lines, mError) then
  begin
    Frame.SetMessage(TAtlasDocBrowserStrings.Fmt(TAtlasDocBrowserTextId.DocNotCreated, [mError]));
    Exit;
  end;
  Frame.SetMessage(TAtlasDocBrowserStrings.Fmt(TAtlasDocBrowserTextId.DocCreated, [FPage.Address.Path]));
  // Zur Stelle, damit der Text gleich geschrieben werden kann.
  GoToSource(FPage.FileName, FPage.Skeleton.Line);
end;

function TDocBrowserState.ServeAnswer(const AAddress: TAtlasDocAddress): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    var
      mUrl: string;
    begin
      if not Current then
      begin
        Exit;
      end;
      if not FServices.Protocol.ParseServeUrl(AAnswer, mUrl) then
      begin
        if Frame <> nil then
        begin
          Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.NoBrowser));
        end;
        Exit;
      end;
      ShellExecute(0, 'open', PChar(FServices.Protocol.PageUrl(mUrl, AAddress)), nil, nil, SW_SHOWNORMAL);
    end;
end;

procedure TDocBrowserState.OpenBrowser;
var
  mAddress: TAtlasDocAddress;
begin
  mAddress := Default(TAtlasDocAddress);
  if FHasPage then
  begin
    mAddress := FPage.Address;
  end;
  // Die Adresse fragen wir jedes Mal: Nach einem Neustart des Servers hat sie einen anderen Port.
  Ask(cAtlasDocServeMethod, '{}', ServeAnswer(mAddress));
end;

function TDocBrowserState.SearchAnswer(ARequest: Integer; const AQuery: string): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    var
      mResult: TAtlasDocSearchResult;
      mNodes: TArray<TAtlasDocNode>;
      mIndex: Integer;
    begin
      if not Current or (ARequest <> FSearchRequest) or (Frame = nil) or (Frame.SearchText <> AQuery) then
      begin
        Exit;
      end;
      if not FServices.Protocol.ParseSearch(AAnswer, mResult) then
      begin
        Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.Failed));
        Exit;
      end;
      SetLength(mNodes, Length(mResult.Hits));
      for mIndex := 0 to High(mResult.Hits) do
      begin
        mNodes[mIndex] := Default(TAtlasDocNode);
        mNodes[mIndex].Address := mResult.Hits[mIndex].Address;
        mNodes[mIndex].Name := mResult.Hits[mIndex].Address.Path;
        mNodes[mIndex].Kind := mResult.Hits[mIndex].Kind;
        mNodes[mIndex].Percent := -1;
        mNodes[mIndex].Documented := mResult.Hits[mIndex].Summary <> '';
        mNodes[mIndex].Line := mResult.Hits[mIndex].Line;
      end;
      Frame.ShowHits(mNodes);
      if Length(mNodes) = 0 then
      begin
        Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.NoHits));
      end
      else if mResult.More then
      begin
        Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.SearchMore));
      end
      else
      begin
        Frame.SetMessage(TAtlasDocBrowserStrings.Fmt(TAtlasDocBrowserTextId.SearchResults, [AQuery]));
      end;
    end;
end;

procedure TDocBrowserState.Search(const AQuery: string);
begin
  Inc(FSearchRequest);
  if Frame = nil then
  begin
    Exit;
  end;
  if AQuery = '' then
  begin
    Frame.SetMessage('');
    RefreshChildren;
    if FHasPage then
    begin
      SelectInTree(FPage.Address);
    end;
    Exit;
  end;
  Ask(cAtlasDocSearchMethod, FServices.Protocol.SearchParams(AQuery, cSearchLimit, Visibility),
    SearchAnswer(FSearchRequest, AQuery));
end;

procedure TDocBrowserState.FilterChanged;
begin
  if Frame = nil then
  begin
    Exit;
  end;
  FOutline.OnlyUndocumented := Frame.OnlyUndocumented;
  RefreshChildren;
  if FHasPage then
  begin
    SelectInTree(FPage.Address);
  end;
end;

procedure TDocBrowserState.LinkChanged;
var
  mNext: TAtlasPluginSettings;
begin
  if Frame = nil then
  begin
    Exit;
  end;
  mNext := TAtlasSettings.Stored;
  mNext.HelpDocBrowserLinkWithEditor := Frame.LinkWithEditor;
  TAtlasSettings.Update(mNext);
  FLinkLine := -1;
  FLinkTimer.Enabled := Frame.LinkWithEditor;
  if Frame.LinkWithEditor then
  begin
    ShowCaretPage;
  end;
end;

procedure TDocBrowserState.ShowCaretPage;
var
  mCaret: TAtlasActiveEditorPos;
  mLines: TArray<string>;
  mAddress: TAtlasDocAddress;
begin
  if not Assigned(FServices.Caret) then
  begin
    Exit;
  end;
  mCaret := FServices.Caret();
  if not mCaret.Present or not TAtlasIdeFiles.ReadLines(mCaret.FileName, mLines) then
  begin
    Exit;
  end;
  FLinkFile := mCaret.FileName;
  FLinkLine := mCaret.Line;
  mAddress := FServices.Protocol.AddressAt(mLines, mCaret.Line, mCaret.FileName);
  if mAddress.IsEmpty or (FHasPage and FPage.Address.SameAs(mAddress)) then
  begin
    Exit;
  end;
  // Mitglied ohne eigene Seite (etwa ein Feld): die Seite darüber.
  if FHasTree and not FOutline.KnowsUnit(mAddress.UnitName) then
  begin
    Exit;
  end;
  Navigate(mAddress, True);
end;

procedure TDocBrowserState.LinkTimer(Sender: TObject);
var
  mCaret: TAtlasActiveEditorPos;
begin
  if not Active or not TAtlasIdeDocBrowserWindow.Visible or not Assigned(FServices.Caret) then
  begin
    Exit;
  end;
  mCaret := FServices.Caret();
  if not mCaret.Present or (SameText(mCaret.FileName, FLinkFile) and (mCaret.Line = FLinkLine)) then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.DocBrowser, ShowCaretPage);
end;

procedure TDocBrowserState.ApplySettings;
begin
  if not SameText(FOutline.Visibility, Visibility) then
  begin
    FOutline.Visibility := Visibility;
    Reload;
  end;
  if Frame <> nil then
  begin
    Frame.SetOptions(Frame.OnlyUndocumented, TAtlasSettings.Current.HelpDocBrowserLinkWithEditor);
    FLinkTimer.Enabled := Frame.LinkWithEditor;
  end;
end;

procedure TDocBrowserState.Reload;
begin
  FOutline.ClearPages;
  FHasTree := False;
  if TAtlasIdeDocBrowserWindow.Visible then
  begin
    LoadTree;
  end;
end;

{ TAtlasIdeDocBrowser }

class procedure TAtlasIdeDocBrowser.Install(const AServices: TAtlasDocBrowserServices);
begin
  FreeAndNil(FState);
  Inc(FGeneration);
  FState := TDocBrowserState.Create(AServices, FGeneration);
end;

class procedure TAtlasIdeDocBrowser.Uninstall;
begin
  Inc(FGeneration);
  FreeAndNil(FState);
  TAtlasIdeDocBrowserWindow.Release;
end;

class procedure TAtlasIdeDocBrowser.ShowWindow;
var
  mFrame: TAtlasDocBrowserFrame;
begin
  if (FState = nil) or not Active then
  begin
    Exit;
  end;
  mFrame := TAtlasIdeDocBrowserWindow.Show;
  if mFrame = nil then
  begin
    Exit;
  end;
  TDocBrowserState(FState).EnsureTree;
  if mFrame.Tree.CanFocus and mFrame.Tree.Showing then
  begin
    mFrame.Tree.SetFocus;
  end;
end;

class procedure TAtlasIdeDocBrowser.ShowHere;
begin
  ShowWindow;
  if (FState <> nil) and Active and (TAtlasIdeDocBrowserWindow.ExistingFrame <> nil) then
  begin
    TDocBrowserState(FState).ShowCaretPage;
  end;
end;

class procedure TAtlasIdeDocBrowser.ApplySettings;
begin
  if FState = nil then
  begin
    Exit;
  end;
  if not Active then
  begin
    TAtlasIdeDocBrowserWindow.Hide;
    Exit;
  end;
  TDocBrowserState(FState).ApplySettings;
end;

class procedure TAtlasIdeDocBrowser.ThemeChanged;
var
  mFrame: TAtlasDocBrowserFrame;
begin
  TAtlasIdeDocBrowserWindow.ApplyTheme;
  mFrame := TAtlasIdeDocBrowserWindow.ExistingFrame;
  if mFrame <> nil then
  begin
    mFrame.ApplyTheme;
  end;
end;

class procedure TAtlasIdeDocBrowser.FileSaved(const AFileName: string);
begin
  if (FState = nil) or not Active or not TAtlasIdeDocBrowserWindow.Visible then
  begin
    Exit;
  end;
  // Nur Pascal-Quellen ändern die Doku.
  if not SameText(ExtractFileExt(AFileName), '.pas') then
  begin
    Exit;
  end;
  TDocBrowserState(FState).Reload;
end;

class function TAtlasIdeDocBrowser.Enabled: Boolean;
begin
  Result := Active;
end;

end.
