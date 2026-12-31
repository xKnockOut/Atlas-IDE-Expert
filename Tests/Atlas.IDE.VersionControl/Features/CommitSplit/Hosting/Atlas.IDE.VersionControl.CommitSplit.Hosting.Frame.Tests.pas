/// <summary>Frame des Fensters „Atlas-Commits aufteilen“ (#2589): gesperrte Befehle, Aufträge an den Ablauf,
/// Meldungen, Höhe der Nachricht.</summary>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.Frame.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.ComCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Frame;

type
  /// <summary>TAtlasCommitSplitFrame in einem Formular, das nicht gezeigt wird.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasCommitSplitFrameTests = class
  private
    FLanguage: TAtlasLanguage;
    FForm: TForm;
    FFrame: TAtlasCommitSplitFrame;
    FView: TAtlasCommitSplitView;
    /// <summary>Aufträge an den Ablauf, z. B. „move 1,2&gt;0|“.</summary>
    FCalls: string;
    /// <summary>Rückrufe, die in FCalls mitschreiben.</summary>
    function Handlers: TAtlasCommitSplitHandlers;
    /// <summary>Eintrag des Kontextmenüs mit dem Text ACaption.</summary>
    function MenuItem(AMenu: TPopupMenu; const ACaption: string): TMenuItem;
    /// <summary>Schließt das Zielmenü gleich nach dem Aufklappen: TPopupMenu.Popup kehrt sonst erst zurück, wenn
    /// jemand klickt, und der Test hängt.</summary>
    procedure CloseMenu(Sender: TObject);
    /// <summary>Knoten ANode wählen.</summary>
    procedure Select(ANode: Integer);
  public
    /// <summary>Frame mit Fenster, Beispielaufteilung und mitschreibenden Rückrufen; deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Formular frei und stellt die Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Knopf, Statuszeile und Nachricht zur Aufteilung.</summary>
    [Test]
    procedure ShowsSplit;
    /// <summary>Ein Hinweis ersetzt den Baum und sperrt die Befehle.</summary>
    [Test]
    procedure NoticeReplacesTree;
    /// <summary>Während der Server rechnet, ist nur „Commits anlegen“ gesperrt, beim Anlegen alles.</summary>
    [Test]
    procedure WaitingAndBusyLock;
    /// <summary>Solange es noch keine Aufteilung gibt, bricht „Neu vorschlagen“ als „Abbrechen“ das Laden ab.</summary>
    [Test]
    procedure LoadingOffersStop;
    /// <summary>Nach dem Anlegen geht nur noch „Rückgängig“ und „Neu vorschlagen“.</summary>
    [Test]
    procedure CreatedAllowsUndo;
    /// <summary>„Verschieben nach“ nennt jede Gruppe und meldet die gewählten Blöcke.</summary>
    [Test]
    procedure MovesToTarget;
    /// <summary>Kam bei offenem Menü „Verschieben nach“ eine andere Aufteilung, bewirken seine Einträge nichts mehr;
    /// Knopf und Kontextmenü gelten weiter.</summary>
    [Test]
    procedure StaleTargetsDoNothing;
    /// <summary>Die Gruppe im Index steht nicht zur Wahl, ihre Blöcke bleiben liegen.</summary>
    [Test]
    procedure StagedGroupIsFixed;
    /// <summary>„Neue Gruppe“, „Nicht aufnehmen“ und die Reihenfolge.</summary>
    [Test]
    procedure MenuReportsCommands;
    /// <summary>Eine neue Nachricht wird gemeldet; der Titel im Baum folgt, die Nachricht bleibt stehen.</summary>
    [Test]
    procedure WordsUpdateTree;
    /// <summary>Umbenennen wählt die Gruppe und ihren Titel in der Nachricht.</summary>
    [Test]
    procedure RenamesInMessage;
    /// <summary>Die Meldung steht nur da, wenn es eine gibt.</summary>
    [Test]
    procedure NoteIsShown;
    /// <summary>Im niedrigen Fenster gibt die Nachricht zuerst Höhe ab.</summary>
    [Test]
    procedure MessageYieldsHeight;
    /// <summary>Nach Unbind bewirkt kein Klick mehr etwas.</summary>
    [Test]
    procedure UnboundIsSilent;
  end;

/// <summary>Wählt den Knoten ANode in ATree wie mit Maus oder Tastatur; auch für die Tests der Sitzung.</summary>
procedure SelectNode(ATree: TTreeView; ANode: Integer);

implementation

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  Vcl.Controls,
  Atlas.IDE.VersionControl.CommitSplit.Contract,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Cells,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Cells.Tests;

procedure SelectNode(ATree: TTreeView; ANode: Integer);
begin
  ATree.Select(ATree.Items[ANode]);
  // Beim Auswählen per Code meldet die VCL OnChange, bevor die Auswahl steht; bei Maus und Tastatur danach. Deshalb
  // wie SelectGroup noch einmal melden.
  ATree.OnChange(ATree, ATree.Items[ANode]);
end;

const
  /// <summary>Knoten der Beispielaufteilung.</summary>
  cFirst = 0;
  cFirstBlock = 1;
  cSecond = 2;
  cSecondBlock = 4;
  cSkipped = 6;

/// <summary>Zahlen AValues durch Komma getrennt.</summary>
function Joined(const AValues: TArray<Integer>): string;
var
  mTexts: TArray<string>;
  mValue: Integer;
begin
  mTexts := nil;
  for mValue in AValues do
  begin
    mTexts := mTexts + [IntToStr(mValue)];
  end;
  Result := string.Join(',', mTexts);
end;

{ TAtlasCommitSplitFrameTests }

function TAtlasCommitSplitFrameTests.Handlers: TAtlasCommitSplitHandlers;
begin
  Result := Default(TAtlasCommitSplitHandlers);
  Result.Apply :=
    procedure
    begin
      FCalls := FCalls + 'apply|';
    end;
  Result.Undo :=
    procedure
    begin
      FCalls := FCalls + 'undo|';
    end;
  Result.Propose :=
    procedure
    begin
      FCalls := FCalls + 'propose|';
    end;
  Result.Stop :=
    procedure
    begin
      FCalls := FCalls + 'stop|';
    end;
  Result.Move :=
    procedure(ABlocks: TArray<Integer>; AGroup: Integer)
    begin
      FCalls := FCalls + Format('move %s>%d|', [Joined(ABlocks), AGroup]);
    end;
  Result.Group :=
    procedure(ABlocks: TArray<Integer>)
    begin
      FCalls := FCalls + Format('group %s|', [Joined(ABlocks)]);
    end;
  Result.Shift :=
    procedure(AGroup, ADelta: Integer)
    begin
      FCalls := FCalls + Format('shift %d %d|', [AGroup, ADelta]);
    end;
  Result.Word :=
    procedure(AGroup: Integer; AText: string)
    begin
      FCalls := FCalls + Format('word %d %s|', [AGroup, AText]);
    end;
  Result.Open :=
    procedure(ABlock: Integer)
    begin
      FCalls := FCalls + Format('open %d|', [ABlock]);
    end;
end;

procedure TAtlasCommitSplitFrameTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FCalls := '';
  FForm := TForm.CreateNew(nil);
  FForm.ClientWidth := 700;
  FForm.ClientHeight := 600;
  FFrame := TAtlasCommitSplitFrame.Create(FForm);
  FFrame.Parent := FForm;
  FFrame.Align := alClient;
  FFrame.Bind(Handlers);
  FFrame.TargetMenu.OnPopup := CloseMenu;
  FForm.Show;
  FView := Default(TAtlasCommitSplitView);
  FView.Name := 'Kasse';
  FView.Data := SampleSplit;
  FView.Data.Groups[0].Message := 'Eins';
  FView.Data.Groups[1].Message := 'Zwei';
  FFrame.ShowView(FView);
end;

procedure TAtlasCommitSplitFrameTests.TearDown;
begin
  FreeAndNil(FForm);
  FView := Default(TAtlasCommitSplitView);
  FCalls := '';
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasCommitSplitFrameTests.MenuItem(AMenu: TPopupMenu; const ACaption: string): TMenuItem;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AMenu.Items.Count - 1 do
  begin
    // Popup setzt Kurztasten in die Texte („&Commit 1: Eins“).
    if StripHotkey(AMenu.Items[mIndex].Caption) = ACaption then
    begin
      Result := AMenu.Items[mIndex];
    end;
  end;
  Assert.IsNotNull(Result, ACaption);
end;

procedure TAtlasCommitSplitFrameTests.CloseMenu(Sender: TObject);
begin
  // Gepostet: Erst die Nachrichtenschleife des offenen Menüs holt die Nachricht ab und beendet es.
  PostMessage(PopupList.Window, WM_CANCELMODE, 0, 0);
end;

procedure TAtlasCommitSplitFrameTests.Select(ANode: Integer);
begin
  SelectNode(FFrame.Tree, ANode);
end;

procedure TAtlasCommitSplitFrameTests.ShowsSplit;
begin
  Assert.AreEqual('2 Commits anlegen', FFrame.ApplyButton.Caption);
  Assert.AreEqual('Kasse (Git) · 4 Blöcke · 2 Dateien · 2 Commits', FFrame.StatusLabel.Caption);
  Assert.AreEqual('Nachricht zu Commit 1', FFrame.MemoCaption.Caption);
  Assert.AreEqual('Eins', FFrame.Memo.Text);
  Assert.IsTrue(FFrame.Tree.Visible);
  Assert.IsFalse(FFrame.UndoButton.Enabled);
  FFrame.ApplyButton.Click;
  FFrame.ProposeButton.Click;
  Assert.AreEqual('apply|propose|', FCalls);
end;

procedure TAtlasCommitSplitFrameTests.NoticeReplacesTree;
begin
  FView.Notice := 'Änderungen werden gelesen und gruppiert …';
  FFrame.ShowView(FView);
  Assert.IsFalse(FFrame.Tree.Visible);
  Assert.AreEqual(FView.Notice, FFrame.EmptyNote.Caption);
  Assert.IsFalse(FFrame.ApplyButton.Enabled);
  Assert.IsFalse(FFrame.MoveButton.Enabled);
  Assert.AreEqual('', FFrame.Memo.Text);
  Assert.IsTrue(FFrame.Memo.ReadOnly);
end;

procedure TAtlasCommitSplitFrameTests.WaitingAndBusyLock;
begin
  FView.Waiting := True;
  FFrame.ShowView(FView);
  Assert.IsFalse(FFrame.ApplyButton.Enabled);
  Assert.IsTrue(FFrame.MoveButton.Enabled);
  Assert.IsFalse(FFrame.Memo.ReadOnly);
  FView.Waiting := False;
  FView.Busy := True;
  FView.CanUndo := True;
  FFrame.ShowView(FView);
  Assert.IsFalse(FFrame.ApplyButton.Enabled);
  Assert.IsFalse(FFrame.UndoButton.Enabled);
  Assert.IsFalse(FFrame.MoveButton.Enabled);
  Assert.IsFalse(FFrame.GroupButton.Enabled);
  Assert.IsFalse(FFrame.ProposeButton.Enabled);
  Assert.IsTrue(FFrame.Memo.ReadOnly);
end;

procedure TAtlasCommitSplitFrameTests.LoadingOffersStop;
var
  mLoading: TAtlasCommitSplitView;
begin
  mLoading := Default(TAtlasCommitSplitView);
  mLoading.Data.Status := TAtlasCommitSplitStatus.Failed;
  mLoading.Notice := 'Änderungen werden gelesen … 5 von 9 Dateien';
  mLoading.Waiting := True;
  FFrame.ShowView(mLoading);
  Assert.AreEqual('Abbrechen', FFrame.ProposeButton.Caption);
  FFrame.ProposeButton.Click;
  FFrame.ShowView(FView);
  Assert.AreEqual('Neu vorschlagen', FFrame.ProposeButton.Caption);
  FFrame.ProposeButton.Click;
  Assert.AreEqual('stop|propose|', FCalls);
end;

procedure TAtlasCommitSplitFrameTests.CreatedAllowsUndo;
begin
  FView.Commits := TArray<string>.Create('a41f09c2222', '7be210d3333');
  FView.CanUndo := True;
  FFrame.ShowView(FView);
  Assert.IsFalse(FFrame.ApplyButton.Enabled);
  Assert.IsFalse(FFrame.GroupButton.Enabled);
  Assert.IsTrue(FFrame.ProposeButton.Enabled);
  Assert.IsTrue(FFrame.Memo.ReadOnly);
  FFrame.UndoButton.Click;
  Assert.AreEqual('undo|', FCalls);
end;

procedure TAtlasCommitSplitFrameTests.MovesToTarget;
begin
  FFrame.Tree.Select([FFrame.Tree.Items[cSecondBlock], FFrame.Tree.Items[cSkipped + 1]]);
  FFrame.Tree.OnChange(FFrame.Tree, FFrame.Tree.Items[cSecondBlock]);
  MenuItem(FFrame.TreeMenu, 'Verschieben nach ▾').Click;
  MenuItem(FFrame.TargetMenu, 'Commit 1: Eins').Click;
  Assert.AreEqual('move 1,3>0|', FCalls);
  MenuItem(FFrame.TargetMenu, 'Neue Gruppe').Click;
  MenuItem(FFrame.TargetMenu, 'Nicht aufnehmen').Click;
  Assert.AreEqual(Format('move 1,3>0|group 1,3|move 1,3>%d|', [cAtlasSplitSkipped]), FCalls);
end;

procedure TAtlasCommitSplitFrameTests.StaleTargetsDoNothing;
begin
  Select(cSecondBlock);
  MenuItem(FFrame.TreeMenu, 'Verschieben nach ▾').Click;
  FView.Data.Stamp := 'S2';
  FFrame.ShowView(FView);
  MenuItem(FFrame.TargetMenu, 'Commit 1: Eins').Click;
  MenuItem(FFrame.TargetMenu, 'Neue Gruppe').Click;
  MenuItem(FFrame.TargetMenu, 'Nicht aufnehmen').Click;
  Assert.AreEqual('', FCalls);
  Select(cSecondBlock);
  FFrame.GroupButton.Click;
  MenuItem(FFrame.TreeMenu, 'Nicht aufnehmen').Click;
  Assert.AreEqual(Format('group 1|move 1>%d|', [cAtlasSplitSkipped]), FCalls);
end;

procedure TAtlasCommitSplitFrameTests.StagedGroupIsFixed;
begin
  FView.Data.Groups[0].Kind := cAtlasSplitStaged;
  FFrame.ShowView(FView);
  Assert.IsFalse(FFrame.MoveButton.Enabled);
  Assert.IsFalse(MenuItem(FFrame.TreeMenu, 'Nach unten').Enabled);
  Assert.IsTrue(MenuItem(FFrame.TreeMenu, 'Umbenennen').Enabled);
  FFrame.Tree.Select([FFrame.Tree.Items[cFirstBlock], FFrame.Tree.Items[cSecondBlock]]);
  FFrame.Tree.OnChange(FFrame.Tree, FFrame.Tree.Items[cFirstBlock]);
  MenuItem(FFrame.TreeMenu, 'Verschieben nach ▾').Click;
  Assert.AreEqual('Commit 2: Zwei', StripHotkey(FFrame.TargetMenu.Items[0].Caption));
  FFrame.TargetMenu.Items[0].Click;
  Assert.AreEqual('move 1>1|', FCalls);
end;

procedure TAtlasCommitSplitFrameTests.MenuReportsCommands;
begin
  Assert.IsFalse(MenuItem(FFrame.TreeMenu, 'Nach oben').Enabled);
  Assert.IsFalse(MenuItem(FFrame.TreeMenu, 'Im Editor öffnen').Enabled);
  MenuItem(FFrame.TreeMenu, 'Nach unten').Click;
  Select(cSecondBlock);
  MenuItem(FFrame.TreeMenu, 'Nach oben').Click;
  MenuItem(FFrame.TreeMenu, 'Im Editor öffnen').Click;
  MenuItem(FFrame.TreeMenu, 'Nicht aufnehmen').Click;
  FFrame.GroupButton.Click;
  Assert.AreEqual(Format('shift 0 1|shift 1 -1|open 1|move 1>%d|group 1|', [cAtlasSplitSkipped]), FCalls);
  Select(cSkipped);
  Assert.IsFalse(MenuItem(FFrame.TreeMenu, 'Umbenennen').Enabled);
end;

procedure TAtlasCommitSplitFrameTests.WordsUpdateTree;
begin
  Select(cSecond);
  FFrame.Memo.Text := 'Anders';
  Assert.AreEqual('word 1 Anders|', FCalls);
  FView.Data.Groups[1].Title := 'Anders';
  FView.Data.Groups[1].Message := 'Anders';
  FFrame.SetWords(FView.Data, 1);
  Assert.AreEqual('2  Anders · 2 Blöcke · 2 Dateien', FFrame.Tree.Items[cSecond].Text);
  Assert.AreEqual('Anders', FFrame.Memo.Text);
end;

procedure TAtlasCommitSplitFrameTests.RenamesInMessage;
var
  mKey: Char;
begin
  FFrame.EditTitle(1);
  Assert.AreEqual('Nachricht zu Commit 2', FFrame.MemoCaption.Caption);
  Assert.AreEqual(4, Integer(FFrame.Memo.SelLength));
  Assert.IsTrue(FFrame.Memo.Focused);
  mKey := #13;
  FFrame.Memo.OnKeyPress(FFrame.Memo, mKey);
  Assert.IsTrue(FFrame.Tree.Focused);
end;

procedure TAtlasCommitSplitFrameTests.NoteIsShown;
begin
  Assert.IsFalse(FFrame.NoteLabel.Visible);
  FView.Note := TAtlasSplitNote.Create(TAtlasSplitNoteLevel.Warning, 'Achtung.');
  FFrame.ShowView(FView);
  Assert.IsTrue(FFrame.NoteLabel.Visible);
  Assert.AreEqual('Achtung.', FFrame.NoteLabel.Caption);
  Assert.IsTrue(FFrame.NoteLabel.Top >= FFrame.ApplyButton.Parent.Height, 'unter den Befehlen');
end;

procedure TAtlasCommitSplitFrameTests.MessageYieldsHeight;
var
  mHeight: Integer;
begin
  mHeight := FFrame.Memo.Parent.Height;
  FForm.ClientHeight := 280;
  Assert.IsTrue(FFrame.Memo.Parent.Height < mHeight, 'niedriger');
  Assert.IsTrue(FFrame.Memo.Parent.Height > 0, 'noch da');
  FForm.ClientHeight := 600;
  Assert.AreEqual(mHeight, FFrame.Memo.Parent.Height);
end;

procedure TAtlasCommitSplitFrameTests.UnboundIsSilent;
begin
  FFrame.Unbind;
  FFrame.ApplyButton.Click;
  FFrame.GroupButton.Click;
  FFrame.Memo.Text := 'x';
  MenuItem(FFrame.TreeMenu, 'Nicht aufnehmen').Click;
  Assert.AreEqual('', FCalls);
end;

end.
