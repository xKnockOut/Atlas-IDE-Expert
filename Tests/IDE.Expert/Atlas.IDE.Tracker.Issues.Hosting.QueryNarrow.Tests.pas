/// <summary>Tests der Zeile „Zusätzlich filtern“ (#2438).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryNarrow.Tests;

interface

uses
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Hosting.QueryNarrow;

type
  /// <summary>Öffnen, anwenden, aufheben und dem Stand der Quelle folgen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssuesNarrowBarTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Besitzer der Steuerelemente.</summary>
    FHost: TForm;
    /// <summary>Geprüfte Zeile.</summary>
    FBar: TAtlasIssuesNarrowBar;
    /// <summary>Werkzeuge der Quelle.</summary>
    FTools: IAtlasIssuesTools;
    /// <summary>Stand der Ansicht.</summary>
    FView: TAtlasIssuesView;
    /// <summary>Was die Zeile gemeldet hat, je mit Semikolon.</summary>
    FSeen: string;
    /// <summary>Aktionen, die FSeen füllen; Changed bringt den Stand FView in die Zeile.</summary>
    function Actions: TAtlasIssuesNarrowActions;
    /// <summary>Taste AKey im Eingabefeld.</summary>
    procedure Press(AKey: Word);
  public
    /// <summary>Deutsche Texte, verborgene Zeile auf einem Formular.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Enter wendet den getippten Text an, die Zeile bleibt.</summary>
    [Test]
    procedure EnterAppliesTheFilter;
    /// <summary>Esc hebt den geltenden Filter auf und schließt die Zeile.</summary>
    [Test]
    procedure EscapeClearsAndCloses;
    /// <summary>Ein Filter von anderswo öffnet die Zeile; ein anderes Projekt leert sie.</summary>
    [Test]
    procedure FollowsTheSource;
    /// <summary>Getipptes bleibt stehen, solange sich der geltende Filter nicht ändert.</summary>
    [Test]
    procedure KeepsWhatIsTyped;
    /// <summary>Ein anderes Projekt schließt die offene Zeile und verwirft Getipptes, auch wenn beide keinen Filter
    /// haben.</summary>
    [Test]
    procedure OtherProjectStartsClean;
    /// <summary>Bei „Alle“ gibt es die Zeile nicht.</summary>
    [Test]
    procedure HiddenWithoutOneTracker;
    /// <summary>Das Feld fragt beim Tracker des gezeigten Projekts.</summary>
    [Test]
    procedure AssistAsksTheShownTracker;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.TestSupport;

type
  /// <summary>Werkzeuge mit fester Hilfe und festem Tracker.</summary>
  TFakeTools = class(TInterfacedObject, IAtlasIssuesTools)
  private
    /// <summary>Hilfe beim Tippen.</summary>
    FAssist: IAtlasQueryAssist;
  public
    /// <summary>Werkzeuge mit der Hilfe AAssist.</summary>
    constructor Create(const AAssist: IAtlasQueryAssist);
    /// <inheritdoc/>
    procedure TakeOver(const AKey: string);
    /// <inheritdoc/>
    procedure Narrow(const AText: string);
    /// <inheritdoc/>
    function NarrowExample: string;
    /// <inheritdoc/>
    function Assist: IAtlasQueryAssist;
    /// <inheritdoc/>
    function AssistTarget(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    procedure EditQueries;
  end;

{ TFakeTools }

constructor TFakeTools.Create(const AAssist: IAtlasQueryAssist);
begin
  inherited Create;
  FAssist := AAssist;
end;

procedure TFakeTools.TakeOver(const AKey: string);
begin
  Assert.Fail('Die Zeile übernimmt nichts');
end;

procedure TFakeTools.Narrow(const AText: string);
begin
  Assert.Fail('Die Zeile geht über Apply');
end;

function TFakeTools.NarrowExample: string;
begin
  Result := 'tag: Release';
end;

function TFakeTools.Assist: IAtlasQueryAssist;
begin
  Result := FAssist;
end;

function TFakeTools.AssistTarget(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  ATarget := TAtlasTrackerTarget.Create('youtrack', 'https://firma.youtrack.cloud', 'ATL', '');
  Result := True;
end;

procedure TFakeTools.EditQueries;
begin
  Assert.Fail('Die Zeile bearbeitet nichts');
end;

{ TAtlasIssuesNarrowBarTests }

procedure TAtlasIssuesNarrowBarTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FSeen := '';
  FView := Default(TAtlasIssuesView);
  FView.CanNarrow := True;
  FTools := TFakeTools.Create(nil);
  FHost := TForm.CreateNew(nil);
  FHost.Width := 400;
  FBar := TAtlasIssuesNarrowBar.Create(FHost, FHost, Actions);
end;

procedure TAtlasIssuesNarrowBarTests.TearDown;
begin
  FreeAndNil(FBar);
  FreeAndNil(FHost);
  FTools := nil;
  FView := Default(TAtlasIssuesView);
  FSeen := '';
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasIssuesNarrowBarTests.Actions: TAtlasIssuesNarrowActions;
begin
  Result.Apply :=
    procedure(AText: string)
    begin
      FSeen := FSeen + 'filter "' + AText + '";';
      FView.Extra := AText;
    end;
  Result.Tools :=
    function: IAtlasIssuesTools
    begin
      Result := FTools;
    end;
  Result.Changed :=
    procedure
    begin
      FSeen := FSeen + 'neu;';
      FBar.Update(FView, FHost);
    end;
end;

procedure TAtlasIssuesNarrowBarTests.Press(AKey: Word);
var
  mKey: Word;
  mChar: Char;
begin
  mKey := AKey;
  FBar.Edit.OnKeyDown(FBar.Edit, mKey, []);
  mChar := Char(AKey);
  FBar.Edit.OnKeyPress(FBar.Edit, mChar);
  Assert.AreEqual(0, Integer(Ord(mChar)), 'Windows gibt keinen Ton aus');
end;

procedure TAtlasIssuesNarrowBarTests.EnterAppliesTheFilter;
begin
  FBar.Update(FView, FHost);
  Assert.IsFalse(FBar.Bar.Visible, 'erst nach „Zusätzlich filtern …“');
  FBar.Open;
  Assert.IsTrue(FBar.Bar.Visible);
  Assert.AreEqual('Zusätzlich filtern, z. B. tag: Release', FBar.Edit.TextHint);
  FBar.Edit.Text := ' tag: Neu ';
  Press(VK_RETURN);
  Assert.AreEqual('neu;filter "tag: Neu";', FSeen);
  FBar.Update(FView, FHost);
  Assert.IsTrue(FBar.Bar.Visible);
end;

procedure TAtlasIssuesNarrowBarTests.EscapeClearsAndCloses;
begin
  FBar.Open;
  Press(VK_ESCAPE);
  Assert.IsFalse(FBar.Bar.Visible, 'ohne Filter schließt Esc nur');
  Assert.AreEqual('neu;neu;', FSeen);
  FBar.Open;
  FBar.Edit.Text := 'tag: Neu';
  Press(VK_RETURN);
  FSeen := '';
  Press(VK_ESCAPE);
  Assert.AreEqual('filter "";', FSeen);
  FBar.Update(FView, FHost);
  Assert.IsFalse(FBar.Bar.Visible);
  Assert.AreEqual('', FBar.Edit.Text);
end;

procedure TAtlasIssuesNarrowBarTests.FollowsTheSource;
begin
  FView.Extra := 'tag: Neu';
  FBar.Update(FView, FHost);
  Assert.IsTrue(FBar.Bar.Visible);
  Assert.AreEqual('tag: Neu', FBar.Edit.Text);
  FView.Extra := '';
  FBar.Update(FView, FHost);
  Assert.IsFalse(FBar.Bar.Visible, 'anderes Projekt ohne Filter');
  Assert.AreEqual('', FBar.Edit.Text);
  Assert.AreEqual('', FSeen);
end;

procedure TAtlasIssuesNarrowBarTests.KeepsWhatIsTyped;
begin
  FBar.Open;
  FBar.Edit.Text := 'tag: N';
  FBar.Update(FView, FHost);
  Assert.AreEqual('tag: N', FBar.Edit.Text);
end;

procedure TAtlasIssuesNarrowBarTests.OtherProjectStartsClean;
begin
  FView.Project := 'C:\Kasse\Kasse.dproj';
  FBar.Open;
  Assert.IsTrue(FBar.Bar.Visible, 'die erste Ansicht nennt das Projekt erst');
  FBar.Edit.Text := 'tag: N';
  FView.Project := 'C:\Lager\Lager.dproj';
  FBar.Update(FView, FHost);
  Assert.IsFalse(FBar.Bar.Visible);
  Assert.AreEqual('', FBar.Edit.Text);
  Assert.AreEqual('neu;', FSeen, 'nichts angewandt');
  FView.Extra := 'tag: Neu';
  FView.Project := 'C:\Kasse\Kasse.dproj';
  FBar.Update(FView, FHost);
  Assert.IsTrue(FBar.Bar.Visible);
  Assert.AreEqual('tag: Neu', FBar.Edit.Text);
end;

procedure TAtlasIssuesNarrowBarTests.HiddenWithoutOneTracker;
begin
  FView.CanNarrow := False;
  FBar.Open;
  Assert.IsFalse(FBar.Bar.Visible);
end;

procedure TAtlasIssuesNarrowBarTests.AssistAsksTheShownTracker;
var
  mFake: TFakeQueryAssist;
  mAssist: IAtlasQueryAssist;
begin
  mFake := TFakeQueryAssist.Create;
  mAssist := mFake;
  FTools := TFakeTools.Create(mAssist);
  FBar.Open;
  FBar.Edit.RequestDelay := 0;
  FBar.Edit.Text := 'tag';
  FBar.Edit.Check;
  Assert.AreEqual('ATL;', mFake.Projects);
  // Dieselbe Hilfe nicht neu setzen: Das Feld vergäße seine Vorschläge.
  FBar.Update(FView, FHost);
  Assert.IsTrue(FBar.Edit.Assist = mAssist);
  FTools := TFakeTools.Create(nil);
  FBar.Update(FView, FHost);
  Assert.IsTrue(FBar.Edit.Assist = nil, 'issues.queryAssist aus');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssuesNarrowBarTests);

end.
