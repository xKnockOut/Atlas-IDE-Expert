unit Atlas.IDE.Rules.RuleFromExample.Hosting.Dialog.Tests;

// Dialog „Regel aus Beispiel“ (#2609): baut mit Fenstern für ein Symbol und für eine uses-Klausel, zeigt den Entwurf,
// startet den Probelauf erst beim Zeigen und nach der Pause hinter einer Eingabe, zeigt den Stand des Laufs mit den
// ersten Stellen, sperrt „Eintragen“ bei unbrauchbarem Entwurf, wählt „Eintragen“ und „Eintragen und Regel-Editor
// öffnen“ und löst den Lauf beim Freigeben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRuleFromExampleDialogTests = class
  public
    [Test]
    procedure SymbolDialogHasAllFields;
    [Test]
    procedure UsesDialogHasOnlyItsFields;
    [Test]
    procedure DraftGoesInAndComesOut;
    [Test]
    procedure RunStartsOnShowWithTheDraft;
    [Test]
    procedure EditingWaitsForThePauseThenRestartsTheRun;
    [Test]
    procedure UnusableDraftStartsNoRunAndBlocksWriting;
    [Test]
    procedure HitsAndSamplesFollowTheRun;
    [Test]
    procedure DoubleClickOpensTheSample;
    [Test]
    procedure ChoiceFollowsTheButtonAndTheCheckBox;
    [Test]
    procedure OverloadsNoteIsShownForSeveralOverloads;
    [Test]
    procedure FreeingDetachesTheRun;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Atlas.Tests.DialogSmoke,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Rules.RuleFromExample.Contract,
  Atlas.IDE.Rules.RuleFromExample.TestSupport,
  Atlas.IDE.Rules.RuleFromExample.Hosting.Dialog;

type
  /// <summary>Lauf mit festem Stand: zählt Start, Abbruch und Sprünge.</summary>
  TFakeRun = class(TInterfacedObject, IAtlasRuleDraftRun)
  private
    FOutcome: TAtlasRuleDraftHits;
    FOnChanged: TProc;
  public
    Started: Integer;
    Cancelled: Integer;
    Opened: TArray<TAtlasRuleDraftSample>;
    function GetOutcome: TAtlasRuleDraftHits;
    function GetOnChanged: TProc;
    procedure SetOnChanged(const AValue: TProc);
    procedure Start;
    procedure Cancel;
    procedure Open(const ASample: TAtlasRuleDraftSample);
    procedure SetOutcome(const AOutcome: TAtlasRuleDraftHits);
  end;

  /// <summary>Hält fest, für welche Entwürfe der Dialog Läufe verlangt, und liefert sie.</summary>
  TFactory = class
  public
    Runs: TArray<TFakeRun>;
    Interfaces: TArray<IAtlasRuleDraftRun>;
    Drafts: TArray<TAtlasRuleDraft>;
    function NewRun: TAtlasRuleDraftNewRun;
  end;

function TFakeRun.GetOutcome: TAtlasRuleDraftHits;
begin
  Result := FOutcome;
end;

function TFakeRun.GetOnChanged: TProc;
begin
  Result := FOnChanged;
end;

procedure TFakeRun.SetOnChanged(const AValue: TProc);
begin
  FOnChanged := AValue;
end;

procedure TFakeRun.Start;
begin
  Inc(Started);
end;

procedure TFakeRun.Cancel;
begin
  Inc(Cancelled);
end;

procedure TFakeRun.Open(const ASample: TAtlasRuleDraftSample);
begin
  Opened := Opened + TArray<TAtlasRuleDraftSample>.Create(ASample);
end;

procedure TFakeRun.SetOutcome(const AOutcome: TAtlasRuleDraftHits);
begin
  FOutcome := AOutcome;
  TAtlasCalls.Call(FOnChanged);
end;

function TFactory.NewRun: TAtlasRuleDraftNewRun;
var
  mSelf: TFactory;
begin
  mSelf := Self;
  Result :=
    function(const ADraft: TAtlasRuleDraft): IAtlasRuleDraftRun
    var
      mRun: TFakeRun;
    begin
      Result := nil;
      mSelf.Drafts := mSelf.Drafts + TArray<TAtlasRuleDraft>.Create(ADraft);
      if ADraft.IsUsable then
      begin
        mRun := TFakeRun.Create;
        mSelf.Runs := mSelf.Runs + TArray<TFakeRun>.Create(mRun);
        Result := mRun;
        mSelf.Interfaces := mSelf.Interfaces + TArray<IAtlasRuleDraftRun>.Create(Result);
      end;
    end;
end;

function SymbolExample: TAtlasRuleExample;
begin
  Result := Default(TAtlasRuleExample);
  Result.Kind := TAtlasRuleExampleKind.Symbol;
  Result.Name := 'System.Classes.TThread.Queue';
  Result.Written := 'TThread.Queue';
  Result.SymbolKind := 'routine';
  Result.FirstArgument := 'nil';
  Result.Overloads := 1;
  Result.DeclaringUnit := 'System.Classes';
end;

function UsesExample: TAtlasRuleExample;
begin
  Result := Default(TAtlasRuleExample);
  Result.Kind := TAtlasRuleExampleKind.UsedUnit;
  Result.Name := 'Vcl.Dialogs';
  Result.Written := 'Vcl.Dialogs';
  Result.Overloads := 1;
end;

function Target: TAtlasRuleDraftTarget;
begin
  Result := Default(TAtlasRuleDraftTarget);
  Result.FileName := 'C:\Demo\atlas.json';
end;

function DoneHits: TAtlasRuleDraftHits;
begin
  Result := Default(TAtlasRuleDraftHits);
  Result.State := TAtlasRuleDraftState.Done;
  Result.Total := 12;
  Result.Checked := 12;
  Result.Findings := 3;
  Result.Files := 2;
  SetLength(Result.Samples, 2);
  Result.Samples[0].FileName := 'C:\P\Unit1.pas';
  Result.Samples[0].Line := 3;
  Result.Samples[0].Character := 4;
  Result.Samples[0].Message := 'Verboten';
  Result.Samples[1].FileName := 'C:\P\Unit2.pas';
  Result.Samples[1].Line := 9;
  Result.Samples[1].Message := 'Verboten';
end;

/// <summary>Zahl der Hinweiszeilen des Dialogs, deren Text AText enthält.</summary>
function NotesContaining(ADialog: TAtlasRuleFromExampleDialog; const AText: string): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 0 to ADialog.ComponentCount - 1 do
  begin
    if (ADialog.Components[mIndex] is TAtlasNoteLabel) and
      (Pos(AText, TAtlasNoteLabel(ADialog.Components[mIndex]).Caption) > 0) then
    begin
      Inc(Result);
    end;
  end;
end;

procedure TAtlasRuleFromExampleDialogTests.SymbolDialogHasAllFields;
var
  mFactory: TFactory;
  mDialog: TAtlasRuleFromExampleDialog;
begin
  mFactory := TFactory.Create;
  mDialog := TAtlasRuleFromExampleDialog.CreateDialog(nil, SymbolExample, Target, mFactory.NewRun());
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1, 'baut mit Fenstern');
    Assert.IsNotNull(mDialog.Fields.Name);
    Assert.IsNotNull(mDialog.Fields.Kind);
    Assert.IsNotNull(mDialog.Fields.OnlyWithArgument);
    Assert.IsNotNull(mDialog.Fields.FirstArgument);
    Assert.IsNotNull(mDialog.Fields.Units);
    Assert.IsNotNull(mDialog.Fields.Message);
    Assert.IsNotNull(mDialog.Fields.Replacement);
    Assert.IsNotNull(mDialog.Fields.Severity);
    Assert.AreEqual(7, Integer(mDialog.Fields.Kind.Items.Count), 'jede Art und sechs Arten');
    Assert.AreEqual(3, Integer(mDialog.Fields.Severity.Items.Count));
    Assert.IsTrue(mDialog.Parts.Write.Default, 'Eingabetaste trägt ein');
    Assert.IsTrue(mDialog.Parts.Cancel.Cancel, 'Esc bricht ab');
    Assert.AreEqual(1, NotesContaining(mDialog, 'TThread.Queue (System.Classes)'), 'was markiert war');
    Assert.AreEqual(1, NotesContaining(mDialog, 'atlas.json'), 'wohin der Eintrag geht');
  finally
    mDialog.Free;
    mFactory.Free;
  end;
end;

procedure TAtlasRuleFromExampleDialogTests.UsesDialogHasOnlyItsFields;
var
  mFactory: TFactory;
  mDialog: TAtlasRuleFromExampleDialog;
begin
  mFactory := TFactory.Create;
  mDialog := TAtlasRuleFromExampleDialog.CreateDialog(nil, UsesExample, Target, mFactory.NewRun());
  try
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.IsNotNull(mDialog.Fields.Name, 'verbotene Unit');
    Assert.IsNotNull(mDialog.Fields.Units, 'gilt in Units');
    Assert.IsNotNull(mDialog.Fields.Message);
    Assert.IsNotNull(mDialog.Fields.Severity);
    Assert.IsNull(mDialog.Fields.Kind, 'eine Unit hat keine Art');
    Assert.IsNull(mDialog.Fields.OnlyWithArgument);
    Assert.IsNull(mDialog.Fields.FirstArgument);
    Assert.IsNull(mDialog.Fields.Replacement);
  finally
    mDialog.Free;
    mFactory.Free;
  end;
end;

procedure TAtlasRuleFromExampleDialogTests.DraftGoesInAndComesOut;
var
  mFactory: TFactory;
  mDialog: TAtlasRuleFromExampleDialog;
  mDraft: TAtlasRuleDraft;
begin
  mFactory := TFactory.Create;
  mDialog := TAtlasRuleFromExampleDialog.CreateDialog(nil, SymbolExample, Target, mFactory.NewRun());
  try
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.Draft := SymbolDraft;
    Assert.AreEqual('System.Classes.TThread.Queue', mDialog.Fields.Name.Text);
    Assert.AreEqual(1, mDialog.Fields.Kind.ItemIndex, 'Routine');
    Assert.IsTrue(mDialog.Fields.OnlyWithArgument.Checked);
    Assert.IsTrue(mDialog.Fields.FirstArgument.Enabled);
    Assert.AreEqual(0, mDialog.Fields.Severity.ItemIndex, 'Fehler');
    mDraft := mDialog.Draft;
    Assert.AreEqual('System.Classes.TThread.Queue', mDraft.Name);
    Assert.AreEqual('routine', mDraft.SymbolKind);
    Assert.IsTrue(mDraft.OnlyWithArgument);
    Assert.AreEqual('nil', mDraft.FirstArgument);
    Assert.AreEqual('Demo.UI.*; !Demo.Core.MainThread', mDraft.Units);
    Assert.AreEqual('Hauptthread-Dienst verwenden', mDraft.Message);
    Assert.AreEqual('TDemoMainThread.Queue', mDraft.Replacement);
    Assert.AreEqual('error', mDraft.Severity);
    mDialog.Fields.OnlyWithArgument.Checked := False;
    Assert.IsFalse(mDialog.Fields.FirstArgument.Enabled, 'ohne Haken ist das Feld gesperrt');
  finally
    mDialog.Free;
    mFactory.Free;
  end;
end;

procedure TAtlasRuleFromExampleDialogTests.RunStartsOnShowWithTheDraft;
var
  mFactory: TFactory;
  mDialog: TAtlasRuleFromExampleDialog;
begin
  mFactory := TFactory.Create;
  mDialog := TAtlasRuleFromExampleDialog.CreateDialog(nil, SymbolExample, Target, mFactory.NewRun());
  try
    mDialog.Draft := SymbolDraft;
    Assert.AreEqual(0, Integer(Length(mFactory.Runs)), 'vor dem Zeigen kein Lauf, auch nicht durch das Füllen');
    Assert.IsFalse(mDialog.Probe.Pending);
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(1, Integer(Length(mFactory.Runs)));
    Assert.AreEqual(1, mFactory.Runs[0].Started, 'Start beim Zeigen');
    Assert.AreEqual('System.Classes.TThread.Queue', mFactory.Drafts[0].Name);
    Assert.IsTrue(Assigned(mFactory.Runs[0].GetOnChanged()), 'hört auf den Lauf');
  finally
    mDialog.Free;
    mFactory.Free;
  end;
end;

procedure TAtlasRuleFromExampleDialogTests.EditingWaitsForThePauseThenRestartsTheRun;
var
  mFactory: TFactory;
  mDialog: TAtlasRuleFromExampleDialog;
begin
  mFactory := TFactory.Create;
  mDialog := TAtlasRuleFromExampleDialog.CreateDialog(nil, SymbolExample, Target, mFactory.NewRun());
  try
    mDialog.Draft := SymbolDraft;
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.Fields.Units.Text := 'Demo.IDE.*';
    Assert.IsTrue(mDialog.Probe.Pending, 'Die Eingabe wartet auf ihre Pause');
    Assert.AreEqual(1, Integer(Length(mFactory.Runs)), 'noch kein neuer Lauf');
    mDialog.Probe.Start;
    Assert.IsFalse(mDialog.Probe.Pending);
    Assert.AreEqual(2, Integer(Length(mFactory.Runs)));
    Assert.AreEqual(1, mFactory.Runs[0].Cancelled, 'Der alte Lauf wird abgebrochen');
    Assert.IsFalse(Assigned(mFactory.Runs[0].GetOnChanged()), 'und hat den Dialog losgelassen');
    Assert.AreEqual('Demo.IDE.*', mFactory.Drafts[1].Units, 'Der neue Lauf zählt den geänderten Entwurf');
    Assert.AreEqual(1, mFactory.Runs[1].Started);
  finally
    mDialog.Free;
    mFactory.Free;
  end;
end;

procedure TAtlasRuleFromExampleDialogTests.UnusableDraftStartsNoRunAndBlocksWriting;
var
  mFactory: TFactory;
  mDialog: TAtlasRuleFromExampleDialog;
begin
  mFactory := TFactory.Create;
  mDialog := TAtlasRuleFromExampleDialog.CreateDialog(nil, SymbolExample, Target, mFactory.NewRun());
  try
    mDialog.Draft := SymbolDraft;
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.IsTrue(mDialog.Parts.Write.Enabled);
    mDialog.Fields.Name.Text := '';
    Assert.IsFalse(mDialog.Parts.Write.Enabled, 'ohne Namen gibt es nichts einzutragen');
    mDialog.Probe.Start;
    Assert.AreEqual(1, Integer(Length(mFactory.Runs)), 'Ohne brauchbaren Entwurf läuft nichts');
    Assert.IsNull(mDialog.Probe.Run);
    Assert.AreEqual('', mDialog.Parts.Hits.Caption, 'und die Trefferzeile ist leer');
    mDialog.Fields.Name.Text := 'System.SysUtils.Sleep';
    Assert.IsTrue(mDialog.Parts.Write.Enabled);
  finally
    mDialog.Free;
    mFactory.Free;
  end;
end;

procedure TAtlasRuleFromExampleDialogTests.HitsAndSamplesFollowTheRun;
var
  mFactory: TFactory;
  mDialog: TAtlasRuleFromExampleDialog;
begin
  mFactory := TFactory.Create;
  mDialog := TAtlasRuleFromExampleDialog.CreateDialog(nil, SymbolExample, Target, mFactory.NewRun());
  try
    mDialog.Draft := SymbolDraft;
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.IsFalse(mDialog.Parts.Samples.Visible, 'ohne Ergebnis keine Stellen');
    mFactory.Runs[0].SetOutcome(DoneHits);
    Assert.IsTrue(Pos('3 in 2', mDialog.Parts.Hits.Caption) > 0, 'Zahl der Treffer');
    Assert.AreEqual(2, Integer(mDialog.Parts.Samples.Items.Count));
    Assert.IsTrue(mDialog.Parts.Samples.Visible);
    mFactory.Runs[0].SetOutcome(Default(TAtlasRuleDraftHits));
    Assert.IsFalse(mDialog.Parts.Samples.Visible, 'Beim neuen Zählen verschwinden die Stellen');
  finally
    mDialog.Free;
    mFactory.Free;
  end;
end;

procedure TAtlasRuleFromExampleDialogTests.DoubleClickOpensTheSample;
var
  mFactory: TFactory;
  mDialog: TAtlasRuleFromExampleDialog;
begin
  mFactory := TFactory.Create;
  mDialog := TAtlasRuleFromExampleDialog.CreateDialog(nil, SymbolExample, Target, mFactory.NewRun());
  try
    mDialog.Draft := SymbolDraft;
    TAtlasDialogSmoke.Realize(mDialog);
    mFactory.Runs[0].SetOutcome(DoneHits);
    mDialog.Parts.Samples.ItemIndex := 1;
    mDialog.Parts.Samples.OnDblClick(mDialog.Parts.Samples);
    Assert.AreEqual(1, Integer(Length(mFactory.Runs[0].Opened)));
    Assert.AreEqual('C:\P\Unit2.pas', mFactory.Runs[0].Opened[0].FileName);
    Assert.AreEqual(9, mFactory.Runs[0].Opened[0].Line);
  finally
    mDialog.Free;
    mFactory.Free;
  end;
end;

procedure TAtlasRuleFromExampleDialogTests.ChoiceFollowsTheButtonAndTheCheckBox;
var
  mFactory: TFactory;
  mDialog: TAtlasRuleFromExampleDialog;
begin
  mFactory := TFactory.Create;
  mDialog := TAtlasRuleFromExampleDialog.CreateDialog(nil, SymbolExample, Target, mFactory.NewRun());
  try
    mDialog.Draft := SymbolDraft;
    TAtlasDialogSmoke.Realize(mDialog);
    Assert.AreEqual(Ord(TAtlasRuleDraftChoice.Cancel), Ord(mDialog.Choice), 'ohne Wahl: Abbrechen');
    mDialog.Parts.Write.Click;
    Assert.AreEqual(Ord(TAtlasRuleDraftChoice.Write), Ord(mDialog.Choice));
    Assert.AreEqual(Integer(mrOk), Integer(mDialog.ModalResult));
    mDialog.Parts.OpenAfter.Checked := True;
    mDialog.Parts.Write.Click;
    Assert.AreEqual(Ord(TAtlasRuleDraftChoice.WriteAndOpen), Ord(mDialog.Choice));
  finally
    mDialog.Free;
    mFactory.Free;
  end;
end;

procedure TAtlasRuleFromExampleDialogTests.OverloadsNoteIsShownForSeveralOverloads;
var
  mFactory: TFactory;
  mExample: TAtlasRuleExample;
  mDialog: TAtlasRuleFromExampleDialog;
begin
  mFactory := TFactory.Create;
  mExample := SymbolExample;
  mDialog := TAtlasRuleFromExampleDialog.CreateDialog(nil, mExample, Target, mFactory.NewRun());
  try
    Assert.AreEqual(0, NotesContaining(mDialog, 'Überladungen'), 'eine Überladung: kein Hinweis');
  finally
    mDialog.Free;
  end;
  mExample.Overloads := 3;
  mDialog := TAtlasRuleFromExampleDialog.CreateDialog(nil, mExample, Target, mFactory.NewRun());
  try
    Assert.AreEqual(1, NotesContaining(mDialog, '3 Überladungen'));
  finally
    mDialog.Free;
    mFactory.Free;
  end;
end;

procedure TAtlasRuleFromExampleDialogTests.FreeingDetachesTheRun;
var
  mFactory: TFactory;
  mDialog: TAtlasRuleFromExampleDialog;
begin
  mFactory := TFactory.Create;
  try
    mDialog := TAtlasRuleFromExampleDialog.CreateDialog(nil, SymbolExample, Target, mFactory.NewRun());
    mDialog.Draft := SymbolDraft;
    TAtlasDialogSmoke.Realize(mDialog);
    mDialog.Free;
    Assert.AreEqual(1, mFactory.Runs[0].Cancelled, 'Der Lauf wird abgebrochen');
    Assert.IsFalse(Assigned(mFactory.Runs[0].GetOnChanged()), 'eine späte Antwort erreicht den Dialog nicht mehr');
  finally
    mFactory.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRuleFromExampleDialogTests);

end.
