/// <summary>Tests des Dialogs „Offene Issues verschieben“: Anfangszustand, Zahl auf dem Knopf, Alle und Keine,
/// Befehlsvorschau je Ziel, Vorgabeknopf und Einleitung.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.VersionDialogs.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Hosting.VersionDialogs;

type
  /// <summary>Tests von TAtlasTrackerVersionMoveDialog und TAtlasTrackerVersionDialogs.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerVersionMoveDialogTests = class
  private
    FLanguage: TAtlasLanguage;
    FAsk: TAtlasTrackerVersionMoveAsk;
    FDialog: TAtlasTrackerVersionMoveDialog;
    /// <summary>Dialog zu FAsk mit Fenster, wie beim Zeigen gefüllt.</summary>
    procedure Build;
    /// <summary>Angehakte Plätze der Antwort mit Komma.</summary>
    function Checked: string;
    /// <summary>Texte aller Beschriftungen des Dialogs, mit Zeilenumbruch.</summary>
    function Labels: string;
  public
    /// <summary>Drei Issues von v2.2.0, zwei Ziele mit Befehl.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Dialog freigeben, Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Zu Beginn: alles angehakt, erstes Ziel gewählt, Knopf nennt die Zahl.</summary>
    [Test]
    procedure StartsWithAllChecked;
    /// <summary>Abwählen ändert Knopf, Zähler und Antwort; ohne Haken ist der Knopf gesperrt.</summary>
    [Test]
    procedure UncheckingUpdatesTheButton;
    /// <summary>„Keine“ sperrt, „Alle“ gibt wieder frei.</summary>
    [Test]
    procedure AllAndNone;
    /// <summary>Der gezeigte Befehl gehört zum gewählten Ziel.</summary>
    [Test]
    procedure CommandFollowsTheTarget;
    /// <summary>Ohne Befehle (Meilensteine) fehlen Vorschau und Satz zu anderen Versionen.</summary>
    [Test]
    procedure NoCommandWithoutPreview;
    /// <summary>Enter und Esc brechen ab, nur der Knopf selbst verschiebt; der Fokus beginnt beim Ziel.</summary>
    [Test]
    procedure CancelIsTheDefault;
    /// <summary>Ein einzelnes Issue steht in der Einzahl.</summary>
    [Test]
    procedure SingleIssue;
    /// <summary>Weitere Issues nennt die Einleitung, mit bekannter und unbekannter Zahl.</summary>
    [Test]
    procedure IntroNamesTheRest;
    /// <summary>Ein Ziel ohne Tag sagt das.</summary>
    [Test]
    procedure TargetWithoutDate;
    /// <summary>Englische Texte samt Datum.</summary>
    [Test]
    procedure EnglishTexts;
    /// <summary>Gebaut 560 breit, größer zu ziehen; der Knopf fasst jede Zahl.</summary>
    [Test]
    procedure WidthAndGrowth;
    /// <summary>Ohne Issues oder ohne Ziel gibt es nichts zu fragen.</summary>
    [Test]
    procedure NothingToChoose;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.StdCtrls,
  Vcl.Forms,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.Tests.DialogSmoke;

/// <summary>Version AName mit dem Tag ADate; 0 = ohne.</summary>
function Version(const AName: string; ADate: TDateTime): TAtlasTrackerVersion;
begin
  Result := Default(TAtlasTrackerVersion);
  Result.Id := AName;
  Result.Name := AName;
  Result.ReleaseDate := ADate;
end;

{ TAtlasTrackerVersionMoveDialogTests }

procedure TAtlasTrackerVersionMoveDialogTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FDialog := nil;
  FAsk := Default(TAtlasTrackerVersionMoveAsk);
  FAsk.Source := 'v2.2.0';
  FAsk.Targets := TArray<TAtlasTrackerVersion>.Create(Version('v2.2.1', EncodeDate(2027, 1, 15)),
    Version('v2.3.0', EncodeDate(2027, 3, 1)));
  FAsk.Lines := TArray<string>.Create('ATL-640  Setup: Pfade', 'ATL-698  Suchen && Ersetzen', 'ATL-745  Leck');
  FAsk.Commands := TArray<string>.Create('add {Fix versions} v2.2.1', 'add {Fix versions} v2.3.0');
end;

procedure TAtlasTrackerVersionMoveDialogTests.TearDown;
begin
  FreeAndNil(FDialog);
  FAsk := Default(TAtlasTrackerVersionMoveAsk);
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasTrackerVersionMoveDialogTests.Build;
begin
  FreeAndNil(FDialog);
  FDialog := TAtlasTrackerVersionMoveDialog.CreateDialog(nil, FAsk);
  Assert.IsTrue(TAtlasDialogSmoke.Realize(FDialog) > 1, 'Fenster für jedes Steuerelement');
end;

function TAtlasTrackerVersionMoveDialogTests.Checked: string;
var
  mPlace: Integer;
begin
  Result := '';
  for mPlace in FDialog.Answer.Checked do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + IntToStr(mPlace);
  end;
end;

function TAtlasTrackerVersionMoveDialogTests.Labels: string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to FDialog.ComponentCount - 1 do
  begin
    if FDialog.Components[mIndex] is TLabel then
    begin
      Result := Result + TLabel(FDialog.Components[mIndex]).Caption + #10;
    end;
  end;
end;

procedure TAtlasTrackerVersionMoveDialogTests.StartsWithAllChecked;
begin
  Build;
  Assert.AreEqual('Offene Issues von v2.2.0 verschieben', FDialog.Caption);
  Assert.AreEqual('3 Issues von v2.2.0 sind noch offen. Wählen Sie, welche verschoben werden.',
    FDialog.Intro.Caption);
  Assert.AreEqual(string.Join('|', FAsk.Lines), string.Join('|', TAtlasListView.RowsText(FDialog.List)));
  Assert.IsTrue(FDialog.List.Items[0].Checked and FDialog.List.Items[1].Checked and FDialog.List.Items[2].Checked,
    'alle angehakt');
  Assert.AreEqual(2, FDialog.Target.Items.Count);
  Assert.AreEqual('v2.2.1 · 15.01.2027', FDialog.Target.Items[0]);
  Assert.AreEqual(0, FDialog.Target.ItemIndex, 'erstes Ziel vorgewählt');
  Assert.AreEqual('3 von 3 gewählt', FDialog.Selected.Caption);
  Assert.AreEqual('3 Issues verschieben', FDialog.MoveButton.Caption);
  Assert.IsTrue(FDialog.MoveButton.Enabled);
  Assert.AreEqual('0,1,2', Checked);
  Assert.AreEqual(0, FDialog.Answer.Target);
end;

procedure TAtlasTrackerVersionMoveDialogTests.UncheckingUpdatesTheButton;
begin
  Build;
  FDialog.List.Items[1].Checked := False;
  Assert.AreEqual('2 Issues verschieben', FDialog.MoveButton.Caption);
  Assert.AreEqual('2 von 3 gewählt', FDialog.Selected.Caption);
  Assert.AreEqual('0,2', Checked);
  FDialog.List.Items[0].Checked := False;
  Assert.AreEqual('1 Issue verschieben', FDialog.MoveButton.Caption);
  Assert.IsTrue(FDialog.MoveButton.Enabled);
  FDialog.List.Items[2].Checked := False;
  Assert.AreEqual('0 von 3 gewählt', FDialog.Selected.Caption);
  Assert.IsFalse(FDialog.MoveButton.Enabled, 'ohne Haken gesperrt');
  Assert.AreEqual('', Checked);
  FDialog.List.Items[2].Checked := True;
  Assert.IsTrue(FDialog.MoveButton.Enabled);
  Assert.AreEqual('2', Checked);
end;

procedure TAtlasTrackerVersionMoveDialogTests.AllAndNone;
begin
  Build;
  Assert.AreEqual('Alle', FDialog.AllButton.Caption);
  Assert.AreEqual('Keine', FDialog.NoneButton.Caption);
  FDialog.NoneButton.Click;
  Assert.IsFalse(FDialog.List.Items[0].Checked or FDialog.List.Items[1].Checked or FDialog.List.Items[2].Checked);
  Assert.AreEqual('0 von 3 gewählt', FDialog.Selected.Caption);
  Assert.IsFalse(FDialog.MoveButton.Enabled);
  FDialog.AllButton.Click;
  Assert.IsTrue(FDialog.List.Items[0].Checked and FDialog.List.Items[1].Checked and FDialog.List.Items[2].Checked);
  Assert.AreEqual('3 Issues verschieben', FDialog.MoveButton.Caption);
  Assert.IsTrue(FDialog.MoveButton.Enabled);
  Assert.AreEqual('0,1,2', Checked);
end;

procedure TAtlasTrackerVersionMoveDialogTests.CommandFollowsTheTarget;
begin
  Build;
  Assert.AreEqual('Befehl: add {Fix versions} v2.2.1', FDialog.Command.Caption);
  Assert.Contains(Labels, 'Andere Versionen eines Issues bleiben.');
  FDialog.Target.ItemIndex := 1;
  FDialog.Target.OnChange(FDialog.Target);
  Assert.AreEqual('Befehl: add {Fix versions} v2.3.0', FDialog.Command.Caption);
  Assert.AreEqual(1, FDialog.Answer.Target);
end;

procedure TAtlasTrackerVersionMoveDialogTests.NoCommandWithoutPreview;
begin
  FAsk.Kind := TAtlasTrackerVersionKind.Milestone;
  FAsk.Commands := nil;
  Build;
  Assert.IsFalse(Assigned(FDialog.Command), 'keine Vorschau');
  Assert.DoesNotContain(Labels, 'Befehl');
  Assert.DoesNotContain(Labels, 'Andere Versionen');
  FDialog.Target.ItemIndex := 1;
  FDialog.Target.OnChange(FDialog.Target);
  Assert.AreEqual(1, FDialog.Answer.Target);
end;

procedure TAtlasTrackerVersionMoveDialogTests.CancelIsTheDefault;
begin
  Build;
  Assert.AreEqual('Abbrechen', FDialog.CancelButton.Caption);
  Assert.IsTrue(FDialog.CancelButton.Default, 'Enter bricht ab');
  Assert.IsTrue(FDialog.CancelButton.Cancel, 'Esc bricht ab');
  Assert.AreEqual(Integer(mrCancel), Integer(FDialog.CancelButton.ModalResult));
  Assert.IsFalse(FDialog.MoveButton.Default);
  Assert.AreEqual(Integer(mrOk), Integer(FDialog.MoveButton.ModalResult));
  Assert.IsTrue(FDialog.ActiveControl = FDialog.Target, 'Startfokus');
end;

procedure TAtlasTrackerVersionMoveDialogTests.SingleIssue;
begin
  FAsk.Lines := TArray<string>.Create('ATL-640  Setup: Pfade');
  Build;
  Assert.AreEqual('1 Issue von v2.2.0 ist noch offen.', FDialog.Intro.Caption);
  Assert.AreEqual('1 Issue verschieben', FDialog.MoveButton.Caption);
end;

procedure TAtlasTrackerVersionMoveDialogTests.IntroNamesTheRest;
begin
  FAsk.More := 140;
  Build;
  Assert.AreEqual('143 Issues von v2.2.0 sind noch offen. Wählen Sie, welche verschoben werden. ' +
    'Gelistet sind die ersten 3 von 143; für den Rest den Befehl erneut ausführen.', FDialog.Intro.Caption);
  FAsk.More := TAtlasTrackerVersionCounts.cUnknown;
  Build;
  Assert.AreEqual('Mehr als 3 Issues von v2.2.0 sind noch offen, gelistet sind nur die ersten. Wählen Sie, welche ' +
    'verschoben werden, und führen Sie für den Rest den Befehl erneut aus.', FDialog.Intro.Caption);
  Assert.AreEqual('3 von 3 gewählt', FDialog.Selected.Caption);
end;

procedure TAtlasTrackerVersionMoveDialogTests.TargetWithoutDate;
begin
  FAsk.Targets := TArray<TAtlasTrackerVersion>.Create(Version('v3', 0));
  Build;
  Assert.AreEqual('v3 · ohne Datum', FDialog.Target.Items[0]);
end;

procedure TAtlasTrackerVersionMoveDialogTests.EnglishTexts;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Build;
  Assert.AreEqual('Move open issues of v2.2.0', FDialog.Caption);
  Assert.AreEqual('v2.2.1 · Jan 15, 2027', FDialog.Target.Items[0]);
  Assert.AreEqual('3 of 3 selected', FDialog.Selected.Caption);
  Assert.AreEqual('Move 3 issues', FDialog.MoveButton.Caption);
  Assert.AreEqual('Command: add {Fix versions} v2.2.1', FDialog.Command.Caption);
  Assert.Contains(Labels, 'Move to:');
end;

procedure TAtlasTrackerVersionMoveDialogTests.WidthAndGrowth;
var
  mNeeded: Integer;
begin
  Build;
  Assert.AreEqual(FDialog.ScaleValue(TAtlasTrackerVersionMoveDialog.cDialogWidth), Integer(FDialog.ClientWidth));
  Assert.AreEqual<TFormBorderStyle>(bsSizeable, FDialog.BorderStyle, 'größer zu ziehen');
  Assert.IsTrue(FDialog.Constraints.MinWidth >= Integer(FDialog.ClientWidth), 'nicht schmaler');
  mNeeded := TAtlasDialog.TextWidth(FDialog.Font, '3 Issues verschieben');
  FDialog.List.Items[0].Checked := False;
  FDialog.List.Items[1].Checked := False;
  Assert.IsTrue(FDialog.MoveButton.Width >= mNeeded + FDialog.ScaleValue(TAtlasButtonRow.cButtonPadding),
    'Knopf fasst auch die Mehrzahl');
end;

procedure TAtlasTrackerVersionMoveDialogTests.NothingToChoose;
var
  mDialogs: IAtlasTrackerVersionDialogs;
  mAnswer: TAtlasTrackerVersionMoveAnswer;
begin
  mDialogs := TAtlasTrackerVersionDialogs.Create;
  FAsk.Lines := nil;
  Assert.IsFalse(mDialogs.AskMove(FAsk, mAnswer), 'keine Issues');
  Assert.AreEqual(0, Integer(Length(mAnswer.Checked)));
  FAsk.Lines := TArray<string>.Create('ATL-640  Setup: Pfade');
  FAsk.Targets := nil;
  Assert.IsFalse(mDialogs.AskMove(FAsk, mAnswer), 'kein Ziel');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerVersionMoveDialogTests);

end.
