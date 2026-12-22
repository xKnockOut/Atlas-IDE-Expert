/// <summary>Tests des Kontextmenüs am Baum im Fenster „Atlas-Tests“: Handler je Eintrag, Sperren und
/// Sichtbarkeit.</summary>
unit Atlas.IDE.Tests.Testing.Hosting.SeriesMenu.Tests;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.ComCtrls,
  Vcl.Menus,
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Contract.Explorer;

type
  /// <summary>Menü an einem Baum ohne Fenster.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TSeriesMenuTests = class
  private
    /// <summary>Baum, an dem das Menü hängt; ihm gehört das Menü.</summary>
    FTree: TTreeView;
    /// <summary>Gerufene Handler in ihrer Reihenfolge.</summary>
    FCalls: TStringList;
    /// <summary>Läuft gerade etwas?</summary>
    FRunning: Boolean;
    /// <summary>Sind beide Suchen (#3932, #4003) eingeschaltet?</summary>
    FSearches: Boolean;
    /// <summary>Handler, die ihren Namen in FCalls schreiben.</summary>
    function Handlers: TAtlasTestsSeriesHandlers;
    /// <summary>Handler, der AName in FCalls schreibt.</summary>
    function Noted(const AName: string): TProc;
    /// <summary>Rechtsklick auf den Baum: stellt die Einträge auf den jetzigen Stand.</summary>
    procedure OpenMenu;
    /// <summary>Eintrag mit der Beschriftung ACaption im Menü des Baums; nil ohne.</summary>
    function Item(const ACaption: string): TMenuItem;
    /// <summary>Beschriftung der Suche nach dem Commit.</summary>
    function CommitCaption: string;
    /// <summary>Beschriftung der Suche unter den eigenen Änderungen.</summary>
    function ChangeCaption: string;
  public
    /// <summary>Baum und Menü anlegen, beide Suchen an, nichts läuft.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Baum freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Jeder Eintrag ruft seinen eigenen Handler.</summary>
    [Test]
    procedure ItemsCallTheirHandlers;
    /// <summary>Während einer Suche bleibt nur Abbrechen.</summary>
    [Test]
    procedure RunningLeavesOnlyCancel;
    /// <summary>Ausgeschaltete Suchen fehlen.</summary>
    [Test]
    procedure SwitchedOffSearchesAreHidden;
    /// <summary>Hat der Baum schon ein Menü, hängen die Einträge unter einem Strich daran.</summary>
    [Test]
    procedure EntriesMoveIntoForeignMenu;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Tests.Testing.Hosting.Texts,
  Atlas.IDE.Tests.Testing.Hosting.SeriesMenu;

{ TSeriesMenuTests }

procedure TSeriesMenuTests.Setup;
begin
  FRunning := False;
  FSearches := True;
  FCalls := TStringList.Create;
  FTree := TTreeView.Create(nil);
  TAtlasTestsSeriesMenu.Attach(FTree, Handlers);
end;

procedure TSeriesMenuTests.TearDown;
begin
  FreeAndNil(FTree);
  FreeAndNil(FCalls);
end;

function TSeriesMenuTests.Noted(const AName: string): TProc;
var
  mName: string;
begin
  mName := AName;
  Result :=
    procedure
    begin
      FCalls.Add(mName);
    end;
end;

function TSeriesMenuTests.Handlers: TAtlasTestsSeriesHandlers;
var
  mSearches: TFunc<Boolean>;
begin
  mSearches :=
    function: Boolean
    begin
      Result := FSearches;
    end;
  Result := Default(TAtlasTestsSeriesHandlers);
  Result.OnRepeat := Noted('repeat');
  Result.OnCancel := Noted('cancel');
  Result.OnBreakingCommit := Noted('commit');
  Result.OnBreakingChange := Noted('change');
  Result.OnByCause := Noted('cause');
  Result.BreakingCommit := mSearches;
  Result.BreakingChange := mSearches;
  Result.Running :=
    function: Boolean
    begin
      Result := FRunning;
    end;
end;

procedure TSeriesMenuTests.OpenMenu;
var
  mHandled: Boolean;
begin
  mHandled := False;
  FTree.OnContextPopup(FTree, Point(0, 0), mHandled);
end;

function TSeriesMenuTests.Item(const ACaption: string): TMenuItem;
var
  mIndex: Integer;
begin
  for mIndex := 0 to FTree.PopupMenu.Items.Count - 1 do
  begin
    if FTree.PopupMenu.Items[mIndex].Caption = ACaption then
    begin
      Exit(FTree.PopupMenu.Items[mIndex]);
    end;
  end;
  Result := nil;
end;

function TSeriesMenuTests.CommitCaption: string;
begin
  Result := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BreakingCommitCommand);
end;

function TSeriesMenuTests.ChangeCaption: string;
begin
  Result := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.BreakingChangeCommand);
end;

procedure TSeriesMenuTests.ItemsCallTheirHandlers;
begin
  OpenMenu;
  Item(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.SeriesMenuRepeat)).Click;
  Item(CommitCaption).Click;
  Item(ChangeCaption).Click;
  Item(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerByCause)).Click;
  // Ohne Handler geschieht nichts.
  Item(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.TracesMenu)).Click;
  Assert.AreEqual('repeat,commit,change,cause', FCalls.CommaText);
end;

procedure TSeriesMenuTests.RunningLeavesOnlyCancel;
begin
  FRunning := True;
  OpenMenu;
  Assert.IsFalse(Item(CommitCaption).Enabled, 'Commit');
  Assert.IsFalse(Item(ChangeCaption).Enabled, 'Änderungen');
  Assert.IsTrue(Item(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.SeriesCancelCommand)).Enabled);
  FRunning := False;
  OpenMenu;
  Assert.IsTrue(Item(CommitCaption).Enabled);
  Assert.IsFalse(Item(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.SeriesCancelCommand)).Enabled);
end;

procedure TSeriesMenuTests.SwitchedOffSearchesAreHidden;
begin
  OpenMenu;
  Assert.IsTrue(Item(CommitCaption).Visible and Item(ChangeCaption).Visible);
  FSearches := False;
  OpenMenu;
  Assert.IsFalse(Item(CommitCaption).Visible, 'Commit');
  Assert.IsFalse(Item(ChangeCaption).Visible, 'Änderungen');
end;

procedure TSeriesMenuTests.EntriesMoveIntoForeignMenu;
var
  mForeign: TPopupMenu;
begin
  mForeign := TPopupMenu.Create(FTree);
  FTree.PopupMenu := mForeign;
  OpenMenu;
  Assert.IsTrue(FTree.PopupMenu = mForeign, 'fremdes Menü bleibt');
  Assert.IsTrue(Item('-').Visible, 'Strich');
  Item(CommitCaption).Click;
  Assert.AreEqual('commit', FCalls.CommaText);
  TAtlasTestsSeriesMenu.Detach(FTree);
  Assert.AreEqual(0, Integer(mForeign.Items.Count), 'nach dem Lösen leer');
end;

end.
