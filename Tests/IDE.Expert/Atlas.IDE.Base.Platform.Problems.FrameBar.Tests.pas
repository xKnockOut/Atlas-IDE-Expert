unit Atlas.IDE.Base.Platform.Problems.FrameBar.Tests;

// Fenster „Atlas-Prüfung“: Leiste anpassen (#3541). Untermenü an Leiste, Statuszeile und Liste, Häkchen je Element,
// Ausblenden und „Alle zeigen“, ausgeblendete Filter wirken neutral, ganz leere Leiste verschwindet, „Quelle“ ist
// ohne IDE-Fehler gesperrt.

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
    [Test]
    procedure ListMenuOffersTheSameAfterColumns;
    [Test]
    procedure EmptyBarDisappears;
  end;

implementation

uses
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

/// <summary>Eintrag mit der Beschriftung ACaption unter AParent.</summary>
function ItemOf(AParent: TMenuItem; const ACaption: string): TMenuItem;
var
  mIndex: Integer;
begin
  for mIndex := 0 to AParent.Count - 1 do
  begin
    if SameStr(StripHotkey(AParent.Items[mIndex].Caption), ACaption) then
    begin
      Exit(AParent.Items[mIndex]);
    end;
  end;
  Result := nil;
end;

procedure Click(AParent: TMenuItem; const ACaption: string);
var
  mItem: TMenuItem;
begin
  mItem := ItemOf(AParent, ACaption);
  Assert.IsNotNull(mItem, ACaption);
  mItem.Click;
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
    mSub := ItemOf(mFrame.BarMenu.Items, 'Leiste anpassen');
    Assert.IsNotNull(mSub);
    mFrame.BarMenu.OnPopup(mFrame.BarMenu);
    Assert.IsTrue(ItemOf(mSub, 'Info').Checked);
    Assert.IsFalse(ItemOf(mSub, 'Quelle (Atlas und IDE)').Enabled, 'ohne IDE-Fehler gibt es keine Quelle');
    Click(mSub, 'Info');
    Click(mSub, 'Statuszeile');
    Click(mSub, 'Bereich');
    Assert.IsFalse(mFrame.KindButton(TAtlasFindingKind.Info).Visible);
    Assert.IsTrue(mFrame.KindButton(TAtlasFindingKind.Error).Visible);
    Assert.IsFalse(mFrame.StatusLabel.Visible);
    Assert.IsFalse(mFrame.ScopeBox.Visible);
    Assert.AreEqual('scope,info,status', mFrame.HiddenControlsText);
    Assert.AreEqual(3, mLayout, 'jede Änderung im Menü wird gespeichert');
    mFrame.BarMenu.OnPopup(mFrame.BarMenu);
    Assert.IsFalse(ItemOf(mSub, 'Info').Checked);
    Click(mSub, 'Alle zeigen');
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
    Assert.IsTrue(mFrame.FilterEdit.Visible);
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
    Assert.IsFalse(ItemOf(mFrame.ListBarItem, 'Live-Anzeige').Checked);
    Assert.IsTrue(ItemOf(mFrame.ListBarItem, 'Filter').Checked);
    Click(mFrame.ListBarItem, 'Live-Anzeige');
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
    mFrame.ApplyBarSettings('scope,error,warning,info,category,groupBy,openFirst,filter,source,live');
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
