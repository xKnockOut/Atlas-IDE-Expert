/// <summary>Frame des Fensters „Atlas-Vergleich“ (#2055): Anzeige je Zustand, Filter, Sprünge, Aufträge an den Ablauf.
/// </summary>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Frame.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.UnitCompare.Contract,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Cells,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Frame;

type
  /// <summary>TAtlasUnitCompareFrame in einem Formular, das nicht gezeigt wird.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasUnitCompareFrameTests = class
  private
    FLanguage: TAtlasLanguage;
    FForm: TForm;
    FFrame: TAtlasUnitCompareFrame;
    FView: TAtlasUnitCompareView;
    FPlan: IAtlasUnitComparePlan;
    /// <summary>Aufträge an den Ablauf, z. B. „open 0:4|“.</summary>
    FCalls: string;
    /// <summary>Rückrufe, die in FCalls mitschreiben.</summary>
    function Handlers: TAtlasUnitCompareHandlers;
    /// <summary>Eintrag des Kontextmenüs AMenu mit dem Text ACaption auslösen.</summary>
    procedure ClickMenu(AMenu: TPopupMenu; const ACaption: string);
    /// <summary>Beispielvergleich, bei dem der neue Stand sich nicht zerlegen lässt.</summary>
    procedure ShowBroken;
  public
    /// <summary>Frame mit Fenster, Beispielvergleich und mitschreibenden Rückrufen; deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Formular frei und stellt die Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Überschrift, Baum, Zeilen der ersten Änderung und Statuszeile.</summary>
    [Test]
    procedure ShowsCompare;
    /// <summary>Eine andere Zeile im Baum zeigt ihre Zeilen; was es nicht mehr gibt, lässt sich nicht öffnen.</summary>
    [Test]
    procedure SelectionShowsItsLines;
    /// <summary>Lädt, keine Unit: Der Text steht an der Stelle des Vergleichs.</summary>
    [Test]
    procedure EmptyTextReplacesContent;
    /// <summary>Beim erneuten Lesen bleibt der alte Vergleich stehen, die Statuszeile sagt es.</summary>
    [Test]
    procedure RefreshingKeepsContent;
    /// <summary>Nicht zerlegbar: Hinweis, kein Baum, Zeilenvergleich der ganzen Unit; F8 springt darin.</summary>
    [Test]
    procedure BrokenUnitShowsLinesOnly;
    /// <summary>Filter und Stand melden nur, was der Benutzer ändert, nicht das Anzeigen selbst.</summary>
    [Test]
    procedure BarReportsUserChanges;
    /// <summary>„Zur Stelle“, Doppelklick und Enter im Zeilenvergleich öffnen die Stelle.</summary>
    [Test]
    procedure OpensPlace;
    /// <summary>Gehört die neue Seite nicht zur Arbeitskopie, gibt es kein „Zur Stelle“.</summary>
    [Test]
    procedure OtherStandHasNoPlace;
    /// <summary>F7 und F8 springen im Baum zu Änderungen, F5 liest neu.</summary>
    [Test]
    procedure KeysStepAndRefresh;
    /// <summary>Nach Unbind bewirkt kein Klick mehr etwas.</summary>
    [Test]
    procedure UnbindStopsCalls;
    /// <summary>Bei breitem Fenster steht der Zeilenvergleich neben dem Baum.</summary>
    [Test]
    procedure WideFormPutsLinesBeside;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Tree.Tests,
  Atlas.IDE.VersionControl.UnitCompare.Providers.Plan;

const
  /// <summary>Zeile „Los · entfernt“ in SampleCompare(1).</summary>
  cGone = 5;

{ TAtlasUnitCompareFrameTests }

function TAtlasUnitCompareFrameTests.Handlers: TAtlasUnitCompareHandlers;
begin
  Result.Base :=
    procedure(AIndex: Integer)
    begin
      FCalls := FCalls + Format('base %d|', [AIndex]);
    end;
  Result.Filter :=
    procedure(AFilter: TAtlasCompareFilter)
    begin
      FCalls := FCalls + Format('filter %d%d|', [Ord(AFilter.OnlyChanges), Ord(AFilter.HideMoved)]);
    end;
  Result.Refresh :=
    procedure
    begin
      FCalls := FCalls + 'refresh|';
    end;
  Result.Open :=
    procedure(AUnit, ALine: Integer)
    begin
      FCalls := FCalls + Format('open %d:%d|', [AUnit, ALine]);
    end;
  Result.Place :=
    function(ARow: TAtlasCompareRow): Integer
    begin
      Result := FPlan.PlaceOf(FView.Reading.Units[ARow.UnitIndex], ARow);
    end;
  Result.Lines :=
    function(ARow: TAtlasCompareRow): TArray<TAtlasCompareLine>
    begin
      Result := FPlan.Lines(FView.Reading.Units[ARow.UnitIndex], ARow.Shown);
    end;
end;

procedure TAtlasUnitCompareFrameTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FPlan := TAtlasUnitComparePlan.Create;
  FForm := TForm.CreateNew(nil);
  FForm.Width := 480;
  FForm.Height := 500;
  FFrame := TAtlasUnitCompareFrame.Create(FForm);
  FFrame.Align := alClient;
  FFrame.Parent := FForm;
  FFrame.HandleNeeded;
  FFrame.Bind(Handlers);
  FView := SampleCompare(1);
  FFrame.ShowView(FView);
  FCalls := '';
end;

procedure TAtlasUnitCompareFrameTests.TearDown;
begin
  FreeAndNil(FForm);
  FPlan := nil;
  FView := Default(TAtlasUnitCompareView);
  FCalls := '';
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasUnitCompareFrameTests.ClickMenu(AMenu: TPopupMenu; const ACaption: string);
var
  mIndex: Integer;
begin
  for mIndex := 0 to Integer(AMenu.Items.Count) - 1 do
  begin
    if AMenu.Items[mIndex].Caption = ACaption then
    begin
      AMenu.Items[mIndex].Click;
      Exit;
    end;
  end;
  Assert.Fail('Eintrag fehlt: ' + ACaption);
end;

procedure TAtlasUnitCompareFrameTests.ShowBroken;
begin
  FView.Reading.Units[0].BrokenLine := 5;
  FView.Reading.Units[0] := FPlan.ByLines(FView.Reading.Units[0], TAtlasCompareReason.NewBroken);
  FilterCompare(FView, True, True);
  FFrame.ShowView(FView);
end;

procedure TAtlasUnitCompareFrameTests.ShowsCompare;
begin
  Assert.AreEqual('U0.pas · HEAD ↔ Arbeitskopie', FFrame.TitleLabel.Caption);
  Assert.AreEqual('Go · geändert', FFrame.Tree.Selected.Text);
  Assert.AreEqual('TFoo.Go (Z. 2 ↔ 2)', FFrame.LinesCaption.Caption);
  Assert.AreEqual(2, Integer(Length(FFrame.Lines.Lines)));
  Assert.AreEqual('1 geändert · 1 verschoben · 1 neu · 1 entfernt', FFrame.StatusLabel.Caption);
  Assert.IsFalse(FFrame.EmptyNote.Visible);
  Assert.IsFalse(FFrame.NoteLabel.Visible);
  Assert.IsTrue(FFrame.OpenButton.Enabled);
  Assert.AreEqual(2, Integer(FFrame.BaseBox.Items.Count));
  Assert.AreEqual(0, FFrame.BaseBox.ItemIndex);
end;

procedure TAtlasUnitCompareFrameTests.SelectionShowsItsLines;
begin
  FFrame.Tree.Selected := FFrame.Tree.Items[cGone];
  Assert.AreEqual('Los (Z. 6)', FFrame.LinesCaption.Caption);
  Assert.AreEqual(1, Integer(Length(FFrame.Lines.Lines)));
end;

procedure TAtlasUnitCompareFrameTests.EmptyTextReplacesContent;
begin
  FView.Phase := TAtlasComparePhase.Loading;
  FFrame.ShowView(FView);
  Assert.IsTrue(FFrame.EmptyNote.Visible);
  Assert.AreEqual('Beide Stände werden gelesen …', FFrame.EmptyNote.Caption);
  Assert.IsFalse(FFrame.OpenButton.Enabled);
  Assert.AreEqual('', FFrame.LinesCaption.Caption);
  ClickMenu(FFrame.TreeMenu, 'Nächste Änderung');
  FFrame.OpenButton.OnClick(FFrame.OpenButton);
  Assert.AreEqual('', FCalls);
  FView.Phase := TAtlasComparePhase.Shown;
  FFrame.ShowView(FView);
  Assert.IsFalse(FFrame.EmptyNote.Visible);
  Assert.AreEqual('TFoo.Go (Z. 2 ↔ 2)', FFrame.LinesCaption.Caption);
end;

procedure TAtlasUnitCompareFrameTests.RefreshingKeepsContent;
begin
  FView.Refreshing := True;
  FFrame.ShowView(FView);
  Assert.IsFalse(FFrame.EmptyNote.Visible);
  Assert.AreEqual('Go · geändert', FFrame.Tree.Selected.Text);
  Assert.AreEqual('Beide Stände werden gelesen …', FFrame.StatusLabel.Caption);
end;

procedure TAtlasUnitCompareFrameTests.BrokenUnitShowsLinesOnly;
begin
  ShowBroken;
  Assert.IsTrue(FFrame.NoteLabel.Visible);
  Assert.StartsWith('Der neue Stand lässt sich nicht zerlegen (Zeile 5)', FFrame.NoteLabel.Caption);
  Assert.IsFalse(FFrame.Tree.Visible);
  Assert.AreEqual('U0.pas', FFrame.LinesCaption.Caption);
  Assert.IsFalse(FFrame.OnlyChangesBox.Enabled);
  Assert.IsFalse(FFrame.HideMovedBox.Enabled);
  ClickMenu(FFrame.LinesMenu, 'Nächste Änderung');
  Assert.AreEqual(2, FFrame.Lines.NewLine);
  ClickMenu(FFrame.LinesMenu, 'Nächste Änderung');
  Assert.AreEqual(5, FFrame.Lines.NewLine);
  FView := SampleCompare(1);
  FFrame.ShowView(FView);
  Assert.IsTrue(FFrame.Tree.Visible);
  Assert.IsFalse(FFrame.NoteLabel.Visible);
end;

procedure TAtlasUnitCompareFrameTests.BarReportsUserChanges;
begin
  FilterCompare(FView, True, False);
  FFrame.ShowView(FView);
  Assert.IsTrue(FFrame.OnlyChangesBox.Checked);
  FFrame.BaseBox.OnChange(FFrame.BaseBox);
  Assert.AreEqual('', FCalls);
  FFrame.HideMovedBox.Checked := True;
  FFrame.BaseBox.ItemIndex := 1;
  FFrame.BaseBox.OnChange(FFrame.BaseBox);
  Assert.AreEqual('filter 11|base 1|', FCalls);
end;

procedure TAtlasUnitCompareFrameTests.OpensPlace;
begin
  FFrame.OpenButton.OnClick(FFrame.OpenButton);
  FFrame.Tree.OnDblClick(FFrame.Tree);
  FFrame.Lines.OnOpen(5);
  Assert.AreEqual('open 0:1|open 0:1|open 0:4|', FCalls);
end;

procedure TAtlasUnitCompareFrameTests.OtherStandHasNoPlace;
begin
  FView.Query.Source := TAtlasCompareSource.Commit;
  FView.Query.NewLabel := '7be210d';
  FFrame.ShowView(FView);
  Assert.AreEqual(3, Integer(FFrame.BaseBox.Items.Count));
  Assert.AreEqual(2, FFrame.BaseBox.ItemIndex);
  Assert.IsFalse(FFrame.OpenButton.Enabled);
  FFrame.Lines.OnOpen(2);
  Assert.AreEqual('', FCalls);
end;

procedure TAtlasUnitCompareFrameTests.KeysStepAndRefresh;
begin
  ClickMenu(FFrame.TreeMenu, 'Nächste Änderung');
  Assert.AreEqual('Neu · neu', FFrame.Tree.Selected.Text);
  Assert.AreEqual('TFoo.Neu (Z. 5)', FFrame.LinesCaption.Caption);
  ClickMenu(FFrame.TreeMenu, 'Vorige Änderung');
  Assert.AreEqual('Go · geändert', FFrame.Tree.Selected.Text);
  ClickMenu(FFrame.TreeMenu, 'Aktualisieren');
  FFrame.RefreshButton.OnClick(FFrame.RefreshButton);
  Assert.AreEqual('refresh|refresh|', FCalls);
end;

procedure TAtlasUnitCompareFrameTests.UnbindStopsCalls;
begin
  FFrame.Unbind;
  FFrame.OpenButton.OnClick(FFrame.OpenButton);
  FFrame.RefreshButton.OnClick(FFrame.RefreshButton);
  FFrame.HideMovedBox.Checked := True;
  FFrame.Tree.Selected := FFrame.Tree.Items[cGone];
  Assert.AreEqual('', FCalls);
  Assert.AreEqual(0, Integer(Length(FFrame.Lines.Lines)));
end;

procedure TAtlasUnitCompareFrameTests.WideFormPutsLinesBeside;
begin
  Assert.AreEqual<TAlign>(alClient, FFrame.Tree.Align);
  FForm.Width := 900;
  Assert.AreEqual<TAlign>(alLeft, FFrame.Tree.Align);
end;

end.
