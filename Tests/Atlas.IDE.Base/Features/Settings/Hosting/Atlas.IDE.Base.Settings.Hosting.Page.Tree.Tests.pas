unit Atlas.IDE.Base.Settings.Hosting.Page.Tree.Tests;

// Tests für den Baum der Optionsseite (#890): Bereiche, Knoten, Hauptschalter und ihre Sperren.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSettingsPageTreeTests = class
  public
    /// <summary>Baum links (#890): Bereiche, Unterpunkte, Seitenwechsel, Auswahl bis zum nächsten Öffnen.</summary>
    [Test]
    procedure TreeShowsAreasAndNodes;
    /// <summary>Wächter (#890): jede Einstellung auf ihrem Knoten, höchstens im Rahmen ihres Hauptschalters.</summary>
    [Test]
    procedure EveryBindingOnOneNode;
    /// <summary>#3554: Der Baum wird so breit wie sein längster Knoten (bis zur Obergrenze), nichts abgeschnitten.
    /// </summary>
    [Test]
    procedure TreeFitsLongestNode;
  end;

implementation

uses
  Atlas.IDE.Base.Settings.Hosting.Page.Tree,
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Base.Settings.Hosting.Page,
  System.StrUtils,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Atlas.IDE.Base.Settings.Hosting.Marks,
  Atlas.Vcl.Options.Group,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.IDE.Base.Settings.Hosting.Page.TestSupport;

{ TAtlasSettingsPageTreeTests }

/// <summary>Liegt AControl in AParent (oder ist es selbst)?</summary>
function Inside(AControl, AParent: TControl): Boolean;
begin
  while (AControl <> nil) and (AControl <> AParent) do
  begin
    AControl := AControl.Parent;
  end;
  Result := AControl <> nil;
end;
/// <summary>Nächster Rahmen über AControl; nil ohne.</summary>
function FrameAround(AControl: TControl): TAtlasSettingsGroup;
begin
  AControl := AControl.Parent;
  while (AControl <> nil) and not (AControl is TAtlasSettingsGroup) do
  begin
    AControl := AControl.Parent;
  end;
  Result := TAtlasSettingsGroup(AControl);
end;
/// <summary>#890: Bereiche oben im Baum in fester Reihenfolge; jede Seite hat Inhalt und keinen sichtbaren
/// Reiter.</summary>
procedure AssertTreeAreas(APage: TAtlasSettingsPage; const AAreas: TArray<TTreeNode>);
var
  mIndex: Integer;
begin
  Assert.AreEqual(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTabGeneral), AAreas[0].Text);
  Assert.AreEqual(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTabCompiler), AAreas[5].Text);
  Assert.AreEqual(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTabRules), AAreas[6].Text);
  // Ohne angemeldete Module nur die Bereiche von Base (#1456): Vervollständigung, Debuggen, Release-Build,
  // Willkommensseite und Issue-Tracker bringen die Module als Abschnitte mit.
  Assert.AreEqual(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTabCommands), AAreas[7].Text);
  Assert.AreEqual(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTabUndo), AAreas[10].Text);
  Assert.AreEqual(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTabUnitSearch), AAreas[11].Text);
  // Versionsverwaltung bringt das Modul als Abschnitt mit (#1905).
  Assert.AreEqual(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTabTeamFile), AAreas[12].Text);
  Assert.IsTrue(APage.Pages.PageCount > 12, 'Unterpunkte haben eigene Seiten');
  for mIndex := 0 to APage.Pages.PageCount - 1 do
  begin
    Assert.IsTrue(APage.Pages.Pages[mIndex].ControlCount > 0, APage.Pages.Pages[mIndex].Caption);
    Assert.IsFalse(APage.Pages.Pages[mIndex].TabVisible, APage.Pages.Pages[mIndex].Caption);
  end;
end;
procedure TAtlasSettingsPageTreeTests.TreeShowsAreasAndNodes;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mAreas: TArray<TTreeNode>;
  mNode: TTreeNode;
  mBreadcrumbs: TTabSheet;
begin
  // #890: Bereiche oben im Baum, Funktionen als Unterpunkte; jeder Knoten zeigt nur seine Seite.
  TAtlasSettingsPageTree.ForgetTreeState;
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    mAreas := TopLevelNodes(mPage);
    Assert.AreEqual(13, Integer(Length(mAreas)));
    AssertTreeAreas(mPage, mAreas);
    Assert.AreSame(mPage.Pages.Pages[0], mPage.Pages.ActivePage, 'erstes Öffnen: Allgemein');
    // Unterpunkt „Brotkrumenleiste“ unter „Editor“ mit ihren Einstellungen und nichts sonst.
    mBreadcrumbs := mPage.NodeSheet('editor.breadcrumbs');
    Assert.IsNotNull(mBreadcrumbs);
    Assert.AreEqual('editor.breadcrumbs', mPage.NodeOfSheet(mBreadcrumbs));
    Assert.AreSame(mBreadcrumbs, SheetOf(CheckOf(mPage, 'BreadcrumbsShowUnit')));
    Assert.AreNotSame(mBreadcrumbs, SheetOf(CheckOf(mPage, 'EditorStatusBar')));
    mNode := TreeNodeOf(mPage, mBreadcrumbs);
    Assert.IsNotNull(mNode, 'Knoten im Baum');
    Assert.AreEqual(1, mNode.Level);
    Assert.AreEqual(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsTabEditor), mNode.Parent.Text);
    mPage.Navigation.OnChange(mPage.Navigation, mAreas[10]);
    Assert.AreEqual('', mPage.NodeOfSheet(mPage.Pages.ActivePage), 'Hauptknoten zeigt den Bereich');
    mPage.Navigation.OnChange(mPage.Navigation, mNode);
    Assert.AreSame(mBreadcrumbs, mPage.Pages.ActivePage, 'Klick im Baum schaltet die Seite');
  finally
    mHost.Free;
  end;
  // Beim nächsten Öffnen dieselbe Seite, ihr Bereich aufgeklappt.
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    Assert.AreSame(mPage.NodeSheet('editor.breadcrumbs'), mPage.Pages.ActivePage, 'Auswahl gemerkt');
    Assert.IsNotNull(mPage.Navigation.Selected);
    Assert.IsTrue(mPage.Navigation.Selected.Parent.Expanded, 'Bereich aufgeklappt');
  finally
    mHost.Free;
    TAtlasSettingsPageTree.ForgetTreeState;
  end;
end;
procedure TAtlasSettingsPageTreeTests.TreeFitsLongestNode;
const
  // Wie im Baum: Vorgabe und Obergrenze der Spalte (logische Pixel).
  cDefaultWidth = 176;
  cMaxWidth = 280;
var
  mHost: TForm;
  mPage: TAtlasSettingsPage;
  mTree: TTreeView;
  mIndex: Integer;
  mNode: TTreeNode;
  mRight: Integer;
begin
  TAtlasSettingsPageTree.ForgetTreeState;
  mHost := TForm.CreateNew(nil);
  try
    mPage := TAtlasSettingsPage.Create(mHost);
    mPage.Parent := mHost;
    mPage.HandleNeeded;
    mTree := mPage.Navigation;
    Assert.IsTrue(mTree.Parent.Width >= mTree.ScaleValue(cDefaultWidth), 'nie schmaler als die Vorgabe');
    Assert.IsTrue(mTree.Parent.Width <= mTree.ScaleValue(cMaxWidth), 'höchstens die Obergrenze');
    if mTree.Parent.Width < mTree.ScaleValue(cMaxWidth) then
    begin
      mTree.Canvas.Font := mTree.Font;
      for mIndex := 0 to mTree.Items.Count - 1 do
      begin
        mNode := mTree.Items[mIndex];
        mRight := (mNode.Level + 1) * mTree.Indent + mTree.Canvas.TextWidth(mNode.Text);
        Assert.IsTrue(mRight <= mTree.ClientWidth, 'Knoten passt: ' + mNode.Text);
      end;
    end;
  finally
    mHost.Free;
    TAtlasSettingsPageTree.ForgetTreeState;
  end;
end;

procedure TAtlasSettingsPageTreeTests.EveryBindingOnOneNode;
var
  mPage: TAtlasSettingsPage;
  mIndex: Integer;
  mBinding: TAtlasSettingsBinding;
  mName, mKnown: string;
  mSheet: TTabSheet;
  mFrame: TAtlasSettingsGroup;
  mAncestors: TArray<string>;
begin
  // #890 Wächter: Jede Einstellung steht auf genau dem Knoten aus dem Schema und höchstens in einem Rahmen,
  // dem ihres Hauptschalters (oder eines seiner Vorfahren).
  mPage := TAtlasSettingsPage.Create(nil);
  try
    for mIndex := 0 to mPage.Marks.Count - 1 do
    begin
      mBinding := mPage.Marks.Bindings[mIndex];
      mKnown := '';
      for mName in mBinding.Names do
      begin
        if (mKnown = '') and mPage.Groups.Contains(mName) then
        begin
          mKnown := mName;
        end;
      end;
      if mKnown = '' then
      begin
        Continue;
      end;
      mSheet := SheetOf(mBinding.Control);
      Assert.IsNotNull(mSheet, mKnown);
      Assert.AreEqual(mPage.Groups.NodeOf(mKnown), mPage.NodeOfSheet(mSheet), mKnown);
      mFrame := FrameAround(mBinding.Control);
      // Ohne Rahmen (Einstellung ohne Hauptschalter, z. B. debug.hoverValues) ist nichts weiter zu prüfen.
      if (mFrame <> nil) and Inside(mBinding.Control, mFrame.Master) then
      begin
        mFrame := FrameAround(mFrame);
      end;
      if mFrame = nil then
      begin
        Continue;
      end;
      mAncestors := mPage.Groups.AncestorsOf(mKnown);
      Assert.AreNotEqual('', mFrame.MasterName, mKnown);
      Assert.IsTrue(MatchText(mFrame.MasterName, mAncestors), mKnown + ' in ' + mFrame.MasterName);
    end;
  finally
    mPage.Free;
  end;
end;
initialization
  TDUnitX.RegisterTestFixture(TAtlasSettingsPageTreeTests);

end.
