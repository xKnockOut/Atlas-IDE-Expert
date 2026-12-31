/// <summary>Tools › Optionen der IDE aus Atlas heraus öffnen und darin zu einem Knoten springen.</summary>
/// <remarks>
/// Tools › Optionen der IDE aus Atlas heraus öffnen und darin springen (#628,
/// #1903): Dialog über IOTAEnvironmentOptions140.EditOptions auf einer Seite
/// öffnen, sonst über Aktion bzw. Menüpunkt „Optionen…“; im offenen Dialog den
/// Knoten Atlas › … wählen. Der sichtbare Baum des Dialogs ist in Delphi 13 kein
/// TCustomTreeView, sondern ein Virtual Tree (#3501), und legt Unterknoten erst beim
/// Aufklappen an. Gesucht wird in sichtbaren TCustomTreeView, dann in sichtbaren
/// Virtual Trees, zuletzt in verdeckten Bäumen. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Settings.Hosting.OptionsDialog;

interface

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls;

type
  /// <summary>Sucht im offenen Optionsdialog einen Knoten unter „Atlas“ und wählt ihn (#628).</summary>
  TAtlasOptionsSelector = class
  private const
    cIntervalMs = 200;
    cMaxTries = 50;
  private
    FTimer: TTimer;
    FTries: Integer;
    FPending: TFunc<Boolean>;
    FPath: TArray<string>;
    /// <summary>Takt: versucht den Knoten zu wählen, bis es klappt oder die Versuche aufgebraucht sind.</summary>
    procedure Tick(Sender: TObject);
  public
    /// <summary>APending: Ist noch eine Einstellung zum Zeigen vorgemerkt? Sonst hört die Suche auf.</summary>
    constructor Create(const APending: TFunc<Boolean>);
    destructor Destroy; override;
    /// <summary>Startet die Versuche für den Knoten Atlas › APath.</summary>
    procedure Start(const APath: TArray<string>);
    /// <summary>Hält die Versuche an.</summary>
    procedure Stop;
    /// <summary>Navigationsbaum des Dialogs unter AParent (nicht der einer Seite); nil ohne.</summary>
    class function FindTree(AParent: TWinControl): TCustomTreeView; static;
  end;

  TAtlasIdeOptionsDialog = class
  public
    /// <summary>Tools › Optionen öffnen, wenn möglich gleich auf der Seite ACaption; False, wenn weder die IDE
    /// das anbietet noch Aktion oder Menüpunkt „Optionen…“ zu finden sind. ABeforeMenu (nil = keins) läuft
    /// vor dem Weg über Aktion bzw. Menüpunkt: Der Dialog kommt dann ohne die Seite.</summary>
    class function Open(const ACaption: string; const ABeforeMenu: TProc): Boolean; static;
    /// <summary>Seite ACaption zeigen: im offenen Optionsdialog den Knoten wählen, gleich in welcher Tiefe (ein zweiter
    /// Dialog darüber ginge nicht), sonst den Dialog öffnen. False, wenn es nicht ging.</summary>
    class function ShowPage(const ACaption: string): Boolean; static;
    /// <summary>Wählt im offenen Optionsdialog den Knoten Atlas › APath (#1903). False, wenn sich Baum oder Knoten
    /// nicht finden lassen; dann steht im Protokoll, welche Baumklassen der Dialog hat.</summary>
    class function SelectNode(const APath: TArray<string>): Boolean; static;
    /// <summary>Knoten Atlas › APath in einem Baum unter AForm wählen: sichtbare TCustomTreeView, dann sichtbare
    /// Virtual Trees (Delphi 13), zuletzt verdeckte Bäume. False, wenn keiner ihn hat.</summary>
    class function SelectIn(AForm: TWinControl; const APath: TArray<string>): Boolean; static;
  end;

implementation

uses
  Vcl.Forms,
  Vcl.ActnList,
  Vcl.Menus,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Settings.Hosting.OptionsTree;

type
  /// <summary>Zugriff auf Items, das TCustomTreeView geschützt hält (Baum des Optionsdialogs ist eine eigene
  /// Ableitung).
  /// </summary>
  TAtlasTreeAccess = class(TCustomTreeView);

const
  /// <summary>Trenner der Knoten im Protokoll.</summary>
  cPathSeparator = ' › ';
  /// <summary>Protokoll, wenn kein Baum den Knoten hat: Pfad, Bäume (TCustomTreeView), sichtbare Bäume (#3501).
  /// </summary>
  cNodeMissing = 'Optionen: Knoten Atlas › %s in keinem Baum;%s Sichtbare Bäume:%s'; // german-ok Protokoll

{ TAtlasOptionsSelector }

constructor TAtlasOptionsSelector.Create(const APending: TFunc<Boolean>);
begin
  inherited Create;
  FPending := APending;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cIntervalMs;
  FTimer.OnTimer := Tick;
end;

destructor TAtlasOptionsSelector.Destroy;
begin
  FTimer.Free;
  inherited Destroy;
end;

procedure TAtlasOptionsSelector.Tick(Sender: TObject);
var
  mForm: TCustomForm;
  mTree: TCustomTreeView;
  mNode: TTreeNode;
begin
  try
    Inc(FTries);
    if (FTries > cMaxTries) or not FPending() then
    begin
      Stop;
      Exit;
    end;
    mForm := Screen.ActiveCustomForm;
    if (mForm = nil) or not (fsModal in mForm.FormState) then
    begin
      Exit;
    end;
    // Der Knoten „Atlas“ hängt unter „Drittanbieter“, nicht oben im Baum, FPath darunter. Gesucht
    // wird in jedem Baum des Dialogs, nicht nur im ersten (#3298), in Delphi 13 im Virtual Tree (#3501).
    if TAtlasIdeOptionsDialog.SelectIn(mForm, FPath) then
    begin
      Stop;
      Exit;
    end;
    // Nicht gefunden: Delphi 13 legt die Unterseiten erst beim Aufklappen an ("Fremdhersteller" zu). Obere
    // Zweige der sichtbaren Bäume aufklappen und beim nächsten Takt erneut suchen, statt aufzugeben.
    for mTree in TAtlasOptionsTree.FindAll(mForm) do
    begin
      if not mTree.Showing then
      begin
        Continue;
      end;
      for mNode in TAtlasTreeAccess(mTree).Items do
      begin
        if (mNode.Parent = nil) and mNode.HasChildren and not mNode.Expanded then
        begin
          mNode.Expand(False);
        end;
      end;
    end;
    TAtlasOptionsVirtualTree.ExpandRoots(mForm);
  except
    on E: Exception do
    begin
      Stop;
      TAtlasGuard.Report(TAtlasFeature.Settings, E);
    end;
  end;
end;

procedure TAtlasOptionsSelector.Start(const APath: TArray<string>);
begin
  FPath := APath;
  FTries := 0;
  FTimer.Enabled := True;
end;

procedure TAtlasOptionsSelector.Stop;
begin
  FTimer.Enabled := False;
end;

class function TAtlasOptionsSelector.FindTree(AParent: TWinControl): TCustomTreeView;
begin
  // Baum des Dialogs vor dem eigenen Baum der Seite „Atlas“ (sonst „Knoten … nicht im Baum TTreeView“).
  Result := TAtlasOptionsTree.Find(AParent);
end;

/// <summary>Klassen der Steuerelemente unter AParent, deren Name „Tree“ enthält (Protokoll, wenn kein Baum passt).
/// </summary>
function TreeLikeClasses(AParent: TWinControl): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    if Pos('TREE', UpperCase(AParent.Controls[mIndex].ClassName)) > 0 then
    begin
      Result := Result + ' ' + AParent.Controls[mIndex].ClassName;
    end;
    if AParent.Controls[mIndex] is TWinControl then
    begin
      Result := Result + TreeLikeClasses(TWinControl(AParent.Controls[mIndex]));
    end;
  end;
end;

{ TAtlasIdeOptionsDialog }

class function TAtlasIdeOptionsDialog.SelectNode(const APath: TArray<string>): Boolean;
var
  mForm: TCustomForm;
begin
  Result := False;
  mForm := Screen.ActiveCustomForm;
  if mForm = nil then
  begin
    Exit;
  end;
  if (TAtlasOptionsTree.FindAll(mForm) = nil) and (TAtlasOptionsVirtualTree.FindAll(mForm) = nil) then
  begin
    TAtlasGuard.Log('Optionen: kein Baum im Dialog zum Springen gefunden; Klassen:' + // german-ok Protokoll
      TreeLikeClasses(mForm));
    Exit;
  end;
  // Jeden Baum nach dem Knoten fragen: Der erste Baum nach der Lage war nicht immer der des Dialogs (#3298).
  Result := SelectIn(mForm, APath);
  if not Result then
  begin
    TAtlasGuard.Log(Format(cNodeMissing,
      [string.Join(cPathSeparator, APath), TAtlasOptionsTree.Describe(mForm),
      TAtlasOptionsVirtualTree.Describe(mForm)]));
  end;
end;

class function TAtlasIdeOptionsDialog.SelectIn(AForm: TWinControl; const APath: TArray<string>): Boolean;
var
  mTree: TCustomTreeView;
  mNode: TTreeNode;
begin
  // Locate fragt sichtbare Bäume zuerst; ein Treffer in einem verdeckten zählt erst nach dem Virtual Tree.
  Result := TAtlasOptionsTree.Locate(AForm, APath, mTree, mNode);
  if not (Result and mTree.Showing) and TAtlasOptionsVirtualTree.Select(AForm, APath) then
  begin
    Exit(True);
  end;
  if Result then
  begin
    mNode.MakeVisible;
    mTree.Selected := mNode;
  end;
end;

/// <summary>Aktion bzw. Menüpunkt „Optionen…“ der IDE ausführen; False, wenn keins zu finden ist.</summary>
function RunOptionsDialog: Boolean;
const
  cActionName = 'ToolsOptionsCommand';
  cItemName = 'ToolsOptionsItem';
var
  mServices: INTAServices;
  mIndex: Integer;

  function FindItem(AItem: TMenuItem): TMenuItem;
  var
    mChild: Integer;
  begin
    Result := nil;
    if SameText(AItem.Name, cItemName) then
    begin
      Exit(AItem);
    end;
    for mChild := 0 to AItem.Count - 1 do
    begin
      Result := FindItem(AItem.Items[mChild]);
      if Result <> nil then
      begin
        Exit;
      end;
    end;
  end;

var
  mItem: TMenuItem;
begin
  Result := False;
  if not Supports(BorlandIDEServices, INTAServices, mServices) then
  begin
    Exit;
  end;
  if mServices.ActionList <> nil then
  begin
    for mIndex := 0 to mServices.ActionList.ActionCount - 1 do
    begin
      if SameText(mServices.ActionList.Actions[mIndex].Name, cActionName) then
      begin
        mServices.ActionList.Actions[mIndex].Execute;
        Exit(True);
      end;
    end;
  end;
  if mServices.MainMenu <> nil then
  begin
    mItem := FindItem(mServices.MainMenu.Items);
    if mItem <> nil then
    begin
      mItem.Click;
      Exit(True);
    end;
  end;
end;

/// <summary>Tools › Optionen über IOTAEnvironmentOptions140.EditOptions auf der Seite ACaption öffnen; False, wenn die
/// IDE das nicht anbietet.</summary>
function EditAtlasOptions(const ACaption: string): Boolean;
var
  mServices: IOTAServices;
  mEnvironment: IOTAEnvironmentOptions140;
begin
  Result := Supports(BorlandIDEServices, IOTAServices, mServices) and (mServices.GetEnvironmentOptions <> nil) and
    Supports(mServices.GetEnvironmentOptions, IOTAEnvironmentOptions140, mEnvironment);
  if Result then
  begin
    mEnvironment.EditOptions('', ACaption);
  end;
end;

{ TAtlasIdeOptionsDialog }

class function TAtlasIdeOptionsDialog.Open(const ACaption: string; const ABeforeMenu: TProc): Boolean;
begin
  Result := EditAtlasOptions(ACaption);
  if Result then
  begin
    Exit;
  end;
  if Assigned(ABeforeMenu) then
  begin
    ABeforeMenu();
  end;
  Result := RunOptionsDialog;
end;

/// <summary>In ATree den Knoten ACaption wählen, gleich in welcher Tiefe; False ohne.</summary>
function SelectCaption(ATree: TCustomTreeView; const ACaption: string): Boolean;
var
  mNode: TTreeNode;
begin
  for mNode in TAtlasTreeAccess(ATree).Items do
  begin
    if SameText(mNode.Text, ACaption) then
    begin
      mNode.MakeVisible;
      mNode.Selected := True;
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasIdeOptionsDialog.ShowPage(const ACaption: string): Boolean;
var
  mForm: TCustomForm;
  mTree: TCustomTreeView;
begin
  mForm := Screen.ActiveCustomForm;
  if mForm <> nil then
  begin
    mTree := TAtlasOptionsSelector.FindTree(mForm);
    if mTree <> nil then
    begin
      Exit(SelectCaption(mTree, ACaption));
    end;
  end;
  Result := Open(ACaption, nil);
end;

end.
