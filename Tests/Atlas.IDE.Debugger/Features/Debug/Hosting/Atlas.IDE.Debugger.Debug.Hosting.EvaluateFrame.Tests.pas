unit Atlas.IDE.Debugger.Debug.Hosting.EvaluateFrame.Tests;

// Fenster „Auswerten“ (#784), Oberfläche (Text im Baum: EvaluateTree.Tests):
// Ansichten unten (Text mit sichtbaren Steuerzeichen, Zeilen aus „.Text“,
// JSON, Hex, Hinweis bei unpassender Ansicht), Baum mit Platzhalter zum Aufklappen und Kindern aus
// Teilen, Enter/Strg+Enter im Eingabefeld, Entf auf einem Feld entfernt die
// ganze Zeile, Knopf „Festheften“ bzw. „Lösen“, Tastenhilfe passt ihre Höhe der
// Breite an (kein leerer Streifen unten, Baum wächst mit), Reihenfolge der Knöpfe, „Tabelle …“ erscheint, sobald
// die IDE-Schicht den Hook nach dem Anlegen setzt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugEvaluateFrameTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure DetailViews;
    [Test]
    procedure TreeWithPlaceholderAndParts;
    [Test]
    procedure InputKeys;
    [Test]
    procedure DeleteRemovesWholeRow;
    [Test]
    procedure PinCaption;
    [Test]
    procedure KeysFollowWidth;
    [Test]
    procedure ButtonOrder;
    [Test]
    procedure TableButtonFollowsHook;
    [Test]
    procedure LinesStayPendingUntilAnswer;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.IDE.Debugger.Debug.Internals.Evaluate,
  Atlas.IDE.Debugger.Debug.Contract.Evaluate,
  Atlas.IDE.Debugger.Debug.Hosting.EvaluatePanels,
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateTexts,
  Atlas.IDE.Debugger.Debug.Hosting.EvaluateFrame,
  Atlas.Tests.DebugLogic;

{ TAtlasDebugEvaluateFrameTests }

procedure TAtlasDebugEvaluateFrameTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasDebugEvaluateFrameTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasDebugEvaluateFrameTests.DetailViews;
var
  mList: IAtlasEvalList;
  mNode: IAtlasEvalNode;
  mUnfit: Boolean;
begin
  mList := TAtlasEvalList.Create;
  try
    Assert.AreEqual('Eine Zeile wählen, um ihren Wert zu sehen.',
      TAtlasEvalDetailPanel.DetailText(TestDebugLogic, nil, TAtlasEvalView.Text, False, '', mUnfit));
    mNode := mList.Add('S');
    mList.SetResult(mNode, True, '''a''#9''b''');
    Assert.AreEqual('a'#$2192'b', TAtlasEvalDetailPanel.DetailText(TestDebugLogic, mNode, TAtlasEvalView.Text, False, '', mUnfit));
    Assert.IsFalse(mUnfit);
    TAtlasEvalDetailPanel.DetailText(TestDebugLogic, mNode, TAtlasEvalView.Hex, False, '', mUnfit);
    Assert.IsTrue(mUnfit, 'String ist keine Zahl');
    Assert.AreEqual('eins' + sLineBreak + 'zwei', TAtlasEvalDetailPanel.DetailText(TestDebugLogic, mNode, TAtlasEvalView.Lines,
      True, '''eins''#13#10''zwei''#13#10', mUnfit), 'Zeilen aus .Text');
    Assert.IsFalse(mUnfit);
    Assert.IsTrue(TAtlasEvalDetailPanel.DetailText(TestDebugLogic, mNode, TAtlasEvalView.Lines, False, 'E2003', mUnfit)
      .StartsWith('Keine Zeilen: „S.Text“ ließ sich nicht auswerten (E2003).'));
    Assert.IsTrue(mUnfit);
    mList.SetResult(mNode, True, '''{"a":1}''');
    Assert.AreEqual('{' + sLineBreak + '  "a": 1' + sLineBreak + '}',
      TAtlasEvalDetailPanel.DetailText(TestDebugLogic, mNode, TAtlasEvalView.Json, False, '', mUnfit));
    mList.SetResult(mNode, True, '255');
    Assert.AreEqual('$000000FF (255)', TAtlasEvalDetailPanel.DetailText(TestDebugLogic, mNode, TAtlasEvalView.Hex, False, '',
      mUnfit));
  finally
    mList := nil;
  end;
end;

procedure TAtlasDebugEvaluateFrameTests.TreeWithPlaceholderAndParts;
var
  mHost: TForm;
  mFrame: TAtlasDebugEvaluateFrame;
  mList: IAtlasEvalList;
  mNode: IAtlasEvalNode;
  mExpanded: string;
begin
  mExpanded := '';
  mList := TAtlasEvalList.Create;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasDebugEvaluateFrame.Create(mHost);
    mFrame.Debug := TestDebugLogic;
    mFrame.Parent := mHost;
    mFrame.HandleNeeded;
    mFrame.Hooks.Expand :=
      procedure(ANode: IAtlasEvalNode)
      begin
        mExpanded := ANode.Key;
      end;
    mNode := mList.Add('Self');
    mList.SetResult(mNode, True, '(FName: ''Meier''; FCount: 3)');
    mList.SetResult(mList.Add('Zahl'), True, '7');
    mFrame.SetList(mList);
    Assert.AreEqual(3, Integer(mFrame.Tree.Items.Count), 'Self, Platzhalter, Zahl');
    Assert.AreEqual('Self = (FName: ''Meier''; FCount: 3)', mFrame.Tree.Items[0].Text);
    mFrame.Tree.Items[0].Expand(False);
    Assert.AreEqual('Self', mExpanded, 'Felder holt die IDE-Schicht');
    Assert.IsTrue(mNode.Expanded);
    mList.SetParts(mNode);
    mFrame.Refresh;
    Assert.AreEqual(4, Integer(mFrame.Tree.Items.Count));
    Assert.AreEqual('FName = ''Meier''', mFrame.Tree.Items[1].Text);
    Assert.IsTrue(mFrame.Tree.Items[0].Expanded);
    mFrame.Tree.Items[1].Selected := True;
    Assert.AreEqual('Meier', mFrame.Detail.Memo.Text);
    Assert.IsFalse(mFrame.Detail.ModifyButton.Enabled, 'Teil ohne Ausdruck');
    mFrame.SetList(nil);
  finally
    mHost.Free;
    mList := nil;
  end;
  mExpanded := '';
end;

procedure TAtlasDebugEvaluateFrameTests.InputKeys;
var
  mHost: TForm;
  mFrame: TAtlasDebugEvaluateFrame;
  mAdded, mPinned: string;
  mKey: Word;
begin
  mAdded := '';
  mPinned := '';
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasDebugEvaluateFrame.Create(mHost);
    mFrame.Debug := TestDebugLogic;
    mFrame.Parent := mHost;
    mFrame.HandleNeeded;
    mFrame.Hooks.Add :=
      procedure(AExpression: string)
      begin
        mAdded := AExpression;
      end;
    mFrame.Hooks.PinExpression :=
      procedure(AExpression: string)
      begin
        mPinned := AExpression;
      end;
    mFrame.InputBar.Input.Text := ' Kunde.Name ';
    mKey := VK_RETURN;
    mFrame.InputBar.Input.OnKeyDown(mFrame.InputBar.Input, mKey, []);
    Assert.AreEqual('Kunde.Name', mAdded);
    Assert.AreEqual('', mFrame.InputBar.Input.Text, 'Feld leer für den nächsten');
    mFrame.InputBar.Input.Text := 'Liste.Count';
    mKey := VK_RETURN;
    mFrame.InputBar.Input.OnKeyDown(mFrame.InputBar.Input, mKey, [ssCtrl]);
    Assert.AreEqual('Liste.Count', mPinned);
    mAdded := '';
    mKey := VK_RETURN;
    mFrame.InputBar.Input.OnKeyDown(mFrame.InputBar.Input, mKey, []);
    Assert.AreEqual('', mAdded, 'leer fügt nichts an');
  finally
    mHost.Free;
  end;
  mAdded := '';
  mPinned := '';
end;

procedure TAtlasDebugEvaluateFrameTests.DeleteRemovesWholeRow;
var
  mHost: TForm;
  mFrame: TAtlasDebugEvaluateFrame;
  mList: IAtlasEvalList;
  mNode: IAtlasEvalNode;
  mDeleted: string;
  mKey: Word;
begin
  mDeleted := '';
  mList := TAtlasEvalList.Create;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasDebugEvaluateFrame.Create(mHost);
    mFrame.Debug := TestDebugLogic;
    mFrame.Parent := mHost;
    mFrame.HandleNeeded;
    mFrame.Hooks.Delete :=
      procedure(ANode: IAtlasEvalNode)
      begin
        mDeleted := ANode.Key;
      end;
    mNode := mList.Add('P');
    mList.SetResult(mNode, True, '(X: 1; Y: 2)');
    mNode.Expanded := True;
    mList.SetParts(mNode);
    mFrame.SetList(mList);
    mFrame.Tree.Items[2].Selected := True;
    mKey := VK_DELETE;
    mFrame.Tree.OnKeyDown(mFrame.Tree, mKey, []);
    Assert.AreEqual('P', mDeleted);
    mFrame.SetList(nil);
  finally
    mHost.Free;
    mList := nil;
  end;
  mDeleted := '';
end;

procedure TAtlasDebugEvaluateFrameTests.PinCaption;
var
  mHost: TForm;
  mFrame: TAtlasDebugEvaluateFrame;
  mList: IAtlasEvalList;
begin
  mList := TAtlasEvalList.Create;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasDebugEvaluateFrame.Create(mHost);
    mFrame.Debug := TestDebugLogic;
    mFrame.Parent := mHost;
    mFrame.HandleNeeded;
    mList.Add('A').Pinned := True;
    mList.Add('B');
    mFrame.SetList(mList);
    mFrame.Tree.Items[0].Selected := True;
    Assert.AreEqual('Lösen', mFrame.Detail.PinButton.Caption);
    mFrame.Tree.Items[1].Selected := True;
    Assert.AreEqual('Festheften', mFrame.Detail.PinButton.Caption);
    mFrame.SetList(nil);
  finally
    mHost.Free;
    mList := nil;
  end;
end;

procedure TAtlasDebugEvaluateFrameTests.KeysFollowWidth;
var
  mHost: TForm;
  mFrame: TAtlasDebugEvaluateFrame;
  mWide, mTree: Integer;
begin
  mHost := TForm.CreateNew(nil);
  try
    mHost.ClientWidth := 900;
    mHost.ClientHeight := 600;
    mFrame := TAtlasDebugEvaluateFrame.Create(mHost);
    mFrame.Debug := TestDebugLogic;
    mFrame.Parent := mHost;
    mFrame.Align := alClient;
    mFrame.HandleNeeded;
    mWide := mFrame.Keys.Height;
    Assert.IsTrue(mWide > 0, 'Tastenhilfe sichtbar');
    mHost.ClientWidth := 200;
    Assert.IsTrue(mFrame.Keys.Height > mWide, 'schmal: mehr Zeilen');
    mHost.ClientWidth := 900;
    Assert.AreEqual(mWide, mFrame.Keys.Height, 'wieder breit: wieder eine Zeile, kein leerer Streifen');
    // Höher: Der Baum bekommt den ganzen Zuwachs.
    mTree := mFrame.Tree.Height;
    mHost.ClientHeight := 800;
    Assert.AreEqual(mTree + 200, mFrame.Tree.Height, 'Baum wächst mit');
    Assert.AreEqual(mHost.ClientHeight, mFrame.Keys.Top + mFrame.Keys.Height +
      mFrame.Keys.Margins.Bottom, 'Tastenhilfe schließt unten ab');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasDebugEvaluateFrameTests.ButtonOrder;
var
  mHost: TForm;
  mFrame: TAtlasDebugEvaluateFrame;
  mKind: TAtlasEvalView;
begin
  mHost := TForm.CreateNew(nil);
  try
    mHost.ClientWidth := 900;
    mFrame := TAtlasDebugEvaluateFrame.Create(mHost);
    mFrame.Debug := TestDebugLogic;
    mFrame.Parent := mHost;
    mFrame.Align := alClient;
    mFrame.HandleNeeded;
    // Ein unsichtbares Fenster legt die Leiste nicht an, dann richtet sie sich nicht neu aus.
    mFrame.Detail.Bar.HandleNeeded;
    mFrame.Detail.Bar.Realign;
    // Links Text, Zeilen, JSON, Hex; rechts Ändern, Festheften, IDE-Dialog (IDE-Dialog ganz rechts).
    for mKind := Low(TAtlasEvalView) to Pred(High(TAtlasEvalView)) do
    begin
      Assert.IsTrue(mFrame.Detail.ViewButtons[mKind].Left < mFrame.Detail.ViewButtons[Succ(mKind)].Left,
        'Ansichten in Reihenfolge');
    end;
    Assert.IsTrue(mFrame.Detail.ViewButtons[TAtlasEvalView.Text].Left < mFrame.Detail.ModifyButton.Left,
      'Ansichten links von Ändern');
    Assert.IsTrue(mFrame.Detail.ModifyButton.Left < mFrame.Detail.PinButton.Left, 'Ändern vor Festheften');
    Assert.IsTrue(mFrame.Detail.PinButton.Left < mFrame.Detail.IdeDialogButton.Left, 'Festheften vor IDE-Dialog');
    Assert.IsTrue(mFrame.Detail.IdeDialogButton.Left + mFrame.Detail.IdeDialogButton.Width <=
      mFrame.Detail.Bar.ClientWidth, 'innerhalb der Leiste');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasDebugEvaluateFrameTests.TableButtonFollowsHook;
var
  mHost: TForm;
  mFrame: TAtlasDebugEvaluateFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasDebugEvaluateFrame.Create(mHost);
    mFrame.Debug := TestDebugLogic;
    mFrame.Parent := mHost;
    mFrame.HandleNeeded;
    Assert.IsFalse(mFrame.Detail.TableButton.Visible, 'ohne Hook kein Knopf');
    // Die IDE-Schicht setzt die Hooks erst nach dem Anlegen des Frames.
    mFrame.Hooks.Table :=
      procedure(ANode: IAtlasEvalNode)
      begin
      end;
    mFrame.HooksChanged;
    Assert.IsTrue(mFrame.Detail.TableButton.Visible, 'Hook gesetzt: Knopf da');
    mFrame.Hooks.Table := nil;
    mFrame.HooksChanged;
    Assert.IsFalse(mFrame.Detail.TableButton.Visible, 'Hook gelöscht: Knopf weg');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasDebugEvaluateFrameTests.LinesStayPendingUntilAnswer;
var
  mHost: TForm;
  mFrame: TAtlasDebugEvaluateFrame;
  mList: IAtlasEvalList;
  mNode: IAtlasEvalNode;
  mAsked: Integer;
  mPending: string;
begin
  mAsked := 0;
  mList := TAtlasEvalList.Create;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasDebugEvaluateFrame.Create(mHost);
    mFrame.Debug := TestDebugLogic;
    mFrame.Parent := mHost;
    mFrame.HandleNeeded;
    mFrame.Hooks.Lines :=
      procedure(ANode: IAtlasEvalNode)
      begin
        Inc(mAsked);
      end;
    mNode := mList.Add('S');
    mList.SetResult(mNode, True, '''a''');
    mFrame.SetList(mList);
    mFrame.Select(mNode.Key);
    mFrame.Detail.SetView(TAtlasEvalView.Lines);
    mPending := TAtlasEvaluateStrings.Text(TAtlasEvaluateTextId.DebugEvaluatePending);
    Assert.AreEqual(mPending, string(mFrame.Detail.Memo.Text));
    mFrame.Refresh;
    Assert.AreEqual(mPending, string(mFrame.Detail.Memo.Text), 'andere Zeilen neu gezeichnet, noch keine Antwort');
    Assert.AreEqual(1, mAsked, 'nicht erneut gefragt');
    mFrame.Detail.CancelLines;
    Assert.AreNotEqual(mPending, string(mFrame.Detail.Memo.Text), 'Programm läuft weiter, keine Antwort mehr');
    Assert.AreEqual(1, mAsked, 'ohne Halt nicht neu gefragt');
    mFrame.Detail.SetLines(mNode.Key, True, '''eins''#13#10''zwei''');
    Assert.AreEqual('eins' + sLineBreak + 'zwei', string(mFrame.Detail.Memo.Text));
  finally
    mHost.Free;
    mNode := nil;
    mList := nil;
    mPending := '';
  end;
end;

end.