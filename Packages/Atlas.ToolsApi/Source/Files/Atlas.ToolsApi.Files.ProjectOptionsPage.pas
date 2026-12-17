/// <summary>Öffnet die Projektoptionen der IDE auf einer bestimmten Seite, soweit sich die Seite im Dialog finden lässt
/// (#792).</summary>
/// <remarks>
/// Projektoptionen der IDE auf einer bestimmten Seite öffnen (#792). Die Open Tools API kennt das nicht:
/// IOTAProjectOptions.EditOptions öffnet den Dialog ohne Seitenwahl und kehrt erst nach dem Schließen zurück. Deshalb
/// läuft vor dem Aufruf ein Zeitgeber, der im offenen Dialog (aktives Fenster des Threads) den Baum der Seiten sucht
/// (Fensterklasse SysTreeView32), jeden Knoten mit seinen Vorfahren bewerten lässt und den besten wählt. Das ist
/// inoffiziell: Findet sich kein Baum oder kein passender Knoten, bleibt es bei der zuletzt benutzten Seite, und der
/// Aufrufer nennt die Seite in einem Hinweis. Foundation des Plugins: importiert kein Atlas.IDE-Feature, nur Open
/// Tools API und Windows. Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Files.ProjectOptionsPage;

interface

uses
  System.SysUtils;

type
  /// <summary>Bewertet einen Knoten des Seitenbaums: seine Beschriftung und die seiner Vorfahren (der unmittelbare
  /// Vorfahr zuerst). Punkte; 0 = der Knoten passt nicht.</summary>
  TAtlasIdeNodeScore = reference to function(const AText: string; const AAncestors: TArray<string>): Integer;

  TAtlasIdeOptionsPage = class
  public
    /// <summary>Öffnet die Projektoptionen von AProjectFile (modal) und wählt im Baum den Knoten mit den meisten
    /// Punkten nach AScore. True, wenn ein Knoten gewählt wurde; kehrt erst zurück, wenn der Dialog geschlossen
    /// ist. False auch, wenn es das Projekt nicht gibt.</summary>
    class function Open(const AProjectFile: string; const AScore: TAtlasIdeNodeScore): Boolean; static;
  end;

implementation

uses
  System.Classes,
  Winapi.Windows,
  Winapi.CommCtrl,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.ToolsApi.Files.Service;

const
  cTreeClass = 'SysTreeView32';
  cPollMs = 50;
  /// <summary>Der Dialog erscheint meist sofort; nach drei Sekunden ohne Baum gibt der Zeitgeber auf.</summary>
  cMaxPolls = 60;
  cTextLength = 256;

type
  /// <summary>Knoten des Baums mit seinen Vorfahren.</summary>
  TNodeInfo = record
    Item: HTREEITEM;
    Text: string;
    Ancestors: TArray<string>;
  end;

  TSeeker = class
  private
    FScore: TAtlasIdeNodeScore;
    FTimer: TTimer;
    FPolls: Integer;
    FSelected: Boolean;
    function TreesOf(ADialog: HWND): TArray<HWND>;
    function TrySelect(ATree: HWND): Boolean;
    procedure Poll(ASender: TObject);
  public
    constructor Create(const AScore: TAtlasIdeNodeScore);
    destructor Destroy; override;
    property Selected: Boolean read FSelected;
  end;

type
  TWindowArray = TArray<HWND>;
  PWindowList = ^TWindowArray;

/// <summary>Sammelt jedes Fenster der Klasse SysTreeView32 unter dem Dialog in der Liste, auf die ALParam zeigt.
/// </summary>
function CollectTree(AWindow: HWND; ALParam: LPARAM): BOOL; stdcall;
var
  mClass: array[0..cTextLength - 1] of Char;
begin
  Result := True;
  if (GetClassName(AWindow, mClass, Length(mClass)) > 0) and (string(mClass) = cTreeClass) then
  begin
    PWindowList(ALParam)^ := PWindowList(ALParam)^ + [AWindow];
  end;
end;

function NodeText(ATree: HWND; AItem: HTREEITEM): string;
var
  mItem: TTVItem;
  mBuffer: array[0..cTextLength - 1] of Char;
begin
  Result := '';
  mBuffer[0] := #0;
  mItem := Default(TTVItem);
  mItem.mask := TVIF_TEXT;
  mItem.hItem := AItem;
  mItem.pszText := mBuffer;
  mItem.cchTextMax := Length(mBuffer);
  if TreeView_GetItem(ATree, mItem) then
  begin
    Result := mBuffer;
  end;
end;

/// <summary>Alle Knoten ab AItem (mit Geschwistern) samt Vorfahren; Tiefensuche.</summary>
procedure CollectNodes(ATree: HWND; AItem: HTREEITEM; const AAncestors: TArray<string>;
  var ANodes: TArray<TNodeInfo>);
var
  mNode: TNodeInfo;
begin
  while AItem <> nil do
  begin
    mNode.Item := AItem;
    mNode.Text := NodeText(ATree, AItem);
    mNode.Ancestors := AAncestors;
    ANodes := ANodes + [mNode];
    CollectNodes(ATree, TreeView_GetChild(ATree, AItem), TArray<string>.Create(mNode.Text) + AAncestors, ANodes);
    AItem := TreeView_GetNextSibling(ATree, AItem);
  end;
end;

{ TSeeker }

constructor TSeeker.Create(const AScore: TAtlasIdeNodeScore);
begin
  inherited Create;
  FScore := AScore;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cPollMs;
  FTimer.OnTimer := Poll;
end;

destructor TSeeker.Destroy;
begin
  FTimer.Free;
  inherited Destroy;
end;

function TSeeker.TreesOf(ADialog: HWND): TArray<HWND>;
begin
  Result := nil;
  if (ADialog <> 0) and IsWindowVisible(ADialog) then
  begin
    EnumChildWindows(ADialog, @CollectTree, LPARAM(@Result));
  end;
end;

function TSeeker.TrySelect(ATree: HWND): Boolean;
var
  mNodes: TArray<TNodeInfo>;
  mNode: TNodeInfo;
  mBest: HTREEITEM;
  mScore, mBestScore: Integer;
begin
  mNodes := nil;
  CollectNodes(ATree, TreeView_GetRoot(ATree), nil, mNodes);
  mBest := nil;
  mBestScore := 0;
  for mNode in mNodes do
  begin
    mScore := FScore(mNode.Text, mNode.Ancestors);
    if mScore > mBestScore then
    begin
      mBestScore := mScore;
      mBest := mNode.Item;
    end;
  end;
  Result := mBest <> nil;
  if Result then
  begin
    // Erst sichtbar machen (klappt die Vorfahren auf), dann wählen: Das löst die Seitenwahl des Dialogs aus.
    TreeView_EnsureVisible(ATree, mBest);
    TreeView_SelectItem(ATree, mBest);
  end;
end;

procedure TSeeker.Poll(ASender: TObject);
var
  mTree: HWND;
begin
  Inc(FPolls);
  // Der Dialog kann mehrere Bäume enthalten; der mit passendem Knoten ist der Seitenbaum.
  for mTree in TreesOf(GetActiveWindow) do
  begin
    FSelected := FSelected or TrySelect(mTree);
  end;
  if FSelected or (FPolls >= cMaxPolls) then
  begin
    FTimer.Enabled := False;
  end;
end;

{ TAtlasIdeOptionsPage }

class function TAtlasIdeOptionsPage.Open(const AProjectFile: string; const AScore: TAtlasIdeNodeScore): Boolean;
var
  mProject: IOTAProject;
  mSeeker: TSeeker;
begin
  Result := False;
  mProject := TAtlasIdeFiles.GroupProject(AProjectFile);
  if (mProject = nil) or (mProject.ProjectOptions = nil) or not Assigned(AScore) then
  begin
    Exit;
  end;
  mSeeker := TSeeker.Create(AScore);
  try
    mProject.ProjectOptions.EditOptions;
    Result := mSeeker.Selected;
  finally
    mSeeker.Free;
  end;
end;

end.
