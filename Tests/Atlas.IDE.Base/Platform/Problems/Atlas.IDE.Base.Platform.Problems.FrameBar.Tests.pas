unit Atlas.IDE.Base.Platform.Problems.FrameBar.Tests;

// Fenster „Atlas-Prüfung“: Leiste anpassen (#3541) über TAtlasBarCustomizer. Untermenü an Leiste, Statuszeile
// und Liste, Häkchen je Element, Ausblenden und „Alle zeigen“, ausgeblendete Filter wirken neutral, ganz leere
// Leiste verschwindet, „Quelle“ ist ohne IDE-Fehler gesperrt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  TAtlasProblemsFrameBarTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MenuHidesAndShowsElements;
    [Test]
    procedure HiddenFilterShowsEverything;
    /// <summary>Der Schalter „Nur neu“ lässt sich wie jedes Element der Leiste ausblenden.</summary>
    [Test]
    procedure NewCodeSwitchCanBeHidden;
    [Test]
    procedure ListMenuOffersTheSameAfterColumns;
    [Test]
    procedure EmptyBarDisappears;
  end;

implementation

uses
  Atlas.Tests.MenuItems,
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Findings,
  Atlas.IDE.Base.Platform.Problems.Frame;

function Problem(ALine: Integer; const ACode: string; ASeverity: TAtlasProblemSeverity): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.StartLine := ALine;
  Result.EndLine := ALine;
  Result.Source := 'Atlas';
  Result.Code := ACode;
  Result.Message := 'Meldung ' + ACode;
  Result.Severity := ASeverity;
  Result.Category := 'bug';
end;

function NewFrame(AHost: TForm): TAtlasProblemsFrame;
begin
  Result := TAtlasProblemsFrame.Create(AHost);
  Result.Parent := AHost;
  Result.ApplySettings(TAtlasFindingScope.Group, TAtlasFindingGrouping.None, '', False);
  Result.SetFindings(TAtlasFindings.FromProblems('C:\P\Kunde.pas', [
    Problem(3, 'empty-except', TAtlasProblemSeverity.Warning),
    Problem(5, 'syntax', TAtlasProblemSeverity.Error)], nil), 'C:\P\Kunde.pas', nil);
end;

{ TAtlasProblemsFrameBarTests }

procedure TAtlasProblemsFrameBarTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasProblemsFrameBarTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasProblemsFrameBarTests.MenuHidesAndShowsElements;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
  mSub: TMenuItem;
  mLayout: Integer;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mLayout := 0;
    mFrame.OnLayout :=
      procedure
      begin
        Inc(mLayout);
      end;
    Assert.AreSame(mFrame.BarMenu, mFrame.StatusLabel.PopupMenu, 'Rechtsklick auf die Statuszeile');
    mSub := TAtlasTestMenus.ItemOf(mFrame.BarMenu.Items, 'Leiste anpassen');
    Assert.IsNotNull(mSub);
    Assert.IsTrue(TAtlasTestMenus.ItemOf(mSub, 'Info').Checked);
    Assert.IsFalse(TAtlasTestMenus.ItemOf(mSub, 'Quelle (Atlas und IDE)').Enabled,
      'ohne IDE-Fehler gibt es keine Quelle');
    TAtlasTestMenus.Click(mSub, 'Info');
    TAtlasTestMenus.Click(mSub, 'Statuszeile');
    TAtlasTestMenus.Click(mSub, 'Bereich');
    Assert.IsFalse(mFrame.KindButton(TAtlasFindingKind.Info).Visible);
    Assert.IsTrue(mFrame.KindButton(TAtlasFindingKind.Error).Visible);
    Assert.IsFalse(mFrame.StatusLabel.Visible);
    Assert.IsFalse(mFrame.ScopeBox.Visible);
    Assert.AreEqual('scope,info,status', mFrame.HiddenControlsText);
    Assert.AreEqual(3, mLayout, 'jede Änderung im Menü wird gespeichert');
    Assert.IsFalse(TAtlasTestMenus.ItemOf(mSub, 'Info').Checked);
    TAtlasTestMenus.Click(mSub, 'Alle zeigen');
    Assert.AreEqual('', mFrame.HiddenControlsText);
    Assert.IsTrue(mFrame.KindButton(TAtlasFindingKind.Info).Visible);
    Assert.IsTrue(mFrame.StatusLabel.Visible);
    Assert.IsTrue(mFrame.ScopeBox.Visible);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameBarTests.HiddenFilterShowsEverything;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
  mLayout: Integer;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mLayout := 0;
    mFrame.OnLayout :=
      procedure
      begin
        Inc(mLayout);
      end;
    mFrame.KindButton(TAtlasFindingKind.Warning).Down := False;
    mFrame.KindButton(TAtlasFindingKind.Warning).OnClick(mFrame.KindButton(TAtlasFindingKind.Warning));
    mFrame.FilterEdit.Text := 'syntax';
    Assert.AreEqual(1, Integer(mFrame.List.Items.Count));
    // Ausgeblendet filtern Art und Textfilter nicht mehr und stehen auf ihrer Vorgabe.
    mFrame.ApplyBarSettings('warning,filter');
    Assert.AreEqual(2, Integer(mFrame.List.Items.Count));
    Assert.IsTrue(mFrame.KindButton(TAtlasFindingKind.Warning).Down);
    Assert.AreEqual('', mFrame.FilterEdit.Text);
    Assert.AreEqual(0, mLayout, 'Übernehmen der Einstellungen meldet nichts');
    mFrame.ApplyBarSettings('');
    Assert.AreEqual(2, Integer(mFrame.List.Items.Count));
    Assert.IsTrue(mFrame.FilterEdit.Parent.Visible);
    // „Quelle“ bleibt ausgeblendet, auch wenn die IDE-Fehler danach neu eingeschaltet werden.
    mFrame.ShowIdeErrors := True;
    Assert.IsTrue(mFrame.OriginBox.Visible);
    mFrame.ApplyBarSettings('source');
    Assert.IsFalse(mFrame.OriginBox.Visible);
    mFrame.ShowIdeErrors := False;
    mFrame.ShowIdeErrors := True;
    mFrame.ApplyBarSettings('source');
    Assert.IsFalse(mFrame.OriginBox.Visible);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameBarTests.NewCodeSwitchCanBeHidden;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
  mSub: TMenuItem;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mSub := TAtlasTestMenus.ItemOf(mFrame.BarMenu.Items, 'Leiste anpassen');
    Assert.IsNotNull(TAtlasTestMenus.ItemOf(mSub, 'Nur neu'));
    TAtlasTestMenus.Click(mSub, 'Nur neu');
    Assert.IsFalse(mFrame.NewCodeBar.Visible);
    Assert.AreEqual('newCode', mFrame.HiddenControlsText);
    TAtlasTestMenus.Click(mSub, 'Alle zeigen');
    Assert.IsTrue(mFrame.NewCodeBar.Visible);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameBarTests.ListMenuOffersTheSameAfterColumns;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
  mIndex: Integer;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mIndex := mFrame.Menu.Items.IndexOf(mFrame.ListBarItem);
    Assert.AreEqual('Spalten', StripHotkey(mFrame.Menu.Items[mIndex - 1].Caption));
    mFrame.ApplyBarSettings('live');
    mFrame.Menu.OnPopup(mFrame.Menu);
    Assert.IsFalse(TAtlasTestMenus.ItemOf(mFrame.ListBarItem, 'Live-Anzeige').Checked);
    Assert.IsTrue(TAtlasTestMenus.ItemOf(mFrame.ListBarItem, 'Filter').Checked);
    TAtlasTestMenus.Click(mFrame.ListBarItem, 'Live-Anzeige');
    Assert.IsTrue(mFrame.LiveLabel.Visible);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasProblemsFrameBarTests.EmptyBarDisappears;
var
  mHost: TForm;
  mFrame: TAtlasProblemsFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mFrame.ApplyBarSettings('scope,newCode,error,warning,info,category,groupBy,openFirst,filter,source,live');
    Assert.IsFalse(mFrame.ScopeBox.Parent.Visible, 'ohne sichtbares Element keine Leiste');
    Assert.IsTrue(mFrame.StatusLabel.Visible);
    mFrame.ApplyBarSettings('status');
    Assert.IsTrue(mFrame.ScopeBox.Parent.Visible);
    Assert.IsFalse(mFrame.StatusLabel.Visible);
  finally
    mHost.Free;
  end;
end;

end.
